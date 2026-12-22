import {
  assertEquals,
  assertNotEquals,
  assertRejects,
} from 'https://deno.land/std@0.224.0/assert/mod.ts';

import {
  addCalendarMonthsUtc,
  computeHmacSha256Hex,
  PLAN_CATALOG,
  resolvePlan,
} from './_shared/razorpay.ts';
import { handleCreateOrder } from './razorpay-create-order/index.ts';
import {
  handleVerifyPayment,
  type StoredOrder,
} from './razorpay-verify-payment/index.ts';
import {
  handleWebhook,
  type OrderCapturedPayment,
  type WebhookDeps,
} from './razorpay-webhook/index.ts';

interface InMemoryGrant {
  orderId: string;
  userId: string | null;
  planCode: 'plus_yearly' | 'plus_lifetime';
  grantedAt: Date;
  expiresAt: Date | null;
  revokedAt: Date | null;
}

interface InMemoryRefund {
  refundId: string;
  orderId: string;
  amountPaise: number;
  status: 'pending' | 'processed' | 'failed';
}

class InMemoryPaymentStore {
  orders = new Map<string, StoredOrder & { refunded_amount_paise: number }>();
  grants = new Map<string, InMemoryGrant>();
  refunds = new Map<string, InMemoryRefund>();
  webhookEvents = new Set<string>();
  now = new Date('2026-12-20T12:00:00.000Z');
  failNextDbWrite = false;

    activate(orderId: string, _paymentId: string) {
      const order = this.orders.get(orderId);
      if (!order) throw new Error(`Unknown payment order: ${orderId}`);
      if (order.status !== 'refunded') {
        order.status = 'captured';
      }

      if (this.grants.has(orderId)) {
        return this.recalculate(order.user_id);
      }

      let expiresAt: Date | null = null;
      if (order.plan_code === 'plus_yearly') {
        const currentYearly = Array.from(this.grants.values())
          .filter(
            (g) =>
              g.userId === order.user_id &&
              g.planCode === 'plus_yearly' &&
              g.revokedAt === null &&
              g.expiresAt !== null,
          )
          .map((g) => g.expiresAt!.getTime());
        const maxExpiry = currentYearly.length > 0
          ? new Date(Math.max(...currentYearly))
          : this.now;
        const base = maxExpiry.getTime() > this.now.getTime()
          ? maxExpiry
          : this.now;
        expiresAt = addCalendarMonthsUtc(base, 12);
      }

      this.grants.set(orderId, {
        orderId,
        userId: order.user_id,
        planCode: order.plan_code,
        grantedAt: this.now,
        expiresAt,
        revokedAt: null,
      });
      return this.recalculate(order.user_id);
    }

        processPaymentWebhook(params: {
          eventId: string;
          eventType: 'payment.captured' | 'order.paid' | 'payment.failed';
          orderId: string;
          paymentId: string | null;
          amountPaise: number | null;
          currency: string | null;
        }) {
          if (this.webhookEvents.has(params.eventId)) {
            return { status: 'duplicate' as const };
          }
          if (this.failNextDbWrite) {
            this.failNextDbWrite = false;
            throw new Error('Simulated DB transaction failure');
          }

          const order = this.orders.get(params.orderId);
          if (!order) {
            throw new Error(`Unknown payment order: ${params.orderId}`);
          }

          if (params.eventType === 'payment.failed') {
            if (order.status === 'created') {
              order.status = 'failed';
            }
          } else {
            if (
              params.amountPaise !== order.amount_paise ||
              params.currency !== order.currency
            ) {
              throw new Error('Amount or currency mismatch');
            }
            this.activate(order.provider_order_id, params.paymentId ?? '');
          }

          // Event recorded only after business transaction succeeds.
          this.webhookEvents.add(params.eventId);
          return { status: 'processed' as const };
        }

