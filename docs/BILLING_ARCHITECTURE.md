# Billing Architecture

Niyata separates identity, billing, entitlement verification, and feature access:

- `AuthService`: user identity and session state only.
- `BillingService`: provider-neutral purchase initiation boundary.
- `RazorpayBillingService`: Razorpay Standard Checkout adapter using Supabase Edge Functions.
- `PlusEntitlementService`: reads authoritative entitlement rows from `public.entitlements` and manages the bounded 72-hour offline cache.
- `FeatureAccessService`: central access gate consumed by UI screens and direct operation handlers (always enforced in release builds; unlocked by default in debug builds unless `NIYATA_ENFORCE_PLUS_GATING=true`).

## Plans (One-Time Payments Only)

| Plan Code | Display Name | Price | Entitlement | Renewal |
|---|---|---:|---|---|
| `plus_yearly` | NIYATA Plus Yearly | ₹19 (1900 paise INR) | 12 calendar months | Manual one-time renewal (extends from active expiry if still active) |
| `plus_lifetime` | NIYATA Plus Lifetime | ₹49 (4900 paise INR) | Permanent (`expires_at = null`) | One-time purchase (upgrades existing yearly access) |

Recurring subscriptions, AutoPay, UPI mandates, and automatic debits are intentionally not used.

## Implemented Purchase and Verification Flow

1. User opens **NIYATA Plus** (`PlusOverviewScreen`) and selects Yearly or Lifetime.
2. If signed out, the app explains that an account is required to link and restore Plus, and opens `AccountScreen` (Google Sign-In or Email OTP).
3. `RazorpayBillingService` calls the `razorpay-create-order` Supabase Edge Function with only `plan_code`.
4. `razorpay-create-order` verifies the Supabase JWT (`auth.uid()`), rejects active Lifetime users (`409`), resolves authoritative INR price on the server, creates a Razorpay Order, stores a pending row in `public.payment_orders`, and returns `{ order_id, amount_paise, currency, plan_code, key_id }`.
5. The Flutter app opens Razorpay Standard Checkout (`razorpay_flutter`) using the server-created `order_id` and public `key_id`.
6. On checkout success, `RazorpayBillingService` calls `razorpay-verify-payment` with `razorpay_order_id`, `razorpay_payment_id`, and `razorpay_signature`.
7. `razorpay-verify-payment` verifies order ownership (`user_id == auth.uid()`), validates the HMAC-SHA256 checkout signature using `RAZORPAY_KEY_SECRET`, fetches the payment from Razorpay's server API to confirm `order_id`, `amount`, `currency`, and `status == 'captured'`, and runs `activate_razorpay_payment`.
8. `razorpay-webhook` independently verifies `x-razorpay-signature` over the exact raw request body using `RAZORPAY_WEBHOOK_SECRET`, requires `x-razorpay-event-id`, and resolves missing `order.paid` payment details from Razorpay's Orders Payments API before activating.
9. Atomic PostgreSQL webhook RPCs (`process_razorpay_payment_webhook`, `process_razorpay_refund_webhook`) commit business state changes and `public.payment_webhook_events` deduplication in a single transaction with `pg_advisory_xact_lock`, so failed transactions roll back cleanly and remain retryable.
10. Refund lifecycle events (`refund.created` -> `pending`, `refund.processed` -> `processed`, `refund.failed` -> `failed`) are recorded in `public.payment_refunds` by unique `provider_refund_id`. Only cumulative `processed` refunds reaching the order's full `amount_paise` revoke that order's `entitlement_grants` row and recalculate the user's remaining entitlement.
11. Deleting an `auth.users` account cascades to `public.entitlements` (stopping active access on the deleted identity) while setting `user_id = NULL` on `public.payment_orders`, `public.entitlement_grants`, and `public.payment_refunds` so financial audit history is preserved without exposing detached rows through RLS.
12. The Flutter app refreshes `PlusEntitlementService`, and `FeatureAccessService` reflects the authoritative row in `public.entitlements`.

## Security Rules

- Client callbacks, redirects, and local `SharedPreferences` never grant Plus.
- `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, and `SUPABASE_SERVICE_ROLE_KEY` exist only in Supabase Edge Function secrets and are never bundled into Flutter.
- Clients have read-only RLS access to their own `public.entitlements`, `public.payment_orders`, and `public.entitlement_grants`, and zero access to `public.payment_webhook_events`.

## Local Test-Mode Configuration & Sandbox Testing

1. **Database migration**: Apply `supabase/migrations/20261220000000_razorpay_payments.sql` to your local/dev Supabase instance.
2. **Edge Function secrets** (Test Mode only):
   Copy `supabase/.env.example` to `supabase/.env` (git-ignored) and set:
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `RAZORPAY_KEY_ID` (`rzp_test_...`)
   - `RAZORPAY_KEY_SECRET` (Razorpay Test Mode secret)
   - `RAZORPAY_WEBHOOK_SECRET` (Razorpay Test Mode webhook secret)
3. **Run Edge Function tests**:
   `deno test supabase/functions/razorpay_handlers_test.ts`
4. **Serve locally & run Flutter**:
   Serve functions with `supabase functions serve --env-file supabase/.env` and launch Flutter with `--dart-define-from-file=.env` pointing at your dev Supabase URL and anon key.

## Gating Policy (Debug vs Release)

- **Release builds (`kReleaseMode == true`)**: `FeatureAccessService` always enforces Plus gating across all eight Plus features and cannot be disabled by compile-time flags or constructor overrides.
- **Debug builds (`kReleaseMode == false`)**: Plus gating is disabled by default for development, and can be enabled for QA using `--dart-define=NIYATA_ENFORCE_PLUS_GATING=true`.
- **Authority**: Production activation always depends on a backend-verified entitlement in `public.entitlements`; client state, local preferences, and sign-in alone never grant Plus.

## Live Activation & Production Release Prerequisites

Before publishing a gated production release:

- Production Supabase project is configured with all database migrations applied and entitlement read RLS policies verified.
- `razorpay-create-order`, `razorpay-verify-payment`, and `razorpay-webhook` Edge Functions are deployed with production secrets (`RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`).
- Razorpay live merchant onboarding and settlement bank verification are complete, and live webhook endpoints are active for `payment.captured`, `order.paid`, `payment.failed`, `refund.created`, `refund.processed`, and `refund.failed`.
- A controlled real purchase and entitlement restoration test has succeeded (Razorpay Test Mode does not prove live production readiness).
