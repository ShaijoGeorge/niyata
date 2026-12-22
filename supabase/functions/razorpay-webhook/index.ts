import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

import {
  jsonResponse,
  razorpayBasicAuthHeader,
  verifyWebhookSignature,
} from '../_shared/razorpay.ts';

export type WebhookProcessResult =
  | { status: 'processed'; refundedAmountPaise?: number }
  | { status: 'duplicate' };

export interface OrderCapturedPayment {
  id: string;
  order_id: string;
  amount: number;
  currency: string;
  status: string;
}

export interface WebhookDeps {
  webhookSecret: string;
  fetchOrderCapturedPayment?: (
    orderId: string,
  ) => Promise<OrderCapturedPayment | null>;
  processPaymentEvent: (params: {
    eventId: string;
    eventType: 'payment.captured' | 'order.paid' | 'payment.failed';
    orderId: string;
    paymentId: string | null;
    amountPaise: number | null;
    currency: string | null;
  }) => Promise<WebhookProcessResult>;
  processRefundEvent: (params: {
    eventId: string;
    eventType: 'refund.created' | 'refund.processed' | 'refund.failed';
    refundId: string;
    paymentId: string | null;
    orderId: string | null;
    amountPaise: number;
    currency: string;
    refundStatus: 'pending' | 'processed' | 'failed';
  }) => Promise<WebhookProcessResult>;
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

  const payloadMap = payload.payload as Record<string, unknown> | undefined;
  const payment = (payloadMap?.payment as Record<string, unknown> | undefined)
    ?.entity as Record<string, unknown> | undefined;
  const order = (payloadMap?.order as Record<string, unknown> | undefined)
    ?.entity as Record<string, unknown> | undefined;
  const refund = (payloadMap?.refund as Record<string, unknown> | undefined)
    ?.entity as Record<string, unknown> | undefined;

  const orderId = (typeof payment?.order_id === 'string'
    ? payment.order_id
    : typeof order?.id === 'string'
    ? order.id
    : null)?.trim() || null;
  let paymentId = (typeof payment?.id === 'string'
    ? payment.id
    : typeof refund?.payment_id === 'string'
    ? refund.payment_id
    : null)?.trim() || null;

  if (
    eventType === 'payment.captured' ||
    eventType === 'order.paid' ||
    eventType === 'payment.failed'
  ) {
    if (!orderId) {
      return jsonResponse({ error: 'Missing order identifier' }, 400);
    }

    let amountPaise = typeof payment?.amount === 'number'
      ? payment.amount
      : typeof order?.amount_paid === 'number'
      ? order.amount_paid
      : typeof order?.amount === 'number'
      ? order.amount
      : null;
    let currency = typeof payment?.currency === 'string'
      ? payment.currency
      : typeof order?.currency === 'string'
      ? order.currency
      : null;

    // order.paid may omit payment.entity; fetch authoritative captured payment from Razorpay.
    if (eventType === 'order.paid' && !paymentId) {
      if (!deps.fetchOrderCapturedPayment) {
        return jsonResponse(
          { error: 'Unable to resolve captured payment for order.paid' },
          502,
        );
      }
      const capturedPayment = await deps.fetchOrderCapturedPayment(orderId);
      if (!capturedPayment || capturedPayment.status !== 'captured') {
        return jsonResponse(
          { error: 'No captured payment found for order.paid' },
          409,
        );
      }
      paymentId = capturedPayment.id;
      amountPaise = capturedPayment.amount;
      currency = capturedPayment.currency;
    }

    if (eventType !== 'payment.failed' && !paymentId) {
      return jsonResponse({ error: 'Missing payment identifier' }, 400);
    }

    const result = await deps.processPaymentEvent({
      eventId,
      eventType,
      orderId,
      paymentId,
      amountPaise,
      currency,
    });
    if (result.status === 'duplicate') {
      return jsonResponse({ ok: true, duplicate: true }, 200);
    }
    return jsonResponse({ ok: true, processed: eventType }, 200);
  }

