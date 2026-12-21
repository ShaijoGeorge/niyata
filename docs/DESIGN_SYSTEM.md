# NIYATA Design System

## 1. Visual Identity

**NIYATA: Quiet Luxury, Digital Precision.**

The NIYATA design system establishes a restrained monochrome visual language built around deep obsidian and graphite surfaces, crisp silver-white hairline borders, selective frosted glassmorphism, and floating pill-shaped navigation. It avoids bright accent colors, gold treatments, neon glows, and decorative gradients. NIYATA Plus remains strictly within the same monochrome system.

## 2. Design Principles

1. **Deep Monochrome Contrast:** Primary surfaces sit on `#08090B` and `#0E1013` with subtle ambient tonal separation so translucent layers remain legible.
2. **Selective Backdrop Blur:** Real `BackdropFilter` blur is reserved for floating navigation, dialogs, bottom sheets, and explicitly elevated glass panels. Standard list rows and cards use lightweight translucent surfaces without GPU blur.
3. **Typography-First Hierarchy:** Uses the existing `AppFont` selection (`Inter`, `RobotoMono`, `IBMPlexMono`, `SpaceGrotesk`, `JetBrainsMono`) including variable font `wght` variations.
4. **Restrained Motion:** Transitions use `NiyataMotion` durations (`100ms–320ms`) and `easeOutCubic` curves, and honor `MediaQuery.maybeDisableAnimationsOf(context)` for reduced motion.
5. **Accessible by Default:** Minimum `48dp` touch targets, readable text contrast, semantic labels, and safe-area awareness for Android gesture navigation.

## 3. Token Architecture (`lib/design_system/tokens/`)

| File | Class | Purpose |
|---|---|---|
| `colors.dart` | `NiyataColors` | Background, surface, glass fill/highlight, text hierarchy, borders, and restrained semantic feedback colors |
| `typography.dart` | `NiyataTypography` | Named type scale (`displayLarge`, `screenTitle`, `sectionHeading`, `cardTitle`, `body`, `bodySecondary`, `label`, `caption`, `status`) driven by `AppFont` |
| `spacing.dart` | `NiyataSpacing` | 4-point scale (`4, 8, 12, 16, 20, 24, 32, 40, 48`) and `minTouchTarget = 48.0` |
| `radii.dart` | `NiyataRadii` | Corner radii (`xs: 8`, `sm: 12`, `md: 16`, `lg: 20`, `xl: 24`, `xxl: 28`, `pill: 999`) |
| `borders.dart` | `NiyataBorders` | `1.0dp` hairline and `1.5dp` focus borders |
| `elevations.dart` | `NiyataElevations` | Restrained monochrome drop shadows (`none`, `card`, `floating`, `modal`) |
| `glass_effects.dart` | `NiyataGlassSpecs` | Centralized `NiyataGlassSpec` presets (`solidSurface`, `subtle`, `elevated`, `floatingNav`, `modal`) |
| `motion.dart` | `NiyataMotion` | Animation durations, curves, and `durationFor(context, ...)` reduced-motion helper |

### Color Palette

| Token | Value | Usage |
|---|---|---|
| `background` | `#08090B` | Primary screen canvas |
| `elevatedBackground` | `#0E1013` | Ambient radial/elevated canvas & solid cards |
| `surface` | `#121418` | Base elevated surface |
| `elevatedSurface` | `#181B20` | Dialogs & sheets fallback surface |
| `textPrimary` | `#F4F4F5` | Headings, primary labels |
| `textSecondary` | `#A1A1AA` | Descriptions, secondary labels |
| `textMuted` | `#71717A` | Section headings, captions |
| `glassFillSubtle` | `6% white` | Standard translucent cards |
| `glassFillElevated` | `10% white` | Elevated glass panels & secondary buttons |
| `borderSubtle` | `10% white` | Hairline card borders |
| `borderElevated` | `16% white` | Elevated panels & modal borders |
| `borderHighlight` | `20% white` | Floating navigation & highlighted borders |

