import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

import {
  jsonResponse,
  verifyWebhookSignature,
} from '../_shared/razorpay.ts';
import type { StoredOrder } from '../razorpay-verify-payment/index.ts';

export interface WebhookDeps {
  webhookSecret: string;
  recordWebhookEvent: (params: {
    eventId: string;
    eventType: string;
    orderId: string | null;
    paymentId: string | null;
  }) => Promise<'recorded' | 'duplicate'>;
  findOrderByProviderOrderId: (orderId: string) => Promise<StoredOrder | null>;
  findOrderByProviderPaymentId: (
    paymentId: string,
  ) => Promise<StoredOrder | null>;
  activatePayment: (params: {
    orderId: string;
    paymentId: string;
  }) => Promise<void>;
  markPaymentFailed: (params: {
    orderId: string;
    paymentId: string | null;
  }) => Promise<void>;
  recordRefund: (params: {
    paymentId: string | null;
    orderId: string | null;
    refundStatus: 'full' | 'partial';
  }) => Promise<void>;
}

export async function handleWebhook(
  req: Request,
  deps: WebhookDeps,
): Promise<Response> {
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  // Read exact raw request body before parsing so HMAC matches Razorpay's payload bytes.
  const rawBody = await req.text();
  const signatureHeader = req.headers.get('x-razorpay-signature')?.trim() ?? '';
  const signatureValid = await verifyWebhookSignature({
    rawBody,
    signatureHeader,
    webhookSecret: deps.webhookSecret,
  });

  if (!signatureValid) {
    return jsonResponse({ error: 'Invalid webhook signature' }, 401);
  }

  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return jsonResponse({ error: 'Invalid JSON payload' }, 400);
  }

  const eventId = req.headers.get('x-razorpay-event-id')?.trim() ||
    (typeof payload.event_id === 'string' ? payload.event_id.trim() : '');
  const eventType = typeof payload.event === 'string' ? payload.event.trim() : '';

  if (!eventId || !eventType) {
    return jsonResponse({ error: 'Missing webhook event metadata' }, 400);
  }

  const paymentEntity = (payload.payload as Record<string, unknown> | undefined)
    ?.payment as Record<string, unknown> | undefined;
  const payment = paymentEntity?.entity as Record<string, unknown> | undefined;
  const orderEntity = (payload.payload as Record<string, unknown> | undefined)
    ?.order as Record<string, unknown> | undefined;
  const order = orderEntity?.entity as Record<string, unknown> | undefined;
  const refundEntity = (payload.payload as Record<string, unknown> | undefined)
    ?.refund as Record<string, unknown> | undefined;
  const refund = refundEntity?.entity as Record<string, unknown> | undefined;

  const orderId = (typeof payment?.order_id === 'string'
    ? payment.order_id
    : typeof order?.id === 'string'
    ? order.id
    : null)?.trim() || null;
  const paymentId = (typeof payment?.id === 'string'
    ? payment.id
    : typeof refund?.payment_id === 'string'
    ? refund.payment_id
    : null)?.trim() || null;

  const eventRecordStatus = await deps.recordWebhookEvent({
    eventId,
    eventType,
    orderId,
    paymentId,
  });
  if (eventRecordStatus === 'duplicate') {
    return jsonResponse({ ok: true, duplicate: true }, 200);
  }

  if (eventType === 'payment.captured' || eventType === 'order.paid') {
    if (!orderId || !paymentId) {
      return jsonResponse({ error: 'Missing order or payment identifier' }, 400);
    }
    const storedOrder = await deps.findOrderByProviderOrderId(orderId);
    if (!storedOrder) {
      return jsonResponse({ error: 'Unknown payment order' }, 404);
    }

    const amount = typeof payment?.amount === 'number'
      ? payment.amount
      : typeof order?.amount === 'number'
      ? order.amount
      : null;
    const currency = typeof payment?.currency === 'string'
      ? payment.currency
      : typeof order?.currency === 'string'
      ? order.currency
      : null;

    if (
      amount !== storedOrder.amount_paise ||
      currency !== storedOrder.currency
    ) {
      return jsonResponse({ error: 'Amount or currency mismatch' }, 400);
    }

    await deps.activatePayment({
      orderId: storedOrder.provider_order_id,
      paymentId,
    });
    return jsonResponse({ ok: true, processed: eventType }, 200);
  }

  if (eventType === 'payment.failed') {
    if (orderId) {
      await deps.markPaymentFailed({ orderId, paymentId });
    }
    return jsonResponse({ ok: true, processed: eventType }, 200);
  }

  if (eventType === 'refund.processed' || eventType === 'refund.created') {
    const storedOrder = orderId
      ? await deps.findOrderByProviderOrderId(orderId)
      : paymentId
      ? await deps.findOrderByProviderPaymentId(paymentId)
      : null;
    if (!storedOrder) {
      return jsonResponse({ ok: true, ignored: 'unknown_order' }, 200);
    }

    const refundAmount = typeof refund?.amount === 'number'
      ? refund.amount
      : storedOrder.amount_paise;
    const refundStatus: 'full' | 'partial' =
      refundAmount >= storedOrder.amount_paise ? 'full' : 'partial';

    await deps.recordRefund({
      paymentId,
      orderId: storedOrder.provider_order_id,
      refundStatus,
    });
    return jsonResponse({ ok: true, processed: eventType, refundStatus }, 200);
  }

  return jsonResponse({ ok: true, ignored: eventType }, 200);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const webhookSecret = Deno.env.get('RAZORPAY_WEBHOOK_SECRET');

    if (!supabaseUrl || !serviceRoleKey || !webhookSecret) {
      return jsonResponse({ error: 'Server misconfigured' }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    try {
      return await handleWebhook(req, {
        webhookSecret,
        recordWebhookEvent: async ({
          eventId,
          eventType,
          orderId,
          paymentId,
        }) => {
          const { error } = await admin
            .from('payment_webhook_events')
            .insert({
              event_id: eventId,
              provider: 'razorpay',
              event_type: eventType,
              provider_order_id: orderId,
              provider_payment_id: paymentId,
            });
          if (error) {
            if (error.code === '23505') return 'duplicate';
            throw new Error('Failed to record webhook event');
          }
          return 'recorded';
        },
        findOrderByProviderOrderId: async (orderId) => {
          const { data } = await admin
            .from('payment_orders')
            .select(
              'id, user_id, provider_order_id, plan_code, amount_paise, currency, status',
            )
            .eq('provider_order_id', orderId)
            .maybeSingle();
          return (data as StoredOrder | null) ?? null;
        },
        findOrderByProviderPaymentId: async (paymentId) => {
          const { data } = await admin
            .from('payment_orders')
            .select(
              'id, user_id, provider_order_id, plan_code, amount_paise, currency, status',
            )
            .eq('provider_payment_id', paymentId)
            .maybeSingle();
          return (data as StoredOrder | null) ?? null;
        },
        activatePayment: async ({ orderId, paymentId }) => {
          const { error } = await admin.rpc('activate_razorpay_payment', {
            p_provider_order_id: orderId,
            p_provider_payment_id: paymentId,
          });
          if (error) throw new Error('Failed to activate payment from webhook');
        },
        markPaymentFailed: async ({ orderId, paymentId }) => {
          await admin
            .from('payment_orders')
            .update({
              status: 'failed',
              ...(paymentId ? { provider_payment_id: paymentId } : {}),
            })
            .eq('provider_order_id', orderId)
            .eq('status', 'created');
        },
        recordRefund: async ({ paymentId, orderId, refundStatus }) => {
          const { error } = await admin.rpc('record_razorpay_refund', {
            p_provider_payment_id: paymentId,
            p_provider_order_id: orderId,
            p_refund_status: refundStatus,
          });
          if (error) throw new Error('Failed to record refund');
        },
      });
    } catch (err) {
      return jsonResponse(
        { error: err instanceof Error ? err.message : 'Webhook failed' },
        500,
      );
    }
  });
}
