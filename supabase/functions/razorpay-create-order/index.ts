import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

import {
  jsonResponse,
  type PlanCode,
  razorpayBasicAuthHeader,
  resolvePlan,
} from '../_shared/razorpay.ts';

export interface CreateOrderDeps {
  getUserFromToken: (token: string) => Promise<{ id: string } | null>;
  hasActiveLifetime: (userId: string) => Promise<boolean>;
  createRazorpayOrder: (params: {
    amountPaise: number;
    currency: 'INR';
    receipt: string;
    notes: Record<string, string>;
  }) => Promise<{ id: string; amount: number; currency: string }>;
  insertPendingOrder: (params: {
    userId: string;
    providerOrderId: string;
    planCode: PlanCode;
    amountPaise: number;
    currency: 'INR';
  }) => Promise<void>;
  keyId: string;
}

export async function handleCreateOrder(
  req: Request,
  deps: CreateOrderDeps,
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

  const plan = resolvePlan(body.plan_code);
  if (!plan) {
    return jsonResponse({ error: 'Invalid plan_code' }, 400);
  }

  if (await deps.hasActiveLifetime(user.id)) {
    return jsonResponse(
      { error: 'Lifetime Plus entitlement is already active for this account.' },
      409,
    );
  }

  const receipt = `niyata_${crypto.randomUUID().replace(/-/g, '').slice(0, 24)}`;
  const order = await deps.createRazorpayOrder({
    amountPaise: plan.amountPaise,
    currency: plan.currency,
    receipt,
    notes: {
      user_id: user.id,
      plan_code: plan.planCode,
    },
  });

  if (order.amount !== plan.amountPaise || order.currency !== plan.currency) {
    return jsonResponse({ error: 'Provider order mismatch' }, 502);
  }

  await deps.insertPendingOrder({
    userId: user.id,
    providerOrderId: order.id,
    planCode: plan.planCode,
    amountPaise: plan.amountPaise,
    currency: plan.currency,
  });

  return jsonResponse(
    {
      order_id: order.id,
      amount_paise: plan.amountPaise,
      currency: plan.currency,
      plan_code: plan.planCode,
      key_id: deps.keyId,
    },
    200,
  );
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
      return await handleCreateOrder(req, {
        keyId: razorpayKeyId,
        getUserFromToken: async (token) => {
          const { data, error } = await admin.auth.getUser(token);
          return !error && data.user ? { id: data.user.id } : null;
        },
        hasActiveLifetime: async (userId) => {
          const { data } = await admin
            .from('entitlements')
            .select('status, plan_code')
            .eq('user_id', userId)
            .maybeSingle();
          return (
            data?.status === 'active' && data?.plan_code === 'plus_lifetime'
          );
        },
        createRazorpayOrder: async ({ amountPaise, currency, receipt, notes }) => {
          const res = await fetch('https://api.razorpay.com/v1/orders', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              Authorization: razorpayBasicAuthHeader(
                razorpayKeyId,
                razorpayKeySecret,
              ),
            },
            body: JSON.stringify({
              amount: amountPaise,
              currency,
              receipt,
              notes,
            }),
          });
          if (!res.ok) {
            throw new Error(`Razorpay order creation failed (${res.status})`);
          }
          return await res.json();
        },
        insertPendingOrder: async ({
          userId,
          providerOrderId,
          planCode,
          amountPaise,
          currency,
        }) => {
          const { error } = await admin.from('payment_orders').insert({
            user_id: userId,
            provider: 'razorpay',
            provider_order_id: providerOrderId,
            plan_code: planCode,
            amount_paise: amountPaise,
            currency,
            status: 'created',
          });
          if (error) {
            throw new Error('Failed to store payment order');
          }
        },
      });
    } catch (err) {
      return jsonResponse(
        { error: err instanceof Error ? err.message : 'Order creation failed' },
        502,
      );
    }
  });
}