  if (
    eventType === 'refund.created' ||
    eventType === 'refund.processed' ||
    eventType === 'refund.failed'
  ) {
    const refundId = typeof refund?.id === 'string' ? refund.id.trim() : '';
    const refundAmount = typeof refund?.amount === 'number'
      ? refund.amount
      : null;
    const refundCurrency = typeof refund?.currency === 'string'
      ? refund.currency.trim()
      : 'INR';

    if (!refundId || refundAmount === null || refundAmount <= 0 || (!paymentId && !orderId)) {
      return jsonResponse({ error: 'Missing refund fields' }, 400);
    }

    const refundStatus = eventType === 'refund.processed'
      ? 'processed'
      : eventType === 'refund.failed'
      ? 'failed'
      : 'pending';

    const result = await deps.processRefundEvent({
      eventId,
      eventType,
      refundId,
      paymentId,
      orderId,
      amountPaise: refundAmount,
      currency: refundCurrency,
      refundStatus,
    });

    if (result.status === 'duplicate') {
      return jsonResponse({ ok: true, duplicate: true }, 200);
    }
    return jsonResponse(
      {
        ok: true,
        processed: eventType,
        refundStatus,
        refundedAmountPaise: result.refundedAmountPaise ?? 0,
      },
      200,
    );
  }

  return jsonResponse({ ok: true, ignored: eventType }, 200);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const webhookSecret = Deno.env.get('RAZORPAY_WEBHOOK_SECRET');
    const razorpayKeyId = Deno.env.get('RAZORPAY_KEY_ID');
    const razorpayKeySecret = Deno.env.get('RAZORPAY_KEY_SECRET');

    if (!supabaseUrl || !serviceRoleKey || !webhookSecret) {
      return jsonResponse({ error: 'Server misconfigured' }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    try {
      return await handleWebhook(req, {
        webhookSecret,
        fetchOrderCapturedPayment: razorpayKeyId && razorpayKeySecret
          ? async (orderId) => {
              const res = await fetch(
                `https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}/payments`,
                {
                  headers: {
                    Authorization: razorpayBasicAuthHeader(
                      razorpayKeyId,
                      razorpayKeySecret,
                    ),
                  },
                },
              );
              if (!res.ok) return null;
              const body = (await res.json()) as {
                items?: OrderCapturedPayment[];
              };
              return (
                body.items?.find((item) => item.status === 'captured') ?? null
              );
            }
          : undefined,
        processPaymentEvent: async ({
          eventId,
          eventType,
          orderId,
          paymentId,
          amountPaise,
          currency,
        }) => {
          const { data, error } = await admin.rpc(
            'process_razorpay_payment_webhook',
            {
              p_event_id: eventId,
              p_event_type: eventType,
              p_provider_order_id: orderId,
              p_provider_payment_id: paymentId,
              p_amount_paise: amountPaise,
              p_currency: currency,
            },
          );
          if (error) {
            throw new Error(error.message || 'Payment webhook processing failed');
          }
          const status = (data as Record<string, unknown> | null)?.status;
          return status === 'duplicate'
            ? { status: 'duplicate' }
            : { status: 'processed' };
        },
        processRefundEvent: async ({
          eventId,
          eventType,
          refundId,
          paymentId,
          orderId,
          amountPaise,
          currency,
          refundStatus,
        }) => {
          const { data, error } = await admin.rpc(
            'process_razorpay_refund_webhook',
            {
              p_event_id: eventId,
              p_event_type: eventType,
              p_provider_refund_id: refundId,
              p_provider_payment_id: paymentId,
              p_provider_order_id: orderId,
              p_amount_paise: amountPaise,
              p_currency: currency,
              p_refund_status: refundStatus,
            },
          );
          if (error) {
            throw new Error(error.message || 'Refund webhook processing failed');
          }
          const row = data as Record<string, unknown> | null;
          if (row?.status === 'duplicate') {
            return { status: 'duplicate' };
          }
          return {
            status: 'processed',
            refundedAmountPaise: typeof row?.refunded_amount_paise === 'number'
              ? row.refunded_amount_paise
              : 0,
          };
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
