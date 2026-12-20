# Billing Architecture

Niyata separates identity, billing, entitlement verification, and feature access:

- `AuthService`: user identity and session state only.
- `BillingService`: provider-neutral purchase initiation boundary. Currently implemented by `UnconfiguredBillingService`.
- `PlusEntitlementService`: reads authoritative entitlement rows from `public.entitlements` and manages the bounded offline cache.
- `FeatureAccessService`: central access gate consumed by UI screens and direct operation handlers.

## Expected Purchase and Verification Flow

1. The user initiates a purchase through an approved checkout provider.
2. The backend creates the order or checkout session bound to the authenticated `auth.uid()`.
3. The payment provider processes the payment.
4. The backend verifies payment through a trusted server-side webhook or API verification using server-only secrets.
5. The backend writes the verified state to `public.entitlements` using `service_role`.
6. The Flutter app refreshes `PlusEntitlementService`.
7. `FeatureAccessService` reflects the verified backend entitlement.

## Security Rules

- A website success redirect or client callback must never grant Plus by itself.
- Client code never writes to `public.entitlements` and never contains payment secrets or the Supabase `service_role` key.
- Local preferences (`SharedPreferences`) are never treated as purchase proof.
- No payment provider SDK, pricing, or checkout endpoint is configured in this repository yet.
