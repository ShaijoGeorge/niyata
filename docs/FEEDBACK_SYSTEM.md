# Niyata Feedback System

Accessible from **Settings -> Help & Support -> Feedback** without signing in.

## Categories

- **General Feedback (`general`)**: Message required; subject and contact email optional.
- **Report an Issue (`issue`)**: Issue summary and "What happened?" required; screenshot (PNG, JPG, WEBP up to 2 MB) and contact email optional.
- **Share an Idea (`idea`)**: Idea title and description required; contact email optional.

## Privacy & Security

- No sign-in required; user IDs, account emails, and analytics `installation_id` are never sent.
- Only `app_version` and `platform` are included alongside user-entered fields.
- PNG and JPEG metadata (EXIF/text chunks) is stripped on-device before upload.
- `public.feedback_submissions`, `public.feedback_rate_limits`, and the private `feedback-attachments` Storage bucket have no `anon` or `authenticated` access; all writes run through the `feedback-submit` Edge Function using `SUPABASE_SERVICE_ROLE_KEY`.

## Supabase Dashboard Setup

1. **SQL Migration**: Run [`supabase/migrations/20261223000000_feedback_system.sql`](../supabase/migrations/20261223000000_feedback_system.sql) in **SQL Editor**.
2. **Edge Function**: Create `feedback-submit` in **Edge Functions** using [`supabase/functions/feedback-submit/index.ts`](../supabase/functions/feedback-submit/index.ts) and disable **Verify JWT** so unauthenticated users can submit.
3. **Storage & Secrets**: Confirm `feedback-attachments` is **Private** in **Storage**, and `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` are available in **Edge Functions -> Secrets** (never add `SUPABASE_SERVICE_ROLE_KEY` to Flutter).

## Platform Notes (Android & Windows)

- Uses `file_selector` (`^1.0.3`) for native image selection on Android and Windows without camera permissions.
- Feedback screens constrain content to `maxWidth: 600` for balanced desktop and mobile layouts.
