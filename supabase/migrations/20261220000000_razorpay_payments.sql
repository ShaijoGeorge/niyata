-- Niyata M10.6 Razorpay payment ledger, webhook idempotency, and entitlement grants.
--
-- Security model:
--   * RLS is enabled on every table.
--   * Authenticated users can read only their own payment_orders and entitlement_grants.
--   * Clients NEVER insert, update, or delete payment_orders, entitlement_grants,
--     payment_webhook_events, or entitlements.
--   * All privileged writes execute via service_role in Edge Functions / RPCs.

-- ---------------------------------------------------------------------------
-- 1. Payment orders ledger
-- ---------------------------------------------------------------------------
create table if not exists public.payment_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  provider text not null default 'razorpay' check (provider = 'razorpay'),
  provider_order_id text not null unique,
  provider_payment_id text unique,
  plan_code text not null check (plan_code in ('plus_yearly', 'plus_lifetime')),
  amount_paise integer not null check (amount_paise > 0),
  currency text not null default 'INR' check (currency = 'INR'),
  status text not null default 'created'
    check (status in ('created', 'captured', 'failed', 'refunded')),
  refund_status text
    check (refund_status is null or refund_status in ('full', 'partial')),
  created_at timestamptz not null default now(),
  verified_at timestamptz,
  refunded_at timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists idx_payment_orders_user_id
  on public.payment_orders (user_id, created_at desc);

alter table public.payment_orders enable row level security;

create trigger payment_orders_set_updated_at
  before update on public.payment_orders
  for each row execute function public.set_updated_at();

create policy "Users can read own payment orders"
  on public.payment_orders
  for select
  to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 2. Entitlement grants (1-to-1 with verified payment orders)
