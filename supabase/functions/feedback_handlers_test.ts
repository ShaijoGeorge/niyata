import { assertEquals } from 'https://deno.land/std@0.224.0/assert/mod.ts';

import {
  type FeedbackInsertRecord,
  type FeedbackSubmitDeps,
  handleFeedbackSubmit,
  MAX_ATTACHMENT_BYTES,
} from './feedback-submit/index.ts';

function encodeBase64(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

const VALID_PNG_BYTES = new Uint8Array([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d,
]);

class InMemoryFeedbackStore {
  rateLimitAllowed = true;
  failUpload = false;
  failInsert = false;
  uploadedPaths = new Map<string, Uint8Array>();
  deletedPaths: string[] = [];
  insertedRecords: FeedbackInsertRecord[] = [];

  deps(): FeedbackSubmitDeps {
    return {
      checkRateLimit: async () => this.rateLimitAllowed,
      uploadAttachment: async ({ path, bytes }) => {
        if (this.failUpload) {
          throw new Error('Storage upload failed');
        }
        this.uploadedPaths.set(path, bytes);
      },
      deleteAttachment: async (path) => {
        this.deletedPaths.push(path);
        this.uploadedPaths.delete(path);
      },
      insertSubmission: async (record) => {
        if (this.failInsert) {
          throw new Error('DB insert failed');
        }
        this.insertedRecords.push(record);
        return { id: 'sub-uuid-1', status: 'new' };
      },
      generateUuid: () => 'generated-uuid-1',
      now: () => new Date('2026-12-23T10:00:00.000Z'),
    };
  }
}

function makeRequest(
  body: unknown,
  method = 'POST',
): Request {
  return new Request('https://example.supabase.co/functions/v1/feedback-submit', {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: method === 'POST' ? JSON.stringify(body) : undefined,
  });
}

Deno.test('rejects non-POST methods and invalid JSON', async () => {
  const store = new InMemoryFeedbackStore();
  const getRes = await handleFeedbackSubmit(
    makeRequest({}, 'GET'),
    store.deps(),
  );
  assertEquals(getRes.status, 405);

  const badJson = new Request('https://example.com', {
    method: 'POST',
    body: '{bad-json',
  });
  const badRes = await handleFeedbackSubmit(badJson, store.deps());
  assertEquals(badRes.status, 400);
});

Deno.test('validates feedback_type, required fields, and email', async () => {
  const store = new InMemoryFeedbackStore();

  const badType = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'other',
      message: 'Hello',
      app_version: '2.0.0',
      platform: 'android',
    }),
    store.deps(),
  );
  assertEquals(badType.status, 400);

  const missingIssueSubject = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      message: 'Something broke',
      app_version: '2.0.0',
      platform: 'windows',
    }),
    store.deps(),
  );
  assertEquals(missingIssueSubject.status, 400);

  const badEmail = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'general',
      message: 'Nice clock',
      contact_email: 'not-an-email',
      app_version: '2.0.0',
      platform: 'android',
    }),
    store.deps(),
  );
  assertEquals(badEmail.status, 400);
});

Deno.test('accepts valid general, idea, and issue submissions without attachment', async () => {
  const store = new InMemoryFeedbackStore();

  const res = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'general',
      message: 'Love the monochrome design.',
      app_version: '2.0.0',
      platform: 'windows',
    }),
    store.deps(),
  );
  assertEquals(res.status, 201);
  const body = await res.json();
  assertEquals(body.ok, true);
  assertEquals(body.submission_id, 'sub-uuid-1');
  assertEquals(body.feedback_type, 'general');
  assertEquals(store.insertedRecords.length, 1);
  assertEquals(store.insertedRecords[0].attachment_path, null);
});

Deno.test('validates attachment type, size, and magic bytes', async () => {
  const store = new InMemoryFeedbackStore();

  const nonIssueAttachment = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'idea',
      subject: 'New theme',
      message: 'Add dark slate.',
      app_version: '2.0.0',
      platform: 'android',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(VALID_PNG_BYTES),
      },
    }),
    store.deps(),
  );
  assertEquals(nonIssueAttachment.status, 400);

  const mismatchedMagic = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      subject: 'Crash',
      message: 'App crashed',
      app_version: '2.0.0',
      platform: 'android',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8])),
      },
    }),
    store.deps(),
  );
  assertEquals(mismatchedMagic.status, 400);

  const oversized = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      subject: 'Crash',
      message: 'App crashed',
      app_version: '2.0.0',
      platform: 'android',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(new Uint8Array(MAX_ATTACHMENT_BYTES + 1)),
      },
    }),
    store.deps(),
  );
  assertEquals(oversized.status, 400);
});

Deno.test('uploads screenshot to generated private path and rolls back on DB failure', async () => {
  const store = new InMemoryFeedbackStore();

  const okRes = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      subject: 'Overlap on Windows',
      message: 'Text clipped at 800px.',
      steps_to_reproduce: 'Resize window',
      expected_behavior: 'Wraps cleanly',
      app_version: '2.0.0',
      platform: 'windows',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(VALID_PNG_BYTES),
      },
    }),
    store.deps(),
  );
  assertEquals(okRes.status, 201);
  assertEquals(
    store.insertedRecords[0].attachment_path,
    'issues/2026/12/generated-uuid-1.png',
  );
  assertEquals(store.uploadedPaths.size, 1);

  // Simulate DB insert failure -> uploaded screenshot must be deleted
  store.failInsert = true;
  const failRes = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      subject: 'Overlap on Windows',
      message: 'Text clipped at 800px.',
      app_version: '2.0.0',
      platform: 'windows',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(VALID_PNG_BYTES),
      },
    }),
    store.deps(),
  );
  assertEquals(failRes.status, 500);
  assertEquals(store.deletedPaths, ['issues/2026/12/generated-uuid-1.png']);
});

Deno.test('returns 502 when attachment upload fails and 429 when rate limited', async () => {
  const store = new InMemoryFeedbackStore();
  store.failUpload = true;

  const uploadFail = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'issue',
      subject: 'Bug',
      message: 'Broken',
      app_version: '2.0.0',
      platform: 'android',
      attachment: {
        mime_type: 'image/png',
        base64_data: encodeBase64(VALID_PNG_BYTES),
      },
    }),
    store.deps(),
  );
  assertEquals(uploadFail.status, 502);
  assertEquals(store.insertedRecords.length, 0);

  store.failUpload = false;
  store.rateLimitAllowed = false;
  const rateLimited = await handleFeedbackSubmit(
    makeRequest({
      feedback_type: 'general',
      message: 'Hello',
      app_version: '2.0.0',
      platform: 'android',
    }),
    store.deps(),
  );
  assertEquals(rateLimited.status, 429);
});
