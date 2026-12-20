# NIYATA — Free & Plus Feature Catalogue

This document is the canonical product catalogue for NIYATA's Free tier, currently available NIYATA Plus features, planned Plus additions, and future candidates.

## 1. Free Features (Always Available Offline & Without Account)

### Timer and Focus
- Standard Pomodoro timer
- Manual focus duration configuration (`5–120` min)
- Manual break duration configuration (`1–30` min)
- Timer state persistence and session recovery

### Clock
- Default clock font (`Inter`)
- Default clock layout (`Classic`)
- Default responsive clock sizing (`100%` scale)
- Standard clock formats (`12-hour`, `24-hour`, `12-hour AM/PM`)
- Date visibility (`Show Date`)
- Seconds visibility (`Show Seconds`)
- Standard date presentation (`DateDisplayFormat.standard`)

### General
- App UI font selection (`AppFont`: Inter, Roboto Mono, IBM Plex Mono, Space Grotesk, JetBrains Mono)
- Visible NIYATA wordmark
- Full offline clock and timer operation
- Core settings, screen wake lock, completion sound/vibration, and onboarding tour

---

## 2. Included with NIYATA Plus (Implemented & Available)

All 8 implemented Plus features are governed centrally by `FeatureAccessService` (`PlusFeature` enum) and unlocked by a backend-verified Plus entitlement (`public.entitlements`).

| # | Feature | `PlusFeature` Identifier | Description |
|---:|---|---|---|
| 1 | Additional clock fonts | `customClockFont` | Roboto Mono, IBM Plex Mono, Space Grotesk, JetBrains Mono, and Digital-7 |
| 2 | Custom clock scale | `customClockScale` | User-controlled clock scale multiplier (`60%–150%`) |
| 3 | Additional clock layouts | `additionalClockLayouts` | Editorial, Compact, and Stacked layouts |
| 4 | Milliseconds display | `millisecondsDisplay` | Centisecond/millisecond readout alongside seconds |
| 5 | Additional date formats | `additionalDateFormats` | Short, Numeric, ISO, Full, Month first, and Week number formats |
| 6 | Hide NIYATA wordmark | `hideWordmark` | Option to hide the subtle NIYATA wordmark on the clock screen |
| 7 | Saved clock appearance profiles | `savedClockProfiles` | Save, apply, rename, update, and delete named appearance configurations |
| 8 | Saved focus presets | `savedFocusPresets` | Save, select, edit, and delete named focus/break presets |

*Note: `FeatureAccessService.enforceGating` remains `false` by default in pre-payment development builds so features can be tested without altering their `FeatureTier.plus` policy.*

---

## 3. Planned for Plus (Not Yet Implemented)

These capabilities are planned for future Plus releases and are **not** included in the current implemented feature count:

### Focus Automation
- Automatic focus and break cycles
- Configurable long-break intervals and durations

### Focus History & Insights
- Focus session history
- Daily focus statistics
- Weekly focus statistics
- Total accumulated focus time

---

## 4. Future Candidate (Not Committed)

- **Ambient sounds** — internal candidate only; not committed for an upcoming release and not implemented.

---

## 5. Explicit Exclusions & Product Rules

- **No custom clock letter spacing** — explicitly excluded.
- **No account required for Free usage** — signing in is optional and only required when purchasing or restoring account-linked Plus.
- **Signing in never grants Plus** — entitlements are strictly backend-authoritative (`public.entitlements`).
- **One-time plans only** — Yearly (₹19 / 12 months, manual renewal) and Lifetime (₹49 one-time); no recurring subscriptions or auto-debit.
- **Non-destructive expiry** — losing Plus access preserves saved presets, saved appearance profiles, and user preferences, while falling back cleanly to Free defaults when gating is enforced.