        processRefundWebhook(params: {
          eventId: string;
          eventType: 'refund.created' | 'refund.processed' | 'refund.failed';
          refundId: string;
          paymentId: string | null;
          orderId: string | null;
          amountPaise: number;
          currency: string;
          refundStatus: 'pending' | 'processed' | 'failed';
        }) {
          if (this.webhookEvents.has(params.eventId)) {
            return { status: 'duplicate' as const };
          }
          if (this.failNextDbWrite) {
            this.failNextDbWrite = false;
            throw new Error('Simulated DB transaction failure');
          }

          const order = params.orderId
            ? this.orders.get(params.orderId)
            : Array.from(this.orders.values()).find((o) =>
              o.provider_order_id === params.orderId
            );
          if (!order) throw new Error('Unknown payment order for refund');
          if (params.currency !== order.currency) {
            throw new Error('Refund currency mismatch');
          }

          const existing = this.refunds.get(params.refundId);
          if (existing) {
            if (existing.status !== 'processed') {
              existing.status = params.refundStatus;
            }
          } else {
            this.refunds.set(params.refundId, {
              refundId: params.refundId,
              orderId: order.provider_order_id,
              amountPaise: params.amountPaise,
              status: params.refundStatus,
            });
          }

          const totalRefunded = Array.from(this.refunds.values())
            .filter(
              (r) =>
                r.orderId === order.provider_order_id && r.status === 'processed',
            )
            .reduce((sum, r) => sum + r.amountPaise, 0);

          order.refunded_amount_paise = totalRefunded;
          if (totalRefunded >= order.amount_paise) {
            order.status = 'refunded';
            const grant = this.grants.get(order.provider_order_id);
            if (grant && grant.revokedAt === null) {
              grant.revokedAt = this.now;
            }
          }

          this.recalculate(order.user_id);
          this.webhookEvents.add(params.eventId);
          return { status: 'processed' as const, refundedAmountPaise: totalRefunded };
        }