-- ---------------------------------------------------------------------------
create table if not exists public.entitlement_grants (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  payment_order_id uuid not null unique
    references public.payment_orders (id) on delete cascade,
  plan_code text not null check (plan_code in ('plus_yearly', 'plus_lifetime')),
  granted_at timestamptz not null,
  expires_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_entitlement_grants_user_id
  on public.entitlement_grants (user_id, created_at desc);

alter table public.entitlement_grants enable row level security;

create policy "Users can read own entitlement grants"
  on public.entitlement_grants
  for select
  to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 3. Webhook event deduplication log (server-only access)
-- ---------------------------------------------------------------------------
create table if not exists public.payment_webhook_events (
  event_id text primary key,
  provider text not null default 'razorpay' check (provider = 'razorpay'),
  event_type text not null,
  provider_order_id text,
  provider_payment_id text,
  processed_at timestamptz not null default now()
);

alter table public.payment_webhook_events enable row level security;

-- Intentionally NO policies for anon or authenticated on payment_webhook_events.

-- ---------------------------------------------------------------------------
-- 4. Deterministic UTC calendar-month addition & entitlement recalculation
-- ---------------------------------------------------------------------------
create or replace function public.add_calendar_months_utc(
  p_base timestamptz,
  p_months integer
)
returns timestamptz
language sql
immutable
as $$
  select ((p_base at time zone 'UTC') + make_interval(months => p_months)) at time zone 'UTC';
$$;

create or replace function public.recalculate_user_entitlement(
  p_user_id uuid
)
returns public.entitlements
language plpgsql
security definer
set search_path = public
as $$
declare
  v_lifetime_granted_at timestamptz;
  v_yearly_granted_at timestamptz;
  v_yearly_expires_at timestamptz;
  v_has_revoked boolean := false;
  v_result public.entitlements;
begin
  perform pg_advisory_xact_lock(hashtext(p_user_id::text));

  select min(granted_at)
    into v_lifetime_granted_at
  from public.entitlement_grants
  where user_id = p_user_id
    and plan_code = 'plus_lifetime'
    and revoked_at is null;

  if v_lifetime_granted_at is not null then
    insert into public.entitlements (
      user_id, status, plan_code, source, granted_at, expires_at, revoked_at
    )
    values (
      p_user_id, 'active', 'plus_lifetime', 'razorpay', v_lifetime_granted_at, null, null
    )
    on conflict (user_id) do update set
      status = excluded.status,
      plan_code = excluded.plan_code,
      source = excluded.source,
      granted_at = excluded.granted_at,
      expires_at = null,
      revoked_at = null
    returning * into v_result;
    return v_result;
  end if;

  select min(granted_at), max(expires_at)
    into v_yearly_granted_at, v_yearly_expires_at
  from public.entitlement_grants
  where user_id = p_user_id
    and plan_code = 'plus_yearly'
    and revoked_at is null;

  if v_yearly_expires_at is not null then
    insert into public.entitlements (
      user_id, status, plan_code, source, granted_at, expires_at, revoked_at
    )
    values (
      p_user_id,
      case when v_yearly_expires_at > now() then 'active'::public.entitlement_status
           else 'expired'::public.entitlement_status end,
      'plus_yearly',
      'razorpay',
      v_yearly_granted_at,
      v_yearly_expires_at,
      null
    )
    on conflict (user_id) do update set
      status = excluded.status,
      plan_code = excluded.plan_code,
      source = excluded.source,
      granted_at = excluded.granted_at,
      expires_at = excluded.expires_at,
      revoked_at = null
    returning * into v_result;
    return v_result;
  end if;

  select exists(
    select 1 from public.entitlement_grants
    where user_id = p_user_id and revoked_at is not null
  ) into v_has_revoked;

  insert into public.entitlements (
    user_id, status, plan_code, source, granted_at, expires_at, revoked_at
  )
  values (
    p_user_id,
    case when v_has_revoked then 'revoked'::public.entitlement_status
         else 'free'::public.entitlement_status end,
    null,
    case when v_has_revoked then 'razorpay' else 'none' end,
    null,
    null,
    case when v_has_revoked then now() else null end
  )
  on conflict (user_id) do update set
    status = excluded.status,
    plan_code = excluded.plan_code,
    source = excluded.source,
    granted_at = excluded.granted_at,
    expires_at = excluded.expires_at,
    revoked_at = excluded.revoked_at
  returning * into v_result;

  return v_result;
end;
$$;

create or replace function public.activate_razorpay_payment(
  p_provider_order_id text,
  p_provider_payment_id text,
  p_verified_at timestamptz default now()
)
returns public.entitlements
language plpgsql
security definer
set search_path = public
as $$
declare
  v_order public.payment_orders;
  v_existing_grant public.entitlement_grants;
  v_current_yearly_expiry timestamptz;
  v_base_time timestamptz;
  v_new_expiry timestamptz;
begin
  select *
    into v_order
  from public.payment_orders
  where provider_order_id = p_provider_order_id
  for update;

  if not found then
    raise exception 'Unknown payment order: %', p_provider_order_id;
  end if;

  perform pg_advisory_xact_lock(hashtext(v_order.user_id::text));

  update public.payment_orders
  set status = case when status = 'refunded' then status else 'captured' end,
      provider_payment_id = coalesce(provider_payment_id, p_provider_payment_id),
      verified_at = coalesce(verified_at, p_verified_at)
  where id = v_order.id;

  select *
    into v_existing_grant
  from public.entitlement_grants
  where payment_order_id = v_order.id;

  if found then
    return public.recalculate_user_entitlement(v_order.user_id);
  end if;

  if v_order.plan_code = 'plus_yearly' then
    select max(expires_at)
      into v_current_yearly_expiry
    from public.entitlement_grants
    where user_id = v_order.user_id
      and plan_code = 'plus_yearly'
      and revoked_at is null;

    v_base_time := greatest(
      p_verified_at,
      coalesce(v_current_yearly_expiry, p_verified_at)
    );
    v_new_expiry := public.add_calendar_months_utc(v_base_time, 12);
  else
    v_new_expiry := null;
  end if;

  insert into public.entitlement_grants (
    user_id, payment_order_id, plan_code, granted_at, expires_at
  )
  values (
    v_order.user_id, v_order.id, v_order.plan_code, p_verified_at, v_new_expiry
  )
  on conflict (payment_order_id) do nothing;

  return public.recalculate_user_entitlement(v_order.user_id);
end;
$$;

create or replace function public.record_razorpay_refund(
  p_provider_payment_id text,
  p_provider_order_id text,
  p_refund_status text,
  p_refunded_at timestamptz default now()
)
returns public.entitlements
language plpgsql
security definer
set search_path = public
as $$
declare
  v_order public.payment_orders;
begin
  select *
    into v_order
  from public.payment_orders
  where (p_provider_payment_id is not null and provider_payment_id = p_provider_payment_id)
     or (p_provider_order_id is not null and provider_order_id = p_provider_order_id)
  for update;

  if not found then
    raise exception 'Unknown payment order for refund';
  end if;

  perform pg_advisory_xact_lock(hashtext(v_order.user_id::text));

  if p_refund_status = 'full' then
    update public.payment_orders
    set status = 'refunded',
        refund_status = 'full',
        refunded_at = coalesce(refunded_at, p_refunded_at)
    where id = v_order.id;

    update public.entitlement_grants
    set revoked_at = coalesce(revoked_at, p_refunded_at)
    where payment_order_id = v_order.id;
  else
    update public.payment_orders
    set refund_status = coalesce(refund_status, 'partial')
    where id = v_order.id;
  end if;

  return public.recalculate_user_entitlement(v_order.user_id);
end;
$$;

revoke all on function public.recalculate_user_entitlement(uuid) from public, anon, authenticated;
revoke all on function public.activate_razorpay_payment(text, text, timestamptz) from public, anon, authenticated;
revoke all on function public.record_razorpay_refund(text, text, text, timestamptz) from public, anon, authenticated;

grant execute on function public.recalculate_user_entitlement(uuid) to service_role;
grant execute on function public.activate_razorpay_payment(text, text, timestamptz) to service_role;
grant execute on function public.record_razorpay_refund(text, text, text, timestamptz) to service_role;
