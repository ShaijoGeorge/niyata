export type PlanCode = 'plus_yearly' | 'plus_lifetime';

export interface PlanDefinition {
  readonly planCode: PlanCode;
  readonly amountPaise: number;
  readonly currency: 'INR';
  readonly durationMonths: number | null;
  readonly label: string;
}

export const PLAN_CATALOG: Record<PlanCode, PlanDefinition> = {
  plus_yearly: {
    planCode: 'plus_yearly',
    amountPaise: 1900,
    currency: 'INR',
    durationMonths: 12,
    label: 'NIYATA Plus Yearly',
  },
  plus_lifetime: {
    planCode: 'plus_lifetime',
    amountPaise: 4900,
    currency: 'INR',
    durationMonths: null,
    label: 'NIYATA Plus Lifetime',
  },
};

export function resolvePlan(planCode: unknown): PlanDefinition | null {
  if (typeof planCode !== 'string') return null;
  const normalized = planCode.trim() as PlanCode;
  return Object.prototype.hasOwnProperty.call(PLAN_CATALOG, normalized)
    ? PLAN_CATALOG[normalized]
    : null;
}

/**
 * Adds calendar months in UTC with deterministic month-end clamping
 * (e.g. 2024-02-29 + 12 months => 2025-02-28).
 */
export function addCalendarMonthsUtc(base: Date, months: number): Date {
  const year = base.getUTCFullYear();
  const month = base.getUTCMonth();
  const day = base.getUTCDate();
  const hours = base.getUTCHours();
  const minutes = base.getUTCMinutes();
  const seconds = base.getUTCSeconds();
  const ms = base.getUTCMilliseconds();

  const targetMonthIndex = month + months;
  const targetYear = year + Math.floor(targetMonthIndex / 12);
  const normalizedMonth = ((targetMonthIndex % 12) + 12) % 12;
  const lastDayOfTargetMonth = new Date(
    Date.UTC(targetYear, normalizedMonth + 1, 0),
  ).getUTCDate();
  const clampedDay = Math.min(day, lastDayOfTargetMonth);

  return new Date(
    Date.UTC(
      targetYear,
      normalizedMonth,
      clampedDay,
      hours,
      minutes,
      seconds,
      ms,
    ),
  );
}

export async function computeHmacSha256Hex(
  secret: string,
  payload: string,
): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, encoder.encode(payload));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

export function constantTimeHexEquals(a: string, b: string): boolean {
  const left = a.trim().toLowerCase();
  const right = b.trim().toLowerCase();
  if (left.length === 0 || left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) {
    diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return diff === 0;
}

export async function verifyCheckoutSignature(params: {
  orderId: string;
  paymentId: string;
  signature: string;
  keySecret: string;
}): Promise<boolean> {
  if (!params.orderId || !params.paymentId || !params.signature || !params.keySecret) {
    return false;
  }
  const expected = await computeHmacSha256Hex(
    params.keySecret,
    `${params.orderId}|${params.paymentId}`,
  );
  return constantTimeHexEquals(expected, params.signature);
}

export async function verifyWebhookSignature(params: {
  rawBody: string;
  signatureHeader: string;
  webhookSecret: string;
}): Promise<boolean> {
  if (!params.rawBody || !params.signatureHeader || !params.webhookSecret) {
    return false;
  }
  const expected = await computeHmacSha256Hex(
    params.webhookSecret,
    params.rawBody,
  );
  return constantTimeHexEquals(expected, params.signatureHeader);
}

export function jsonResponse(
  body: Record<string, unknown>,
  status: number,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

export function razorpayBasicAuthHeader(
  keyId: string,
  keySecret: string,
): string {
  return `Basic ${btoa(`${keyId}:${keySecret}`)}`;
}