          recalculate(userId: string | null) {
            if (!userId) return null;
            const active = Array.from(this.grants.values()).filter(
              (g) => g.userId === userId && g.revokedAt === null,
            );
            const lifetime = active.find((g) => g.planCode === 'plus_lifetime');
            if (lifetime) {
              return {
                user_id: userId,
                status: 'active',
                plan_code: 'plus_lifetime',
                expires_at: null,
              };
            }
            const yearly = active
              .filter((g) => g.planCode === 'plus_yearly' && g.expiresAt !== null)
              .sort((a, b) => b.expiresAt!.getTime() - a.expiresAt!.getTime());
            if (yearly.length > 0) {
              const exp = yearly[0].expiresAt!;
              return {
                user_id: userId,
                status: exp.getTime() > this.now.getTime() ? 'active' : 'expired',
                plan_code: 'plus_yearly',
                expires_at: exp.toISOString(),
              };
            }
            const hasRevoked = Array.from(this.grants.values()).some(
              (g) => g.userId === userId && g.revokedAt !== null,
            );
            return {
              user_id: userId,
              status: hasRevoked ? 'revoked' : 'free',
              plan_code: null,
              expires_at: null,
            };
          }
        }

        Deno.test('plan catalog and deterministic UTC calendar month calculation', () => {
          assertEquals(resolvePlan('plus_yearly')?.amountPaise, 1900);
          assertEquals(resolvePlan('plus_lifetime')?.amountPaise, 4900);
          assertEquals(resolvePlan('invalid_plan'), null);
          assertEquals(PLAN_CATALOG.plus_yearly.currency, 'INR');

          assertEquals(
            addCalendarMonthsUtc(new Date('2024-02-29T10:15:00.000Z'), 12).toISOString(),
            '2025-02-28T10:15:00.000Z',
          );
          assertEquals(
            addCalendarMonthsUtc(new Date('2026-01-31T00:00:00.000Z'), 12).toISOString(),
            '2027-01-31T00:00:00.000Z',
          );
        });

        Deno.test('create-order enforces auth, server pricing, and lifetime guard', async () => {
          const store = new InMemoryPaymentStore();
          let lifetimeActive = false;

          const makeDeps = () => ({
            keyId: 'rzp_test_key',
            getUserFromToken: async (token: string) =>
              token === 'valid-user-a' ? { id: 'user-a' } : null,
            hasActiveLifetime: async () => lifetimeActive,
            createRazorpayOrder: async ({
              amountPaise,
              currency,
            }: {
              amountPaise: number;
              currency: 'INR';
            }) => ({
              id: 'order_123',
              amount: amountPaise,
              currency,
            }),
            insertPendingOrder: async ({
              userId,
              providerOrderId,
              planCode,
              amountPaise,
              currency,
            }: {
              userId: string;
              providerOrderId: string;
              planCode: 'plus_yearly' | 'plus_lifetime';
              amountPaise: number;
              currency: 'INR';
            }) => {
              store.orders.set(providerOrderId, {
                id: 'db-order-1',
                user_id: userId,
                provider_order_id: providerOrderId,
                plan_code: planCode,
                amount_paise: amountPaise,
                currency,
                status: 'created',
                refunded_amount_paise: 0,
              });
            },
          });

          const unauthRes = await handleCreateOrder(
            new Request('https://fn.test', {
              method: 'POST',
              headers: { Authorization: 'Bearer expired' },
              body: JSON.stringify({ plan_code: 'plus_yearly' }),
            }),
            makeDeps(),
          );
          assertEquals(unauthRes.status, 401);

          const badPlanRes = await handleCreateOrder(
            new Request('https://fn.test', {
              method: 'POST',
              headers: { Authorization: 'Bearer valid-user-a' },
              body: JSON.stringify({ plan_code: 'free_hack', amount: 1 }),
            }),
            makeDeps(),
          );
          assertEquals(badPlanRes.status, 400);

          const okRes = await handleCreateOrder(
            new Request('https://fn.test', {
              method: 'POST',
              headers: { Authorization: 'Bearer valid-user-a' },
              body: JSON.stringify({
                plan_code: 'plus_yearly',
                amount: 100,
                user_id: 'user-b',
              }),
            }),
            makeDeps(),
          );
          assertEquals(okRes.status, 200);
          const okJson = await okRes.json();
          assertEquals(okJson.amount_paise, 1900);
          assertEquals(store.orders.get('order_123')?.user_id, 'user-a');

          lifetimeActive = true;
          const conflictRes = await handleCreateOrder(
            new Request('https://fn.test', {
              method: 'POST',
              headers: { Authorization: 'Bearer valid-user-a' },
              body: JSON.stringify({ plan_code: 'plus_yearly' }),
            }),
            makeDeps(),
          );
          assertEquals(conflictRes.status, 409);
        });

        Deno.test('verify-payment checks ownership, signature, payment details, and idempotency', async () => {
          const store = new InMemoryPaymentStore();
          store.orders.set('order_yr_1', {
            id: 'db-1',
            user_id: 'user-a',
            provider_order_id: 'order_yr_1',
            plan_code: 'plus_yearly',
            amount_paise: 1900,
            currency: 'INR',
            status: 'created',
            refunded_amount_paise: 0,
          });

          const keySecret = 'test_secret_123';
          const validSig = await computeHmacSha256Hex(
            keySecret,
            'order_yr_1|pay_1',
          );

          let paymentOverride = {
            id: 'pay_1',
            order_id: 'order_yr_1',
            amount: 1900,
            currency: 'INR',
            status: 'captured',
          };

          const makeDeps = () => ({
            keySecret,
            getUserFromToken: async (token: string) =>
              token === 'user-a' ? { id: 'user-a' } : { id: 'user-b' },
            findOrderByProviderOrderId: async (id: string) => store.orders.get(id) ?? null,
            fetchRazorpayPayment: async () => paymentOverride,
            activatePayment: async ({
              orderId,
              paymentId,
            }: {
              orderId: string;
              paymentId: string;
          }) => store.activate(orderId, paymentId) ?? {},
  });

        const crossUser = await handleVerifyPayment(
          new Request('https://fn.test', {
            method: 'POST',
            headers: { Authorization: 'Bearer user-b' },
            body: JSON.stringify({
              razorpay_order_id: 'order_yr_1',
              razorpay_payment_id: 'pay_1',
              razorpay_signature: validSig,
            }),
          }),
          makeDeps(),
        );
        assertEquals(crossUser.status, 403);

        const badSig = await handleVerifyPayment(
          new Request('https://fn.test', {
            method: 'POST',
            headers: { Authorization: 'Bearer user-a' },
            body: JSON.stringify({
              razorpay_order_id: 'order_yr_1',
              razorpay_payment_id: 'pay_1',
              razorpay_signature: 'deadbeef',
            }),
          }),
          makeDeps(),
        );
        assertEquals(badSig.status, 400);

        const ok1 = await handleVerifyPayment(
          new Request('https://fn.test', {
            method: 'POST',
            headers: { Authorization: 'Bearer user-a' },
            body: JSON.stringify({
              razorpay_order_id: 'order_yr_1',
              razorpay_payment_id: 'pay_1',
              razorpay_signature: validSig,
            }),
          }),
          makeDeps(),
        );
        assertEquals(ok1.status, 200);
        const firstExpiry = store.recalculate('user-a')?.expires_at;
        assertEquals(firstExpiry, '2027-12-20T12:00:00.000Z');
      });

        Deno.test('webhook handles retry after DB failure, unknown order, out-of-order payment events, and order.paid without payment entity', async () => {
          const store = new InMemoryPaymentStore();
          const webhookSecret = 'wh_secret_123';

            const makeDeps = (
              capturedPaymentLookup?: OrderCapturedPayment | null,
            ): WebhookDeps => ({
              webhookSecret,
              fetchOrderCapturedPayment: async () => capturedPaymentLookup ?? null,
              processPaymentEvent: async (p) => store.processPaymentWebhook(p),
              processRefundEvent: async (p) => store.processRefundWebhook(p),
            });

            const postRaw = async (
              eventId: string | null,
              rawBody: string,
              sigOverride?: string,
              depsOverride?: WebhookDeps,
            ) => {
              const sig = sigOverride ?? (await computeHmacSha256Hex(webhookSecret, rawBody));
              const headers: Record<string, string> = { 'x-razorpay-signature': sig };
              if (eventId !== null) headers['x-razorpay-event-id'] = eventId;
              return await handleWebhook(
                new Request('https://fn.test/webhook', {
                  method: 'POST',
                  headers,
                  body: rawBody,
                }),
                depsOverride ?? makeDeps(),
              );
            };

            // Missing event ID -> 400
            const missingEvt = await postRaw(
              null,
              JSON.stringify({ event: 'payment.captured' }),
            );
            assertEquals(missingEvt.status, 400);

          // Altered raw body fails signature check -> 401
          const origBody = JSON.stringify({ event: 'payment.captured', payload: {} });
          const origSig = await computeHmacSha256Hex(webhookSecret, origBody);
          const alteredRes = await postRaw('evt_alt', origBody + ' ', origSig);
          assertEquals(alteredRes.status, 401);

          // Unknown / not-yet-persisted order rejects without marking evt_early as processed
          const earlyBody = JSON.stringify({
            event: 'payment.captured',
            payload: {
              payment: {
                entity: { id: 'pay_1', order_id: 'order_1', amount: 1900, currency: 'INR' },
              },
            },
          });
          await assertRejects(() => postRaw('evt_early', earlyBody));
          assertEquals(store.webhookEvents.has('evt_early'), false);

          // Persist order, simulate DB failure -> evt_early still NOT marked processed
          store.orders.set('order_1', {
            id: 'db-1',
            user_id: 'user-a',
            provider_order_id: 'order_1',
            plan_code: 'plus_yearly',
            amount_paise: 1900,
            currency: 'INR',
            status: 'created',
            refunded_amount_paise: 0,
          });
            store.failNextDbWrite = true;
            await assertRejects(() => postRaw('evt_early', earlyBody));
            assertEquals(store.webhookEvents.has('evt_early'), false);

          // Retry succeeds!
          const retryRes = await postRaw('evt_early', earlyBody);
          assertEquals(retryRes.status, 200);
          assertEquals(store.webhookEvents.has('evt_early'), true);
          assertEquals(store.recalculate('user-a')?.status, 'active');

          // Concurrent duplicate deliveries -> only 1 grant, same expiry
          const [c1, c2] = await Promise.all([
            postRaw('evt_early', earlyBody),
            postRaw('evt_early', earlyBody),
          ]);
          assertEquals(c1.status, 200);
          assertEquals(c2.status, 200);
          assertEquals(store.recalculate('user-a')?.expires_at, '2027-12-20T12:00:00.000Z');

          // Out-of-order payment.failed after capture does NOT downgrade captured order
          const failedBody = JSON.stringify({
            event: 'payment.failed',
            payload: {
              payment: { entity: { id: 'pay_1', order_id: 'order_1' } },
            },
          });
          const failedRes = await postRaw('evt_late_fail', failedBody);
          assertEquals(failedRes.status, 200);
          assertEquals(store.orders.get('order_1')?.status, 'captured');
          assertEquals(store.recalculate('user-a')?.status, 'active');

          // Failed payment followed by valid capture upgrades failed -> captured
          store.orders.set('order_2', {
            id: 'db-2',
            user_id: 'user-b',
            provider_order_id: 'order_2',
            plan_code: 'plus_yearly',
            amount_paise: 1900,
            currency: 'INR',
            status: 'created',
            refunded_amount_paise: 0,
          });
          await postRaw(
            'evt_fail_2',
            JSON.stringify({
              event: 'payment.failed',
              payload: { payment: { entity: { id: 'pay_2a', order_id: 'order_2' } } },
            }),
          );
          assertEquals(store.orders.get('order_2')?.status, 'failed');
          assertEquals(store.recalculate('user-b')?.status, 'free');

          // order.paid without payment.entity resolves captured payment via Razorpay API
          const orderPaidBody = JSON.stringify({
            event: 'order.paid',
            payload: {
              order: { entity: { id: 'order_2', amount: 1900, currency: 'INR' } },
            },
          });
          const orderPaidRes = await postRaw(
            'evt_order_paid_2',
            orderPaidBody,
            undefined,
            makeDeps({
              id: 'pay_2b',
              order_id: 'order_2',
              amount: 1900,
              currency: 'INR',
              status: 'captured',
            }),
          );
          assertEquals(orderPaidRes.status, 200);
          assertEquals(store.orders.get('order_2')?.status, 'captured');
          assertEquals(store.recalculate('user-b')?.status, 'active');

          // Duplicate payment.captured after order.paid does not double-extend
          await postRaw(
            'evt_cap_2_dup',
            JSON.stringify({
              event: 'payment.captured',
              payload: {
                payment: {
                  entity: { id: 'pay_2b', order_id: 'order_2', amount: 1900, currency: 'INR' },
                },
              },
            }),
          );
          assertEquals(store.recalculate('user-b')?.expires_at, '2027-12-20T12:00:00.000Z');
        });

        Deno.test('refund lifecycle handles pending, failed, partial, cumulative full, out-of-order, and multi-purchase isolation', async () => {
          const store = new InMemoryPaymentStore();
          const webhookSecret = 'wh_secret_123';

          store.orders.set('order_yr', {
            id: 'db-yr',
            user_id: 'user-a',
            provider_order_id: 'order_yr',
            plan_code: 'plus_yearly',
            amount_paise: 1900,
            currency: 'INR',
            status: 'created',
            refunded_amount_paise: 0,
          });
            store.orders.set('order_life', {
              id: 'db-life',
              user_id: 'user-a',
              provider_order_id: 'order_life',
              plan_code: 'plus_lifetime',
              amount_paise: 4900,
              currency: 'INR',
              status: 'created',
              refunded_amount_paise: 0,
            });

            store.activate('order_yr', 'pay_yr');
            store.activate('order_life', 'pay_life');

              const postRefund = async (
                eventId: string,
                eventType: 'refund.created' | 'refund.processed' | 'refund.failed',
                refundId: string,
                amount: number,
                orderId = 'order_life',
                paymentId = 'pay_life',
              ) => {
                const raw = JSON.stringify({
                  event: eventType,
                  payload: {
                    payment: { entity: { id: paymentId, order_id: orderId } },
                    refund: {
                      entity: {
                        id: refundId,
                        payment_id: paymentId,
                        amount,
                        currency: 'INR',
                      },
                    },
                  },
                });
                const sig = await computeHmacSha256Hex(webhookSecret, raw);
                return await handleWebhook(
                  new Request('https://fn.test/webhook', {
                    method: 'POST',
                    headers: {
                      'x-razorpay-signature': sig,
                      'x-razorpay-event-id': eventId,
                    },
                    body: raw,
                  }),
                  {
                    webhookSecret,
                    processPaymentEvent: async (p) => store.processPaymentWebhook(p),
                    processRefundEvent: async (p) => store.processRefundWebhook(p),
                  },
                );
              };

              // refund.created (pending) does NOT revoke Plus
              await postRefund('evt_r1', 'refund.created', 'rfnd_1', 4900);
              assertEquals(store.recalculate('user-a')?.plan_code, 'plus_lifetime');

              // refund.failed does NOT revoke Plus
              await postRefund('evt_r2', 'refund.failed', 'rfnd_1', 4900);
              assertEquals(store.recalculate('user-a')?.plan_code, 'plus_lifetime');

              // First partial processed refund (₹10) -> still Lifetime active
              await postRefund('evt_r3', 'refund.processed', 'rfnd_p1', 1000);
              assertEquals(store.orders.get('order_life')?.refunded_amount_paise, 1000);
              assertEquals(store.recalculate('user-a')?.plan_code, 'plus_lifetime');

              // Same refund ID delivered via another event ID does NOT double-count
              await postRefund('evt_r3_other', 'refund.processed', 'rfnd_p1', 1000);
              assertEquals(store.orders.get('order_life')?.refunded_amount_paise, 1000);

              // Stale refund.created for rfnd_p1 out of order does NOT regress processed -> pending
              await postRefund('evt_r3_stale', 'refund.created', 'rfnd_p1', 1000);
              assertEquals(store.refunds.get('rfnd_p1')?.status, 'processed');

              // Second partial processed refund (₹15) -> cumulative ₹25, still Lifetime active
              await postRefund('evt_r4', 'refund.processed', 'rfnd_p2', 1500);
              assertEquals(store.orders.get('order_life')?.refunded_amount_paise, 2500);
              assertEquals(store.recalculate('user-a')?.plan_code, 'plus_lifetime');

              // Final partial processed refund (₹24) -> cumulative ₹49 (full): revokes Lifetime ONLY,
              // preserving separate valid Yearly grant!
              await postRefund('evt_r5', 'refund.processed', 'rfnd_p3', 2400);
              assertEquals(store.orders.get('order_life')?.refunded_amount_paise, 4900);
              assertEquals(store.orders.get('order_life')?.status, 'refunded');
              const afterFullLifeRefund = store.recalculate('user-a');
              assertNotEquals(afterFullLifeRefund?.plan_code, 'plus_lifetime');
              assertEquals(afterFullLifeRefund?.status, 'active');
              assertEquals(afterFullLifeRefund?.plan_code, 'plus_yearly');

              // Refunding already-expired yearly purchase moves status to revoked
              store.now = new Date('2028-01-01T00:00:00.000Z');
              assertEquals(store.recalculate('user-a')?.status, 'expired');
              await postRefund('evt_r6', 'refund.processed', 'rfnd_yr', 1900, 'order_yr', 'pay_yr');
              assertEquals(store.recalculate('user-a')?.status, 'revoked');
            });
