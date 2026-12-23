-- Niyata Feedback System schema, private storage bucket, and rate limiting.
--
-- Security model:
--   * RLS is enabled on feedback_submissions and feedback_rate_limits.
--   * Clients (anon / authenticated) have NO direct table or bucket access.
--   * Only the trusted feedback-submit Edge Function (service_role) writes
--     submissions, checks rate limits, and uploads private screenshots.

-- ---------------------------------------------------------------------------
-- 1. Feedback submissions table
-- ---------------------------------------------------------------------------
create table if not exists public.feedback_submissions (
  id uuid primary key default gen_random_uuid(),
  feedback_type text not null check (feedback_type in ('general', 'issue', 'idea')),
  subject text check (subject is null or char_length(subject) <= 120),
  message text not null check (
    char_length(trim(message)) > 0 and char_length(message) <= 4000
  ),
  additional_details jsonb check (
    additional_details is null or pg_column_size(additional_details) <= 8192
  ),
  contact_email text check (
    contact_email is null or char_length(contact_email) <= 254
  ),
  app_version text not null check (char_length(app_version) <= 32),
  platform text not null check (
    platform in ('android', 'windows', 'ios', 'web', 'macos', 'linux')
  ),
  attachment_path text check (
    attachment_path is null or char_length(attachment_path) <= 512
  ),
  status text not null default 'new' check (
    status in ('new', 'triaged', 'resolved', 'archived')
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint feedback_issue_requires_subject check (
    feedback_type = 'general'
    or (subject is not null and char_length(trim(subject)) > 0)
  ),
  constraint feedback_attachment_issue_only check (
    attachment_path is null or feedback_type = 'issue'
  )
);

create index if not exists idx_feedback_submissions_created_at
  on public.feedback_submissions (created_at desc);

create index if not exists idx_feedback_submissions_type_status
  on public.feedback_submissions (feedback_type, status, created_at desc);

alter table public.feedback_submissions enable row level security;

drop trigger if exists feedback_submissions_set_updated_at on public.feedback_submissions;
create trigger feedback_submissions_set_updated_at
  before update on public.feedback_submissions
  for each row execute function public.set_updated_at();

-- Intentionally NO policies for anon or authenticated.
-- Only service_role (Edge Functions) may read or write feedback_submissions.
revoke all on public.feedback_submissions from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Privacy-preserving rate limit buckets (hashed IP + daily bucket)
-- ---------------------------------------------------------------------------
create table if not exists public.feedback_rate_limits (
  bucket_key text primary key check (char_length(bucket_key) <= 128),
  window_start timestamptz not null default now(),
  request_count integer not null default 1 check (request_count >= 1),
  updated_at timestamptz not null default now()
);

alter table public.feedback_rate_limits enable row level security;

drop trigger if exists feedback_rate_limits_set_updated_at on public.feedback_rate_limits;
create trigger feedback_rate_limits_set_updated_at
  before update on public.feedback_rate_limits
  for each row execute function public.set_updated_at();

revoke all on public.feedback_rate_limits from anon, authenticated;

-- Atomically checks and increments a sliding-window rate limit counter.
-- Returns true if the request is allowed, false if the limit is exceeded.
create or replace function public.check_feedback_rate_limit(
  p_bucket_key text,
  p_max_requests integer default 10,
  p_window_seconds integer default 3600
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_now timestamptz := now();
  v_row public.feedback_rate_limits;
begin
  if p_bucket_key is null or char_length(trim(p_bucket_key)) = 0 then
    return false;
  end if;

  insert into public.feedback_rate_limits as rl (
    bucket_key,
    window_start,
    request_count
  )
  values (
    p_bucket_key,
    v_now,
    1
  )
  on conflict (bucket_key) do update
    set window_start = case
          when rl.window_start + make_interval(secs => p_window_seconds) <= v_now
            then v_now
          else rl.window_start
        end,
        request_count = case
          when rl.window_start + make_interval(secs => p_window_seconds) <= v_now
            then 1
          else rl.request_count + 1
        end
  returning * into v_row;

  return v_row.request_count <= p_max_requests;
end;
$$;

revoke all on function public.check_feedback_rate_limit(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.check_feedback_rate_limit(text, integer, integer)
  to service_role;

-- ---------------------------------------------------------------------------
-- 3. Private Storage bucket for optional issue screenshots
-- ---------------------------------------------------------------------------
insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'feedback-attachments',
  'feedback-attachments',
  false,
  2097152,
  array['image/png', 'image/jpeg', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = 2097152,
      allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp'];

-- Intentionally NO storage.objects policies for anon or authenticated on
-- 'feedback-attachments'. Only service_role can upload or read attachments.
