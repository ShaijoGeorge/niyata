import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

export const RECENT_AUTH_WINDOW_SECONDS = 900; // 15 minutes

export interface AccountDeleteDeps {
  getUserFromToken: (token: string) => Promise<{ id: string } | null>;
  deleteUserById: (userId: string) => Promise<void>;
  nowSeconds?: () => number;
}

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'Cache-Control': 'no-store',
    },
  });
}

function decodeBase64Url(segment: string): string | null {
  try {
    const base64 = segment.replace(/-/g, '+').replace(/_/g, '/');
    const padLength = (4 - (base64.length % 4)) % 4;
    const padded = base64 + '='.repeat(padLength);
    return atob(padded);
  } catch {
    return null;
  }
}

/**
 * Extracts the latest `amr` Unix timestamp (in seconds) from a JWT payload.
 * Call ONLY after the token signature has been verified by Supabase Auth.
 */
export function extractLatestAmrTimestamp(jwt: string): number | null {
  const parts = jwt.split('.');
  if (parts.length !== 3) return null;
  const decoded = decodeBase64Url(parts[1]);
  if (!decoded) return null;

  let payload: unknown;
  try {
    payload = JSON.parse(decoded);
  } catch {
    return null;
  }
  if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
    return null;
  }

  const amr = (payload as Record<string, unknown>).amr;
  if (!Array.isArray(amr) || amr.length === 0) return null;

  let latest: number | null = null;
  for (const entry of amr) {
    if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
      return null;
    }
    const ts = (entry as Record<string, unknown>).timestamp;
    if (typeof ts !== 'number' || !Number.isFinite(ts) || ts <= 0) {
      return null;
    }
    if (latest === null || ts > latest) {
      latest = ts;
    }
  }
  return latest;
}

export async function handleAccountDelete(
  req: Request,
  deps: AccountDeleteDeps,
): Promise<Response> {
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  const jwt = authHeader.startsWith('Bearer ')
    ? authHeader.slice(7).trim()
    : '';
  if (!jwt) {
    return jsonResponse({ error: 'Missing authorization token' }, 401);
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }
  if (
    !body ||
    typeof body !== 'object' ||
    Array.isArray(body) ||
    (body as Record<string, unknown>).confirm !== 'DELETE'
  ) {
    return jsonResponse({ error: 'Explicit DELETE confirmation required' }, 400);
  }

  const user = await deps.getUserFromToken(jwt);
  if (!user || !user.id) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  const nowSeconds = deps.nowSeconds
    ? deps.nowSeconds()
    : Math.floor(Date.now() / 1000);
  const latestAmr = extractLatestAmrTimestamp(jwt);
  if (
    latestAmr === null ||
    latestAmr > nowSeconds + 60 ||
    nowSeconds - latestAmr > RECENT_AUTH_WINDOW_SECONDS
  ) {
    return jsonResponse(
      {
        error: 'reauth_required',
        message: 'Please sign in again before deleting your account.',
      },
      403,
    );
  }

  try {
    await deps.deleteUserById(user.id);
  } catch {
    return jsonResponse({ error: 'Failed to delete account' }, 500);
  }

  return new Response(null, {
    status: 204,
    headers: { 'Cache-Control': 'no-store' },
  });
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse({ error: 'Server misconfigured' }, 500);
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    return await handleAccountDelete(req, {
      getUserFromToken: async (token: string) => {
        const { data, error } = await userClient.auth.getUser(token);
        if (error || !data.user) return null;
        return { id: data.user.id };
      },
      deleteUserById: async (userId: string) => {
        const { error } = await admin.auth.admin.deleteUser(userId);
        if (error) {
          throw error;
        }
      },
    });
  });
}
