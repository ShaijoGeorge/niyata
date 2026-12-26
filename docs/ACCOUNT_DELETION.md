# Account Deletion & Purchase Recovery Policy

This document describes how account deletion, active entitlements, and financial/purchase record retention work for Niyata.

## What Is Deleted or Revoked on Account Deletion

When a user's `auth.users` record is deleted:

1. Their `auth.users` authentication record is removed.
2. Their `public.profiles` row is removed via `ON DELETE CASCADE`.
3. Their `public.entitlements` row is removed via `ON DELETE CASCADE`, so active Plus access attached to that deleted account stops immediately.
4. Any `public.installations` rows linked to that user have `user_id` set to `NULL` (`ON DELETE SET NULL`).

## What Is Preserved for Ownership & Audit

Deleting an account never cascade-deletes legitimate financial or purchase records:

- `public.payment_orders.user_id` uses `ON DELETE SET NULL`.
- `public.entitlement_grants.user_id` uses `ON DELETE SET NULL`.
- `public.payment_refunds.user_id` uses `ON DELETE SET NULL`.
- The 1-to-1 relationship between `public.payment_orders` and `public.entitlement_grants` (`payment_order_id`) and `public.payment_refunds` (`payment_order_id`) remains intact.
- No OAuth tokens, OTP values, passwords, or personal banking credentials are stored in the payment ledger.
- Because client RLS policies require `user_id = auth.uid()`, detached records (`user_id IS NULL`) cannot be read by any client or transferred automatically to another account.

## Payments Completed After Account Deletion

If a user creates a Razorpay order, deletes their account before checkout completes, and Razorpay subsequently delivers a valid `payment.captured` or `order.paid` webhook:

- The payment is recorded as `captured` in `public.payment_orders` with its `provider_order_id`, `provider_payment_id`, `amount_paise`, `currency`, and `verified_at` intact and `user_id = NULL`.
- A corresponding detached audit row (`user_id = NULL`) is recorded in `public.entitlement_grants`, and the webhook event ID is deduplicated normally.
- No `auth.users` account or `public.entitlements` row is recreated, and no entitlement is activated for the deleted identity or automatically assigned to a newly created account (even with the same email address).
- No automatic refund is triggered; refund policy and manual ownership verification remain separate processes.

## Purchase Recovery Limitations

- Historical purchases **do not** automatically transfer to a new or different account after deletion.
- Future ownership recovery (not yet implemented) will require verifying legitimate payment proof (such as Razorpay `provider_order_id` and `provider_payment_id` against the retained ledger) via a dedicated server-side support/recovery workflow.
- Self-service account deletion is implemented in `supabase/functions/account-delete/index.ts` (`verify_jwt = true`, explicit `{ "confirm": "DELETE" }` body, and verified `amr` 15-minute recent-authentication check, executing with `service_role` privileges). Staging/production deployment is still pending.
