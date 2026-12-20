-- Niyata M10.6.1 Payment Reliability & Security Hardening.
-- Forward-only migration on top of 20261220000000_razorpay_payments.sql.
--
-- Fixes:
--   1. Preserve payment_orders and entitlement_grants on auth.users deletion
--      (ON DELETE SET NULL) while keeping detached rows inaccessible via RLS.
--   2. Dedicated payment_refunds ledger supporting pending/processed/failed
--      refund states, unique provider_refund_id, and cumulative partial refunds.
--   3. Atomic PostgreSQL webhook RPCs that commit business state and
--      payment_webhook_events together so failed transactions remain retryable.

-- ---------------------------------------------------------------------------
-- 1. Preserve financial & grant audit history when auth.users is deleted
-- ---------------------------------------------------------------------------
alter table public.payment_orders
  alter column user_id drop not null;

alter table public.payment_orders
  drop constraint if exists payment_orders_user_id_fkey;

alter table public.payment_orders
  add constraint payment_orders_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;

alter table public.payment_orders
  add column if not exists refunded_amount_paise integer not null default 0
  check (refunded_amount_paise >= 0);

alter table public.entitlement_grants
  alter column user_id drop not null;

alter table public.entitlement_grants
  drop constraint if exists entitlement_grants_user_id_fkey;

alter table public.entitlement_grants
  add constraint entitlement_grants_user_id_fkey
  foreign key (user_id) references auth.users (id) on delete set null;

