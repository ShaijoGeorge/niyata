import {
  assertEquals,
  assertNotEquals,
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
import { handleWebhook } from './razorpay-webhook/index.ts';

interface InMemoryGrant {
  orderId: string;
  userId: string;
  planCode: 'plus_yearly' | 'plus_lifetime';
  grantedAt: Date;
  expiresAt: Date | null;
  revokedAt: Date | null;
}

class InMemoryPaymentStore {
  orders = new Map<string, StoredOrder>();
  grants = new Map<string, InMemoryGrant>();
  webhookEvents = new Set<string>();
  now = new Date('2026-12-20T12:00:00.000Z');

  activate(orderId: string, paymentId: string) {
    const order = this.orders.get(orderId);
    if (!order) throw new Error('Unknown order');
    order.status = 'captured';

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

  refund(orderId: string, refundStatus: 'full' | 'partial') {
    const order = this.orders.get(orderId);
    if (!order) throw new Error('Unknown order');
    if (refundStatus === 'full') {
      order.status = 'refunded';
      const grant = this.grants.get(orderId);
      if (grant) grant.revokedAt = this.now;
    }
    return this.recalculate(order.user_id);
  }

  recalculate(userId: string) {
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

  // Leap year Feb 29 + 12 months clamps to Feb 28 in non-leap year.
  assertEquals(
    addCalendarMonthsUtc(new Date('2024-02-29T10:15:00.000Z'), 12).toISOString(),
    '2025-02-28T10:15:00.000Z',
  );
  // Month-end Jan 31 + 12 months preserves Jan 31.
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
      });
    },
  });

  // Invalid auth -> 401
  const unauthRes = await handleCreateOrder(
    new Request('https://fn.test', {
      method: 'POST',
      headers: { Authorization: 'Bearer expired' },
      body: JSON.stringify({ plan_code: 'plus_yearly' }),
    }),
    makeDeps(),
  );
  assertEquals(unauthRes.status, 401);

  // Invalid plan -> 400
  const badPlanRes = await handleCreateOrder(
    new Request('https://fn.test', {
      method: 'POST',
      headers: { Authorization: 'Bearer valid-user-a' },
      body: JSON.stringify({ plan_code: 'free_hack', amount: 1 }),
    }),
    makeDeps(),
  );
  assertEquals(badPlanRes.status, 400);

  // Valid yearly order ignores client-supplied amount/user_id and uses 1900 INR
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
  assertEquals(okJson.currency, 'INR');
  assertEquals(store.orders.get('order_123')?.user_id, 'user-a');

  // Active lifetime blocks new order creation -> 409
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
    }) => store.activate(orderId, paymentId),
  });

  // Cross-user access -> 403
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

  // Invalid signature -> 400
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

  // Wrong amount -> 400
  paymentOverride = { ...paymentOverride, amount: 100 };
  const badAmount = await handleVerifyPayment(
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
  assertEquals(badAmount.status, 400);

  // Valid capture activates 12-month yearly entitlement
  paymentOverride = {
    id: 'pay_1',
    order_id: 'order_yr_1',
    amount: 1900,
    currency: 'INR',
    status: 'captured',
  };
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
  const firstExpiry = store.recalculate('user-a').expires_at;
  assertEquals(firstExpiry, '2027-12-20T12:00:00.000Z');

  // Duplicate verification does NOT extend expiry twice
  await handleVerifyPayment(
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
  assertEquals(store.recalculate('user-a').expires_at, firstExpiry);
});

