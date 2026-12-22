import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

import {
  jsonResponse,
  type PlanCode,
  razorpayBasicAuthHeader,
  verifyCheckoutSignature,
} from '../_shared/razorpay.ts';

export interface StoredOrder {
  id: string;
  user_id: string;
  provider_order_id: string;
  plan_code: PlanCode;
  amount_paise: number;
  currency: string;
  status: string;
}

export interface RazorpayPaymentRecord {
  id: string;
  order_id: string;
  amount: number;
  currency: string;
  status: string;
}

export interface VerifyPaymentDeps {
  getUserFromToken: (token: string) => Promise<{ id: string } | null>;
  findOrderByProviderOrderId: (orderId: string) => Promise<StoredOrder | null>;
  fetchRazorpayPayment: (paymentId: string) => Promise<RazorpayPaymentRecord>;
  activatePayment: (params: {
    orderId: string;
    paymentId: string;
  }) => Promise<Record<string, unknown>>;
  keySecret: string;
}

export async function handleVerifyPayment(
  req: Request,
  deps: VerifyPaymentDeps,
): Promise<Response> {
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader?.startsWith('Bearer ')) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }
  const token = authHeader.slice('Bearer '.length).trim();
  if (!token) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  const user = await deps.getUserFromToken(token);
  if (!user) {
    return jsonResponse({ error: 'Invalid or expired authentication token' }, 401);
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const orderId = typeof body.razorpay_order_id === 'string'
    ? body.razorpay_order_id.trim()
    : '';
  const paymentId = typeof body.razorpay_payment_id === 'string'
    ? body.razorpay_payment_id.trim()
    : '';
  const signature = typeof body.razorpay_signature === 'string'
    ? body.razorpay_signature.trim()
    : '';

  if (!orderId || !paymentId || !signature) {
    return jsonResponse({ error: 'Missing Razorpay verification fields' }, 400);
  }

  const order = await deps.findOrderByProviderOrderId(orderId);
  if (!order) {
    return jsonResponse({ error: 'Payment order not found' }, 404);
  }
  if (order.user_id !== user.id) {
    return jsonResponse({ error: 'Forbidden' }, 403);
  }

  const signatureValid = await verifyCheckoutSignature({
    orderId,
    paymentId,
    signature,
    keySecret: deps.keySecret,
  });
  if (!signatureValid) {
    return jsonResponse({ error: 'Invalid payment signature' }, 400);
  }

  const payment = await deps.fetchRazorpayPayment(paymentId);
  if (
    payment.id !== paymentId ||
    payment.order_id !== order.provider_order_id ||
    payment.amount !== order.amount_paise ||
    payment.currency !== order.currency
  ) {
    return jsonResponse({ error: 'Payment details do not match order' }, 400);
  }

  if (payment.status !== 'captured') {
    return jsonResponse(
      {
        error: 'Payment is not captured yet',
        payment_status: payment.status,
      },
      409,
    );
  }

  const entitlement = await deps.activatePayment({
    orderId: order.provider_order_id,
    paymentId,
  });

  return jsonResponse({ verified: true, entitlement }, 200);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const razorpayKeyId = Deno.env.get('RAZORPAY_KEY_ID');
    const razorpayKeySecret = Deno.env.get('RAZORPAY_KEY_SECRET');

    if (!supabaseUrl || !serviceRoleKey || !razorpayKeyId || !razorpayKeySecret) {
      return jsonResponse({ error: 'Server misconfigured' }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    try {
      return await handleVerifyPayment(req, {
        keySecret: razorpayKeySecret,
        getUserFromToken: async (token) => {
          const { data, error } = await admin.auth.getUser(token);
          return !error && data.user ? { id: data.user.id } : null;
        },
        findOrderByProviderOrderId: async (orderId) => {
          const { data, error } = await admin
            .from('payment_orders')
            .select(
              'id, user_id, provider_order_id, plan_code, amount_paise, currency, status',
            )
            .eq('provider_order_id', orderId)
            .maybeSingle();
          if (error || !data) return null;
          return data as StoredOrder;
        },
        fetchRazorpayPayment: async (paymentId) => {
          const res = await fetch(
            `https://api.razorpay.com/v1/payments/${encodeURIComponent(paymentId)}`,
            {
              headers: {
                Authorization: razorpayBasicAuthHeader(
                  razorpayKeyId,
                  razorpayKeySecret,
                ),
              },
            },
          );
          if (!res.ok) {
            throw new Error(`Razorpay payment lookup failed (${res.status})`);
          }
          return await res.json();
        },
        activatePayment: async ({ orderId, paymentId }) => {
          const { data, error } = await admin.rpc('activate_razorpay_payment', {
            p_provider_order_id: orderId,
            p_provider_payment_id: paymentId,
          });
          if (error) {
            throw new Error('Failed to activate entitlement');
          }
          return (data ?? {}) as Record<string, unknown>;
        },
      });
    } catch (err) {
      return jsonResponse(
        { error: err instanceof Error ? err.message : 'Verification failed' },
        502,
      );
    }
  });
}
