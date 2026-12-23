import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

export type FeedbackType = 'general' | 'issue' | 'idea';
export type FeedbackPlatform =
  | 'android'
  | 'windows'
  | 'ios'
  | 'web'
  | 'macos'
  | 'linux';

export const MAX_SUBJECT_LENGTH = 120;
export const MAX_MESSAGE_LENGTH = 4000;
export const MAX_DETAILS_LENGTH = 2000;
export const MAX_EMAIL_LENGTH = 254;
export const MAX_ATTACHMENT_BYTES = 2 * 1024 * 1024; // 2 MB
export const FEEDBACK_BUCKET = 'feedback-attachments';

const ALLOWED_TYPES = new Set<FeedbackType>(['general', 'issue', 'idea']);
const ALLOWED_PLATFORMS = new Set<FeedbackPlatform>([
  'android',
  'windows',
  'ios',
  'web',
  'macos',
  'linux',
]);
const ALLOWED_MIME_EXT: Record<string, string> = {
  'image/png': 'png',
  'image/jpeg': 'jpg',
  'image/webp': 'webp',
};

const VERSION_REGEX = /^[0-9A-Za-z.+-]{1,32}$/;
const EMAIL_REGEX = /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]{2,}$/;

export interface FeedbackAttachmentInput {
  mimeType: string;
  bytes: Uint8Array;
}

export interface FeedbackInsertRecord {
  feedback_type: FeedbackType;
  subject: string | null;
  message: string;
  additional_details: Record<string, string> | null;
  contact_email: string | null;
  app_version: string;
  platform: FeedbackPlatform;
  attachment_path: string | null;
}

export interface FeedbackSubmitDeps {
  checkRateLimit: (bucketKey: string) => Promise<boolean>;
  uploadAttachment: (params: {
    path: string;
    bytes: Uint8Array;
    contentType: string;
  }) => Promise<void>;
  deleteAttachment: (path: string) => Promise<void>;
  insertSubmission: (
    record: FeedbackInsertRecord,
  ) => Promise<{ id: string; status: string }>;
  generateUuid?: () => string;
  now?: () => Date;
}

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

export function jsonResponse(
  body: Record<string, unknown>,
  status: number,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json',
      ...CORS_HEADERS,
    },
  });
}

export function decodeBase64(base64: string): Uint8Array | null {
  const cleaned = base64.replace(/\s+/g, '');
  if (cleaned.length === 0 || cleaned.length % 4 !== 0) {
    return null;
  }
  try {
    const binary = atob(cleaned);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return bytes;
  } catch {
    return null;
  }
}

export function matchesImageMagicBytes(
  mimeType: string,
  bytes: Uint8Array,
): boolean {
  if (mimeType === 'image/png') {
    return (
      bytes.length >= 8 &&
      bytes[0] === 0x89 &&
      bytes[1] === 0x50 &&
      bytes[2] === 0x4e &&
      bytes[3] === 0x47 &&
      bytes[4] === 0x0d &&
      bytes[5] === 0x0a &&
      bytes[6] === 0x1a &&
      bytes[7] === 0x0a
    );
  }
  if (mimeType === 'image/jpeg') {
    return (
      bytes.length >= 3 &&
      bytes[0] === 0xff &&
      bytes[1] === 0xd8 &&
      bytes[2] === 0xff
    );
  }
  if (mimeType === 'image/webp') {
    return (
      bytes.length >= 12 &&
      bytes[0] === 0x52 &&
      bytes[1] === 0x49 &&
      bytes[2] === 0x46 &&
      bytes[3] === 0x46 &&
      bytes[8] === 0x57 &&
      bytes[9] === 0x45 &&
      bytes[10] === 0x42 &&
      bytes[11] === 0x50
    );
  }
  return false;
}

export async function deriveRateLimitBucketKey(
  req: Request,
  now: Date,
): Promise<string> {
  const forwardedFor = req.headers.get('x-forwarded-for') ?? '';
  const firstIp = forwardedFor.split(',')[0]?.trim() ?? '';
  const rawIp =
    req.headers.get('cf-connecting-ip')?.trim() ||
    firstIp ||
    req.headers.get('x-real-ip')?.trim() ||
    'unknown';
  const dayBucket = now.toISOString().slice(0, 10);
  const data = new TextEncoder().encode(`niyata-fb:${dayBucket}:${rawIp}`);
  const digest = await crypto.subtle.digest('SHA-256', data);
  const hex = Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
  return `${dayBucket}:${hex.slice(0, 32)}`;
}

function optionalTrimmedString(value: unknown): string | null {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length === 0 ? null : trimmed;
}