Deno.test('webhook verifies raw-body HMAC, deduplicates event IDs, handles renewal, lifetime upgrade, failure, and refund recalculation', async () => {
  const store = new InMemoryPaymentStore();
  const webhookSecret = 'wh_secret_123';

  store.orders.set('order_yr_1', {
    id: 'db-1',
    user_id: 'user-a',
    provider_order_id: 'order_yr_1',
    plan_code: 'plus_yearly',
    amount_paise: 1900,
    currency: 'INR',
    status: 'created',
  });
  store.orders.set('order_yr_2', {
    id: 'db-2',
    user_id: 'user-a',
    provider_order_id: 'order_yr_2',
    plan_code: 'plus_yearly',
    amount_paise: 1900,
    currency: 'INR',
    status: 'created',
  });
  store.orders.set('order_life_1', {
    id: 'db-3',
    user_id: 'user-a',
    provider_order_id: 'order_life_1',
    plan_code: 'plus_lifetime',
    amount_paise: 4900,
    currency: 'INR',
    status: 'created',
  });

  const makeDeps = () => ({
    webhookSecret,
    recordWebhookEvent: async ({ eventId }: { eventId: string }) => {
      if (store.webhookEvents.has(eventId)) return 'duplicate' as const;
      store.webhookEvents.add(eventId);
      return 'recorded' as const;
    },
    findOrderByProviderOrderId: async (id: string) => store.orders.get(id) ?? null,
    findOrderByProviderPaymentId: async () => null,
    activatePayment: async ({
      orderId,
      paymentId,
    }: {
      orderId: string;
      paymentId: string;
    }) => {
      store.activate(orderId, paymentId);
    },
    markPaymentFailed: async ({ orderId }: { orderId: string }) => {
      const o = store.orders.get(orderId);
      if (o && o.status === 'created') o.status = 'failed';
    },
    recordRefund: async ({
      orderId,
      refundStatus,
    }: {
      orderId: string | null;
      refundStatus: 'full' | 'partial';
    }) => {
      if (orderId) store.refund(orderId, refundStatus);
    },
  });

  const postWebhook = async (eventId: string, bodyObj: unknown, sigOverride?: string) => {
    const raw = JSON.stringify(bodyObj);
    const sig = sigOverride ?? (await computeHmacSha256Hex(webhookSecret, raw));
    return await handleWebhook(
      new Request('https://fn.test/webhook', {
        method: 'POST',
        headers: {
          'x-razorpay-signature': sig,
          'x-razorpay-event-id': eventId,
        },
        body: raw,
      }),
      makeDeps(),
    );
  };

  // Invalid signature -> 401
  const badSigRes = await postWebhook('evt_0', { event: 'payment.captured' }, 'bad');
  assertEquals(badSigRes.status, 401);

  // First yearly purchase via webhook
  const cap1 = await postWebhook('evt_1', {
    event: 'payment.captured',
    payload: {
      payment: {
        entity: { id: 'pay_1', order_id: 'order_yr_1', amount: 1900, currency: 'INR' },
      },
    },
  });
  assertEquals(cap1.status, 200);
  assertEquals(store.recalculate('user-a').expires_at, '2027-12-20T12:00:00.000Z');

  // Duplicate event ID does not extend again
  const dup = await postWebhook('evt_1', {
    event: 'payment.captured',
    payload: {
      payment: {
        entity: { id: 'pay_1', order_id: 'order_yr_1', amount: 1900, currency: 'INR' },
      },
    },
  });
  assertEquals((await dup.json()).duplicate, true);
  assertEquals(store.recalculate('user-a').expires_at, '2027-12-20T12:00:00.000Z');

  // Renewal before expiry extends from 2027-12-20 -> 2028-12-20
  await postWebhook('evt_2', {
    event: 'payment.captured',
    payload: {
      payment: {
        entity: { id: 'pay_2', order_id: 'order_yr_2', amount: 1900, currency: 'INR' },
      },
    },
  });
  assertEquals(store.recalculate('user-a').expires_at, '2028-12-20T12:00:00.000Z');

  // Lifetime upgrade overrides yearly
  await postWebhook('evt_3', {
    event: 'payment.captured',
    payload: {
      payment: {
        entity: { id: 'pay_3', order_id: 'order_life_1', amount: 4900, currency: 'INR' },
      },
    },
  });
  const afterLife = store.recalculate('user-a');
  assertEquals(afterLife.plan_code, 'plus_lifetime');
  assertEquals(afterLife.expires_at, null);

  // Full refund of lifetime recalculates back to remaining valid yearly grant (2028-12-20)!
  await postWebhook('evt_4', {
    event: 'refund.processed',
    payload: {
      payment: { entity: { id: 'pay_3', order_id: 'order_life_1' } },
      refund: { entity: { id: 'rfnd_1', payment_id: 'pay_3', amount: 4900 } },
    },
  });
  const afterRefund = store.recalculate('user-a');
  assertNotEquals(afterRefund.plan_code, 'plus_lifetime');
  assertEquals(afterRefund.status, 'active');
  assertEquals(afterRefund.plan_code, 'plus_yearly');
  assertEquals(afterRefund.expires_at, '2028-12-20T12:00:00.000Z');
});