## 4. Theme Isolation (`lib/design_system/theme/niyata_design_theme.dart`)

`NiyataDesignTheme.buildThemeData({AppFont appFont = AppFont.inter})` is intentionally isolated from `lib/app/app_theme.dart` (`AppTheme`).

- **Protected Screens:** `ClockScreen`, `FocusScreen`, clock layouts, Pomodoro timer controls, `TutorialDialog`, and `OnboardingTour` continue to use `AppTheme` untouched.
- **Scoped Application:** Non-clock routes (Settings, Plus Overview, Account, etc.) apply `NiyataDesignTheme.buildThemeData(appFont: ...)` locally or via a scoped `Theme` wrapper without altering global clock display styles.

## 5. Component Inventory (`lib/design_system/components/`)

- `GlassSurface`: Foundational translucent/frosted container accepting `NiyataGlassSpec` and optional `enableBlur`, `tint`, `opacity`, `borderRadius`, and `padding`.
- `GlassCard`: Standard (`subtle`, no blur) and `elevated` card built on `GlassSurface` with ripple support when `onTap` is provided.
- `GlassButton`: Pill button with `primary`, `secondary`, and `minimal` variants, `48dp` minimum height, pressed scale feedback, disabled state, and `isLoading` spinner.
- `GlassIconButton`: Circular `48x48` icon button with `elevated`, pressed, disabled, and tooltip/semantic support.
- `GlassNavigationBar`: Floating pill frosted-glass navigation bar (`GlassNavItem`) with `SafeArea`, responsive width clamping (`420dp`), and full selection semantics.
- `GlassDialog` & `showGlassDialog`: Centered frosted modal dialog with title, description, optional close button, scrollable body, and actions.
- `GlassBottomSheet` & `showGlassBottomSheet`: Frosted bottom sheet with drag handle, rounded top corners, and `SafeArea`.
- `GlassSwitch`, `GlassSlider`, `GlassTextField`: Accessible monochrome input controls preserving standard Flutter interaction contracts.
- `NiyataSettingsTile`: Shared `Settings` row with `36x36` icon badge, title, optional subtitle, trailing widget, `grouped` mode, and disabled state.
- `NiyataSectionHeader`: Uppercase tracked section title with `header: true` semantics.
- `NiyataStatusIndicator`: Compact monochrome/semantic status pill (`neutral`, `active`, `success`, `warning`, `error`, `locked`).
- `NiyataLoadingState` & `NiyataEmptyState`: Standardized loading, empty, error, disabled, and locked feedback presentations.

## 6. Usage Example

```dart
import 'package:niyata/design_system/design_system.dart';

GlassCard(
  variant: GlassCardVariant.elevated,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const NiyataSectionHeader(title: 'FOCUS'),
      NiyataSettingsTile(
        grouped: true,
        icon: Icons.timer_outlined,
        title: 'Deep Work',
        subtitle: '50 min focus · 10 min break',
        trailing: const NiyataStatusIndicator(
          label: 'ACTIVE',
          tone: NiyataStatusTone.active,
        ),
        onTap: () {},
      ),
      const SizedBox(height: NiyataSpacing.md),
      GlassButton(
        label: 'Start Session',
        variant: GlassButtonVariant.primary,
        onPressed: () {},
      ),
    ],
  ),
);
```

## 7. Performance & Accessibility Rules

1. Never nest `BackdropFilter` widgets.
2. Keep `enableBlur: false` (default on `GlassCardVariant.standard`) for scrolling list cards and settings rows.
3. Design-system screens import tokens and components from `package:niyata/design_system/design_system.dart` rather than hardcoding colors, spacing, radii, or glass opacity values.
4. Keep interactive targets at least `48x48` logical pixels and provide `semanticLabel` or `tooltip` on icon-only controls.