export async function handleFeedbackSubmit(
  req: Request,
  deps: FeedbackSubmitDeps,
): Promise<Response> {
  if (req.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const now = (deps.now ?? (() => new Date()))();
  const bucketKey = await deriveRateLimitBucketKey(req, now);
  let allowed = false;
  try {
    allowed = await deps.checkRateLimit(bucketKey);
  } catch {
    return jsonResponse(
      { error: 'Unable to process feedback right now. Please try again.' },
      503,
    );
  }
  if (!allowed) {
    return jsonResponse(
      {
        error:
          'Too many feedback submissions from this network. Please wait before trying again.',
      },
      429,
    );
  }

  let body: Record<string, unknown>;
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return jsonResponse({ error: 'Invalid JSON body' }, 400);
    }
    body = parsed as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const rawType = typeof body.feedback_type === 'string'
    ? body.feedback_type.trim().toLowerCase()
    : '';
  if (!ALLOWED_TYPES.has(rawType as FeedbackType)) {
    return jsonResponse(
      { error: 'Invalid feedback_type. Expected general, issue, or idea.' },
      400,
    );
  }
  const feedbackType = rawType as FeedbackType;

  if (body.subject !== undefined && body.subject !== null && typeof body.subject !== 'string') {
    return jsonResponse({ error: 'Invalid subject format.' }, 400);
  }
  const subject = optionalTrimmedString(body.subject);
  if (feedbackType === 'issue' && !subject) {
    return jsonResponse({ error: 'Issue summary is required.' }, 400);
  }
  if (feedbackType === 'idea' && !subject) {
    return jsonResponse({ error: 'Idea title is required.' }, 400);
  }
  if (subject && subject.length > MAX_SUBJECT_LENGTH) {
    return jsonResponse(
      { error: `Subject must be at most ${MAX_SUBJECT_LENGTH} characters.` },
      400,
    );
  }

  if (typeof body.message !== 'string') {
    return jsonResponse({ error: 'Message is required.' }, 400);
  }
  const message = body.message.trim();
  if (message.length === 0) {
    return jsonResponse({ error: 'Message cannot be empty.' }, 400);
  }
  if (message.length > MAX_MESSAGE_LENGTH) {
    return jsonResponse(
      { error: `Message must be at most ${MAX_MESSAGE_LENGTH} characters.` },
      400,
    );
  }

  if (
    body.steps_to_reproduce !== undefined &&
    body.steps_to_reproduce !== null &&
    typeof body.steps_to_reproduce !== 'string'
  ) {
    return jsonResponse({ error: 'Invalid steps_to_reproduce format.' }, 400);
  }
  if (
    body.expected_behavior !== undefined &&
    body.expected_behavior !== null &&
    typeof body.expected_behavior !== 'string'
  ) {
    return jsonResponse({ error: 'Invalid expected_behavior format.' }, 400);
  }

  const stepsToReproduce = optionalTrimmedString(body.steps_to_reproduce);
  const expectedBehavior = optionalTrimmedString(body.expected_behavior);

  if (
    feedbackType !== 'issue' &&
    (stepsToReproduce !== null || expectedBehavior !== null)
  ) {
    return jsonResponse(
      { error: 'Issue details are only supported for issue reports.' },
      400,
    );
  }
  if (stepsToReproduce && stepsToReproduce.length > MAX_DETAILS_LENGTH) {
    return jsonResponse(
      {
        error:
          `Steps to reproduce must be at most ${MAX_DETAILS_LENGTH} characters.`,
      },
      400,
    );
  }
  if (expectedBehavior && expectedBehavior.length > MAX_DETAILS_LENGTH) {
    return jsonResponse(
      {
        error:
          `Expected behavior must be at most ${MAX_DETAILS_LENGTH} characters.`,
      },
      400,
    );
  }

  if (
    body.contact_email !== undefined &&
    body.contact_email !== null &&
    typeof body.contact_email !== 'string'
  ) {
    return jsonResponse({ error: 'Invalid contact_email format.' }, 400);
  }
  const contactEmail = optionalTrimmedString(body.contact_email);
  if (contactEmail) {
    if (
      contactEmail.length > MAX_EMAIL_LENGTH ||
      !EMAIL_REGEX.test(contactEmail)
    ) {
      return jsonResponse({ error: 'Please enter a valid contact email.' }, 400);
    }
  }

  const appVersion = typeof body.app_version === 'string'
    ? body.app_version.trim()
    : '';
  if (!VERSION_REGEX.test(appVersion)) {
    return jsonResponse({ error: 'Invalid app_version.' }, 400);
  }

  const rawPlatform = typeof body.platform === 'string'
    ? body.platform.trim().toLowerCase()
    : '';
  if (!ALLOWED_PLATFORMS.has(rawPlatform as FeedbackPlatform)) {
    return jsonResponse({ error: 'Invalid platform.' }, 400);
  }
  const platform = rawPlatform as FeedbackPlatform;

  let attachmentInput: FeedbackAttachmentInput | null = null;
  if (body.attachment !== undefined && body.attachment !== null) {
    if (feedbackType !== 'issue') {
      return jsonResponse(
        { error: 'Screenshots are only supported for issue reports.' },
        400,
      );
    }
    if (typeof body.attachment !== 'object' || Array.isArray(body.attachment)) {
      return jsonResponse({ error: 'Invalid attachment payload.' }, 400);
    }
    const rawAttachment = body.attachment as Record<string, unknown>;
    const mimeType = typeof rawAttachment.mime_type === 'string'
      ? rawAttachment.mime_type.trim().toLowerCase()
      : '';
    if (!ALLOWED_MIME_EXT[mimeType]) {
      return jsonResponse(
        { error: 'Unsupported screenshot format. Use PNG, JPG, or WEBP.' },
        400,
      );
    }
    const base64Data = typeof rawAttachment.base64_data === 'string'
      ? rawAttachment.base64_data
      : '';
    const decoded = decodeBase64(base64Data);
    if (!decoded || decoded.length === 0) {
      return jsonResponse({ error: 'Invalid screenshot data.' }, 400);
    }
    if (decoded.length > MAX_ATTACHMENT_BYTES) {
      return jsonResponse(
        { error: 'Screenshot exceeds the 2 MB size limit.' },
        400,
      );
    }
    if (!matchesImageMagicBytes(mimeType, decoded)) {
      return jsonResponse(
        { error: 'Screenshot file contents do not match its image type.' },
        400,
      );
    }
    attachmentInput = { mimeType, bytes: decoded };
  }

  let uploadedPath: string | null = null;
  if (attachmentInput) {
    const ext = ALLOWED_MIME_EXT[attachmentInput.mimeType];
    const uuid = (deps.generateUuid ?? (() => crypto.randomUUID()))();
    const yearMonth = now.toISOString().slice(0, 7).replace('-', '/');
    uploadedPath = `issues/${yearMonth}/${uuid}.${ext}`;
    try {
      await deps.uploadAttachment({
        path: uploadedPath,
        bytes: attachmentInput.bytes,
        contentType: attachmentInput.mimeType,
      });
    } catch {
      return jsonResponse(
        { error: 'Failed to upload screenshot. Please try again.' },
        502,
      );
    }
  }

  const additionalDetails: Record<string, string> = {};
  if (stepsToReproduce) {
    additionalDetails.steps_to_reproduce = stepsToReproduce;
  }
  if (expectedBehavior) {
    additionalDetails.expected_behavior = expectedBehavior;
  }

  try {
    const inserted = await deps.insertSubmission({
      feedback_type: feedbackType,
      subject,
      message,
      additional_details: Object.keys(additionalDetails).length > 0
        ? additionalDetails
        : null,
      contact_email: contactEmail,
      app_version: appVersion,
      platform,
      attachment_path: uploadedPath,
    });

    return jsonResponse(
      {
        ok: true,
        submission_id: inserted.id,
        feedback_type: feedbackType,
        status: inserted.status,
      },
      201,
    );
  } catch {
    if (uploadedPath) {
      try {
        await deps.deleteAttachment(uploadedPath);
      } catch {
        // Best-effort cleanup to prevent orphaned screenshots.
      }
    }
    return jsonResponse(
      { error: 'Failed to save feedback. Please try again.' },
      500,
    );
  }
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: 'Server misconfigured' }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    return handleFeedbackSubmit(req, {
      checkRateLimit: async (bucketKey: string) => {
        const { data, error } = await admin.rpc('check_feedback_rate_limit', {
          p_bucket_key: bucketKey,
          p_max_requests: 10,
          p_window_seconds: 3600,
        });
        if (error) {
          throw error;
        }
        return data === true;
      },
      uploadAttachment: async ({ path, bytes, contentType }) => {
        const { error } = await admin.storage
          .from(FEEDBACK_BUCKET)
          .upload(path, bytes, {
            contentType,
            upsert: false,
          });
        if (error) {
          throw error;
        }
      },
      deleteAttachment: async (path: string) => {
        await admin.storage.from(FEEDBACK_BUCKET).remove([path]);
      },
      insertSubmission: async (record) => {
        const { data, error } = await admin
          .from('feedback_submissions')
          .insert(record)
          .select('id, status')
          .single();
        if (error || !data) {
          throw error ?? new Error('Missing inserted feedback row');
        }
        return { id: data.id as string, status: data.status as string };
      },
    });
  });
}