-- ---------------------------------------------------------------------------
-- 2. Dedicated payment_refunds table (supports multiple & partial refunds)
-- ---------------------------------------------------------------------------
create table if not exists public.payment_refunds (
  id uuid primary key default gen_random_uuid(),
  payment_order_id uuid not null
    references public.payment_orders (id) on delete cascade,
  user_id uuid references auth.users (id) on delete set null,
  provider text not null default 'razorpay' check (provider = 'razorpay'),
  provider_refund_id text not null unique,
  provider_payment_id text not null,
  amount_paise integer not null check (amount_paise > 0),
  currency text not null default 'INR' check (currency = 'INR'),
  status text not null check (status in ('pending', 'processed', 'failed')),
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists idx_payment_refunds_order_id
  on public.payment_refunds (payment_order_id, created_at desc);

create index if not exists idx_payment_refunds_user_id
  on public.payment_refunds (user_id)
  where user_id is not null;

alter table public.payment_refunds enable row level security;

create trigger payment_refunds_set_updated_at
  before update on public.payment_refunds
  for each row execute function public.set_updated_at();

create policy "Users can read own payment refunds"
  on public.payment_refunds
  for select
  to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 3. Update activate_razorpay_payment for detached users & failed->captured
-- ---------------------------------------------------------------------------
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

  if v_order.user_id is not null then
    perform pg_advisory_xact_lock(hashtext(v_order.user_id::text));
  end if;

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
    if v_order.user_id is not null then
      return public.recalculate_user_entitlement(v_order.user_id);
    end if;
    return null;
  end if;

  if v_order.plan_code = 'plus_yearly' then
    if v_order.user_id is not null then
      select max(expires_at)
        into v_current_yearly_expiry
      from public.entitlement_grants
      where user_id = v_order.user_id
        and plan_code = 'plus_yearly'
        and revoked_at is null;
    end if;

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

  if v_order.user_id is not null then
    return public.recalculate_user_entitlement(v_order.user_id);
  end if;
  return null;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Atomic webhook processing RPCs (dedup + business state in 1 tx)
-- ---------------------------------------------------------------------------
create or replace function public.process_razorpay_payment_webhook(
  p_event_id text,
  p_event_type text,
  p_provider_order_id text,
  p_provider_payment_id text,
  p_amount_paise integer,
  p_currency text,
  p_event_at timestamptz default now()
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_order public.payment_orders;
begin
  if exists (
    select 1 from public.payment_webhook_events where event_id = p_event_id
  ) then
    return jsonb_build_object('status', 'duplicate');
  end if;

  select *
    into v_order
  from public.payment_orders
  where provider_order_id = p_provider_order_id
  for update;

  if not found then
    raise exception 'Unknown payment order: %', p_provider_order_id;
  end if;

  if p_event_type in ('payment.captured', 'order.paid') then
    if p_amount_paise is distinct from v_order.amount_paise
       or p_currency is distinct from v_order.currency then
      raise exception 'Amount or currency mismatch for order %', p_provider_order_id;
    end if;

    perform public.activate_razorpay_payment(
      p_provider_order_id,
      p_provider_payment_id,
      p_event_at
    );
  elsif p_event_type = 'payment.failed' then
    -- Never downgrade an already captured or refunded order to failed.
    update public.payment_orders
    set status = case when status = 'created' then 'failed' else status end,
        provider_payment_id = coalesce(provider_payment_id, p_provider_payment_id)
    where id = v_order.id;
  end if;

  insert into public.payment_webhook_events (
    event_id, provider, event_type, provider_order_id, provider_payment_id
  )
  values (
    p_event_id, 'razorpay', p_event_type, p_provider_order_id, p_provider_payment_id
  )
  on conflict (event_id) do nothing;

  return jsonb_build_object('status', 'processed');
end;
$$;

create or replace function public.process_razorpay_refund_webhook(
  p_event_id text,
  p_event_type text,
  p_provider_refund_id text,
  p_provider_payment_id text,
  p_provider_order_id text,
  p_amount_paise integer,
  p_currency text,
  p_refund_status text,
  p_event_at timestamptz default now()
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_order public.payment_orders;
  v_total_refunded integer;
begin
  if exists (
    select 1 from public.payment_webhook_events where event_id = p_event_id
  ) then
    return jsonb_build_object('status', 'duplicate');
  end if;

  select *
    into v_order
  from public.payment_orders
  where (p_provider_payment_id is not null and provider_payment_id = p_provider_payment_id)
     or (p_provider_order_id is not null and provider_order_id = p_provider_order_id)
  for update;

  if not found then
    raise exception 'Unknown payment order for refund %', p_provider_refund_id;
  end if;

  if p_currency is distinct from v_order.currency then
    raise exception 'Refund currency mismatch for order %', v_order.provider_order_id;
  end if;

  if v_order.user_id is not null then
    perform pg_advisory_xact_lock(hashtext(v_order.user_id::text));
  end if;

  insert into public.payment_refunds (
    payment_order_id,
    user_id,
    provider,
    provider_refund_id,
    provider_payment_id,
    amount_paise,
    currency,
    status,
    processed_at
  )
  values (
    v_order.id,
    v_order.user_id,
    'razorpay',
    p_provider_refund_id,
    coalesce(p_provider_payment_id, v_order.provider_payment_id, ''),
    p_amount_paise,
    p_currency,
    p_refund_status,
    case when p_refund_status = 'processed' then p_event_at else null end
  )
  on conflict (provider_refund_id) do update set
    -- Never regress a processed refund back to pending or failed.
    status = case
      when public.payment_refunds.status = 'processed' then 'processed'
      else excluded.status
    end,
    processed_at = coalesce(public.payment_refunds.processed_at, excluded.processed_at);

  select coalesce(sum(amount_paise), 0)::integer
    into v_total_refunded
  from public.payment_refunds
  where payment_order_id = v_order.id
    and status = 'processed';

  if v_total_refunded >= v_order.amount_paise then
    update public.payment_orders
    set status = 'refunded',
        refund_status = 'full',
        refunded_amount_paise = v_total_refunded,
        refunded_at = coalesce(refunded_at, p_event_at)
    where id = v_order.id;

    update public.entitlement_grants
    set revoked_at = coalesce(revoked_at, p_event_at)
    where payment_order_id = v_order.id;
  elsif v_total_refunded > 0 then
    update public.payment_orders
    set refund_status = 'partial',
        refunded_amount_paise = v_total_refunded
    where id = v_order.id;
  else
    update public.payment_orders
    set refunded_amount_paise = 0
    where id = v_order.id;
  end if;

  if v_order.user_id is not null then
    perform public.recalculate_user_entitlement(v_order.user_id);
  end if;

  insert into public.payment_webhook_events (
    event_id, provider, event_type, provider_order_id, provider_payment_id
  )
  values (
    p_event_id, 'razorpay', p_event_type, v_order.provider_order_id, p_provider_payment_id
  )
  on conflict (event_id) do nothing;

  return jsonb_build_object(
    'status', 'processed',
    'refunded_amount_paise', v_total_refunded
  );
end;
$$;

revoke all on function public.process_razorpay_payment_webhook(text, text, text, text, integer, text, timestamptz) from public, anon, authenticated;
revoke all on function public.process_razorpay_refund_webhook(text, text, text, text, text, integer, text, text, timestamptz) from public, anon, authenticated;

grant execute on function public.process_razorpay_payment_webhook(text, text, text, text, integer, text, timestamptz) to service_role;
grant execute on function public.process_razorpay_refund_webhook(text, text, text, text, text, integer, text, text, timestamptz) to service_role;
