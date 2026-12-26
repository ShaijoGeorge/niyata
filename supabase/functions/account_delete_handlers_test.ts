import { assertEquals } from 'https://deno.land/std@0.224.0/assert/mod.ts';

import {
  type AccountDeleteDeps,
  extractLatestAmrTimestamp,
  handleAccountDelete,
  RECENT_AUTH_WINDOW_SECONDS,
} from './account-delete/index.ts';

function encodeBase64Url(obj: unknown): string {
  const json = JSON.stringify(obj);
  return btoa(json).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function makeFakeJwt(payload: Record<string, unknown>): string {
  return `${encodeBase64Url({ alg: 'HS256', typ: 'JWT' })}.${encodeBase64Url(payload)}.sig`;
}

function makeRequest(
  jwt: string | null,
  body: unknown = { confirm: 'DELETE' },
  method = 'POST',
): Request {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
  };
  if (jwt !== null) {
    headers.Authorization = `Bearer ${jwt}`;
  }
  return new Request('https://example.supabase.co/functions/v1/account-delete', {
    method,
    headers,
    body: method === 'POST' ? JSON.stringify(body) : undefined,
  });
}

function makeDeps(overrides: Partial<AccountDeleteDeps> = {}) {
  let deletedUserId: string | null = null;
  const deps: AccountDeleteDeps = {
    getUserFromToken: async () => ({ id: 'verified-user-123' }),
    deleteUserById: async (userId) => {
      deletedUserId = userId;
    },
    nowSeconds: () => 1_800_000_000,
    ...overrides,
  };
  return {
    deps,
    getDeletedUserId: () => deletedUserId,
  };
}

Deno.test('rejects non-POST methods with 405 and no-store', async () => {
  const { deps, getDeletedUserId } = makeDeps();
  const res = await handleAccountDelete(makeRequest('tok', undefined, 'GET'), deps);
  assertEquals(res.status, 405);
  assertEquals(res.headers.get('Cache-Control'), 'no-store');
  assertEquals(getDeletedUserId(), null);
});

Deno.test('rejects missing bearer token with 401', async () => {
  const { deps, getDeletedUserId } = makeDeps();
  const res = await handleAccountDelete(makeRequest(null), deps);
  assertEquals(res.status, 401);
  assertEquals(getDeletedUserId(), null);
});

Deno.test('rejects missing or wrong confirm payload with 400', async () => {
  const now = 1_800_000_000;
  const jwt = makeFakeJwt({ amr: [{ method: 'oauth', timestamp: now - 10 }] });
  const { deps, getDeletedUserId } = makeDeps({ nowSeconds: () => now });

  const missing = await handleAccountDelete(makeRequest(jwt, {}), deps);
  assertEquals(missing.status, 400);

  const wrong = await handleAccountDelete(makeRequest(jwt, { confirm: 'delete' }), deps);
  assertEquals(wrong.status, 400);
  assertEquals(getDeletedUserId(), null);
});

Deno.test('rejects invalid JWT when getUserFromToken returns null', async () => {
  const now = 1_800_000_000;
  const jwt = makeFakeJwt({ amr: [{ method: 'otp', timestamp: now - 5 }] });
  const { deps, getDeletedUserId } = makeDeps({
    getUserFromToken: async () => null,
    nowSeconds: () => now,
  });

  const res = await handleAccountDelete(makeRequest(jwt), deps);
  assertEquals(res.status, 401);
  assertEquals(getDeletedUserId(), null);
});

Deno.test('rejects missing, malformed, future, or stale amr with 403 reauth_required', async () => {
  const now = 1_800_000_000;
  const { deps, getDeletedUserId } = makeDeps({ nowSeconds: () => now });

  const cases = [
    makeFakeJwt({ sub: 'u1' }),
    makeFakeJwt({ amr: [] }),
    makeFakeJwt({ amr: [{ method: 'otp', timestamp: 'bad' }] }),
    makeFakeJwt({ amr: [{ method: 'otp', timestamp: now + 300 }] }),
    makeFakeJwt({
      amr: [{ method: 'oauth', timestamp: now - RECENT_AUTH_WINDOW_SECONDS - 1 }],
    }),
  ];

  for (const jwt of cases) {
    const res = await handleAccountDelete(makeRequest(jwt), deps);
    assertEquals(res.status, 403);
    const body = await res.json();
    assertEquals(body.error, 'reauth_required');
  }
  assertEquals(getDeletedUserId(), null);
});

Deno.test('returns 500 without leaking raw error when deleteUserById throws', async () => {
  const now = 1_800_000_000;
  const jwt = makeFakeJwt({ amr: [{ method: 'otp', timestamp: now - 10 }] });
  const { deps } = makeDeps({
    nowSeconds: () => now,
    deleteUserById: async () => {
      throw new Error('sensitive db stack trace');
    },
  });

  const res = await handleAccountDelete(makeRequest(jwt), deps);
  assertEquals(res.status, 500);
  const body = await res.json();
  assertEquals(body.error, 'Failed to delete account');
});

Deno.test('deletes only verified user id ignoring body user_id and returns 204', async () => {
  const now = 1_800_000_000;
  const jwt = makeFakeJwt({
    amr: [
      { method: 'oauth', timestamp: now - 5000 },
      { method: 'otp', timestamp: now - 30 },
    ],
  });
  const { deps, getDeletedUserId } = makeDeps({ nowSeconds: () => now });

  assertEquals(extractLatestAmrTimestamp(jwt), now - 30);

  const res = await handleAccountDelete(
    makeRequest(jwt, { confirm: 'DELETE', user_id: 'attacker-target' }),
    deps,
  );
  assertEquals(res.status, 204);
  assertEquals(res.headers.get('Cache-Control'), 'no-store');
  assertEquals(getDeletedUserId(), 'verified-user-123');
});
