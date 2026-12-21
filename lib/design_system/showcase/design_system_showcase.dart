import 'package:material_ui/material_ui.dart';

import '../../models/app_preferences.dart';
import '../design_system.dart';

/// Independent interactive preview application for the NIYATA Design System.
class NiyataDesignSystemApp extends StatefulWidget {
  const NiyataDesignSystemApp({super.key});

  @override
  State<NiyataDesignSystemApp> createState() => _NiyataDesignSystemAppState();
}

class _NiyataDesignSystemAppState extends State<NiyataDesignSystemApp> {
  AppFont _selectedFont = AppFont.inter;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NIYATA Design System',
      debugShowCheckedModeBanner: false,
      theme: NiyataDesignTheme.buildThemeData(appFont: _selectedFont),
      home: DesignSystemShowcase(
        selectedFont: _selectedFont,
        onFontChanged: (font) => setState(() => _selectedFont = font),
      ),
    );
  }
}

/// Scrollable, interactive showcase covering tokens, glass surfaces, controls,
/// floating navigation, modals, settings rows, and feedback states.
class DesignSystemShowcase extends StatefulWidget {
  final AppFont selectedFont;
  final ValueChanged<AppFont>? onFontChanged;

  const DesignSystemShowcase({
    super.key,
    this.selectedFont = AppFont.inter,
    this.onFontChanged,
  });

  @override
  State<DesignSystemShowcase> createState() => _DesignSystemShowcaseState();
}

class _DesignSystemShowcaseState extends State<DesignSystemShowcase> {
  bool _switchValue = true;
  bool _ambientAwake = true;
  double _sliderValue = 0.65;
  int _navIndex = 0;
  bool _buttonLoading = false;
  late final TextEditingController _textController;
  String? _textError;

  static const List<GlassNavItem> _navItems = [
    GlassNavItem(
      icon: Icons.access_time_outlined,
      activeIcon: Icons.access_time_filled,
      label: 'Clock',
      semanticLabel: 'Clock destination',
    ),
    GlassNavItem(
      icon: Icons.timer_outlined,
      activeIcon: Icons.timer,
      label: 'Focus',
      semanticLabel: 'Focus destination',
    ),
    GlassNavItem(
      icon: Icons.tune_outlined,
      activeIcon: Icons.tune,
      label: 'Studio',
      semanticLabel: 'Studio destination',
    ),
    GlassNavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Account',
      semanticLabel: 'Account destination',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: 'Deep Work');
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _validateText(String value) {
    setState(() {
      _textError = value.trim().isEmpty ? 'Preset name cannot be empty.' : null;
    });
  }

  void _openShowcaseDialog() {
    showGlassDialog<void>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Reset Focus Session?',
        description:
            'Your current timer progress will return to the configured focus duration.',
        showCloseButton: true,
        actions: [
          GlassButton(
            label: 'Cancel',
            variant: GlassButtonVariant.minimal,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          GlassButton(
            label: 'Reset',
            variant: GlassButtonVariant.primary,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  void _openShowcaseSheet() {
    showGlassBottomSheet<void>(
      context: context,
      builder: (sheetContext) => GlassBottomSheet(
        title: 'Select Application Font',
        subtitle: 'Previewed live across the design system',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final font in AppFont.values)
              NiyataSettingsTile(
                icon: Icons.font_download_outlined,
                title: font.displayName,
                trailing: widget.selectedFont == font
                    ? const NiyataStatusIndicator(
                        label: 'ACTIVE',
                        tone: NiyataStatusTone.active,
                      )
                    : null,
                onTap: () {
                  widget.onFontChanged?.call(font);
                  Navigator.of(sheetContext).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: NiyataColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.7),
                  radius: 1.1,
                  colors: [
                    NiyataColors.elevatedBackground,
                    NiyataColors.background,
                  ],
                ),
              ),
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    backgroundColor: NiyataColors.background.withValues(
                      alpha: 0.92,
                    ),
                    title: const Text('NIYATA Design System'),
                    actions: const [
                      Padding(
                        padding: EdgeInsets.only(right: NiyataSpacing.md),
                        child: Center(
                          child: NiyataStatusIndicator(
                            label: 'D1 FOUNDATION',
                            tone: NiyataStatusTone.neutral,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      NiyataSpacing.pageHorizontal,
                      NiyataSpacing.sm,
                      NiyataSpacing.pageHorizontal,
                      120,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // A. Brand and Background
                        _buildBrandSection(textTheme),

                        // B. Design Tokens
                        const NiyataSectionHeader(title: 'COLOR TOKENS'),
                        _buildColorTokens(),
                        const NiyataSectionHeader(title: 'TYPOGRAPHY'),
                        _buildTypographySection(textTheme),
                        const NiyataSectionHeader(title: 'SPACING & RADII'),
                        _buildSpacingAndRadiiSection(textTheme),
                        const NiyataSectionHeader(title: 'MOTION'),
                        _buildMotionSection(textTheme),

                        // C. Glass Surfaces
                        const NiyataSectionHeader(title: 'GLASS SURFACES'),
                        _buildGlassSurfacesSection(textTheme),

                        // D. Buttons
                        const NiyataSectionHeader(title: 'BUTTONS'),
                        _buildButtonsSection(),

                        // E. Controls
                        const NiyataSectionHeader(
                          title: 'INTERACTIVE CONTROLS',
                        ),
                        _buildControlsSection(textTheme),

                        // F. Navigation
                        const NiyataSectionHeader(title: 'FLOATING NAVIGATION'),
                        _buildNavigationSection(textTheme),

                        // G. Dialogs & Bottom Sheets
                        const NiyataSectionHeader(
                          title: 'DIALOGS & BOTTOM SHEETS',
                        ),
                        _buildModalsSection(),

                        // H. Settings Components
                        const NiyataSectionHeader(title: 'SETTINGS COMPONENTS'),
                        _buildSettingsSection(),

                        // I. Feedback States
                        const NiyataSectionHeader(title: 'FEEDBACK STATES'),
                        _buildFeedbackSection(),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating Navigation Preview pinned at bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlassNavigationBar(
              items: _navItems,
              selectedIndex: _navIndex,
              onSelected: (index) => setState(() => _navIndex = index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandSection(TextTheme textTheme) {
    return GlassCard(
      variant: GlassCardVariant.elevated,
      padding: const EdgeInsets.all(NiyataSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'NIYATA',
                style: textTheme.labelSmall?.copyWith(
                  letterSpacing: 3.2,
                  color: NiyataColors.textSecondary,
                ),
              ),
              const Spacer(),
              const NiyataStatusIndicator(
                label: 'MONOCHROME',
                tone: NiyataStatusTone.active,
              ),
            ],
          ),
          const SizedBox(height: NiyataSpacing.sm),
          Text(
            'Quiet Luxury, Digital Precision',
            style: textTheme.displayLarge,
          ),
          const SizedBox(height: NiyataSpacing.xs),
          Text(
            'Obsidian backgrounds, restrained frosted glass, fine silver-white borders, and pill-shaped floating navigation.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: NiyataSpacing.md),
          Wrap(
            spacing: NiyataSpacing.xs,
            runSpacing: NiyataSpacing.xs,
            children: AppFont.values.map((font) {
              final selected = font == widget.selectedFont;
              return GlassButton(
                label: font.displayName,
                variant: selected
                    ? GlassButtonVariant.primary
                    : GlassButtonVariant.secondary,
                onPressed: widget.onFontChanged == null
                    ? null
                    : () => widget.onFontChanged!(font),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildColorTokens() {
    const swatches = [
      ('Background', '#08090B', NiyataColors.background),
      ('Elevated Bg', '#0E1013', NiyataColors.elevatedBackground),
      ('Surface', '#121418', NiyataColors.surface),
      ('Primary Text', '#F4F4F5', NiyataColors.textPrimary),
      ('Secondary', '#A1A1AA', NiyataColors.textSecondary),
      ('Muted', '#71717A', NiyataColors.textMuted),
      ('Success', '#4ADE80', NiyataColors.success),
      ('Warning', '#FBBF24', NiyataColors.warning),
      ('Error', '#F87171', NiyataColors.error),
    ];

    return GlassCard(
      child: Wrap(
        spacing: NiyataSpacing.sm,
        runSpacing: NiyataSpacing.sm,
        children: swatches.map((item) {
          final (name, hex, color) = item;
          return SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: NiyataRadii.small,
                    border: Border.all(color: NiyataColors.borderElevated),
                  ),
                ),
                const SizedBox(height: NiyataSpacing.xxs),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: NiyataColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  hex,
                  style: const TextStyle(
                    color: NiyataColors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTypographySection(TextTheme textTheme) {
    final samples = [
      ('Display Large · 32', textTheme.displayLarge),
      ('Screen Title · 22', textTheme.headlineMedium),
      ('Card Title · 15', textTheme.titleMedium),
      ('Body · 14', textTheme.bodyLarge),
      ('Body Secondary · 13', textTheme.bodyMedium),
      ('Caption · 12', textTheme.bodySmall),
      ('STATUS · 10.5', textTheme.labelSmall),
    ];

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < samples.length; i++) ...[
            Text(samples[i].$1, style: samples[i].$2),
            if (i < samples.length - 1) ...[
              const SizedBox(height: NiyataSpacing.xs),
              const Divider(),
              const SizedBox(height: NiyataSpacing.xs),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSpacingAndRadiiSection(TextTheme textTheme) {
    const spaces = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 32.0, 40.0, 48.0];
    const radii = [
      ('xs 8', NiyataRadii.xs),
      ('sm 12', NiyataRadii.sm),
      ('md 16', NiyataRadii.md),
      ('lg 20', NiyataRadii.lg),
      ('xl 24', NiyataRadii.xl),
      ('pill', NiyataRadii.pill),
    ];

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('4-Point Spacing Scale', style: textTheme.titleMedium),
          const SizedBox(height: NiyataSpacing.sm),
          for (final s in spaces)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text('${s.toInt()}dp', style: textTheme.bodySmall),
                  ),
                  Container(
                    width: s * 3,
                    height: 8,
                    decoration: BoxDecoration(
                      color: NiyataColors.textPrimary.withValues(alpha: 0.72),
                      borderRadius: NiyataRadii.pillRadius,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: NiyataSpacing.sm),
          const Divider(),
          const SizedBox(height: NiyataSpacing.sm),
          Text('Corner Radii', style: textTheme.titleMedium),
          const SizedBox(height: NiyataSpacing.sm),
          Wrap(
            spacing: NiyataSpacing.xs,
            runSpacing: NiyataSpacing.xs,
            children: radii.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: NiyataSpacing.sm,
                  vertical: NiyataSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: NiyataColors.glassFillSubtle,
                  borderRadius: BorderRadius.circular(item.$2),
                  border: Border.all(color: NiyataColors.borderElevated),
                ),
                child: Text(item.$1, style: textTheme.bodySmall),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMotionSection(TextTheme textTheme) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Motion Tokens', style: textTheme.titleMedium),
          const SizedBox(height: NiyataSpacing.xs),
          Text(
            'Fast: ${NiyataMotion.fast.inMilliseconds}ms · Standard: ${NiyataMotion.standard.inMilliseconds}ms · Modal: ${NiyataMotion.modal.inMilliseconds}ms · Curve: easeOutCubic (reduced-motion aware)',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildGlassSurfacesSection(TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          variant: GlassCardVariant.standard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Standard Translucent Surface (No Blur)',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Default for list rows and scrolling cards to keep frame times fast.',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: NiyataSpacing.sm),
        GlassCard(
          variant: GlassCardVariant.elevated,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Elevated Frosted Surface (Blur 18)',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Used selectively for featured hero panels and elevated cards.',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: NiyataSpacing.sm),
        GlassSurface(
          spec: NiyataGlassSpecs.solidSurface,
          padding: const EdgeInsets.all(NiyataSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Solid Graphite Surface', style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'High-contrast opaque #0E1013 surface with hairline border.',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildButtonsSection() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: NiyataSpacing.xs,
            runSpacing: NiyataSpacing.xs,
            children: [
              GlassButton(
                label: 'Primary',
                icon: Icons.check_rounded,
                variant: GlassButtonVariant.primary,
                onPressed: () {},
              ),
              GlassButton(
                label: 'Secondary',
                icon: Icons.tune_rounded,
                variant: GlassButtonVariant.secondary,
                onPressed: () {},
              ),
              GlassButton(
                label: 'Minimal',
                variant: GlassButtonVariant.minimal,
                onPressed: () {},
              ),
              const GlassButton(
                label: 'Disabled',
                variant: GlassButtonVariant.primary,
                onPressed: null,
              ),
              GlassButton(
                label: _buttonLoading ? 'Saving...' : 'Toggle Loading',
                variant: GlassButtonVariant.secondary,
                isLoading: _buttonLoading,
                onPressed: () =>
                    setState(() => _buttonLoading = !_buttonLoading),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildControlsSection(TextTheme textTheme) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Glass Switch', style: textTheme.titleMedium),
              ),
              GlassSwitch(
                value: _switchValue,
                semanticLabel: 'Showcase switch',
                onChanged: (value) => setState(() => _switchValue = value),
              ),
            ],
          ),
          const SizedBox(height: NiyataSpacing.sm),
          Row(
            children: [
              Text('Glass Slider', style: textTheme.titleMedium),
              const Spacer(),
              Text(
                '${(_sliderValue * 100).round()}%',
                style: textTheme.bodySmall,
              ),
            ],
          ),
          GlassSlider(
            value: _sliderValue,
            divisions: 10,
            label: '${(_sliderValue * 100).round()}%',
            onChanged: (value) => setState(() => _sliderValue = value),
          ),
          const SizedBox(height: NiyataSpacing.sm),
          GlassTextField(
            controller: _textController,
            labelText: 'Preset Name',
            hintText: 'e.g. Deep Work',
            errorText: _textError,
            onChanged: _validateText,
            prefixIcon: const Icon(
              Icons.bookmark_outline,
              color: NiyataColors.textSecondary,
              size: 18,
            ),
          ),
          const SizedBox(height: NiyataSpacing.md),
          Row(
            children: [
              GlassIconButton(
                icon: Icons.info_outline,
                tooltip: 'Subtle icon button',
                onPressed: () {},
              ),
              const SizedBox(width: NiyataSpacing.sm),
              GlassIconButton(
                icon: Icons.workspace_premium_outlined,
                tooltip: 'Elevated icon button',
                elevated: true,
                onPressed: () {},
              ),
              const SizedBox(width: NiyataSpacing.sm),
              const GlassIconButton(
                icon: Icons.lock_outline,
                tooltip: 'Disabled icon button',
                onPressed: null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationSection(TextTheme textTheme) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Active Destination: ${_navItems[_navIndex].label}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any item in the floating pill bar at the bottom of the screen to update selection.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildModalsSection() {
    return GlassCard(
      child: Wrap(
        spacing: NiyataSpacing.sm,
        runSpacing: NiyataSpacing.xs,
        children: [
          GlassButton(
            label: 'Open Glass Dialog',
            variant: GlassButtonVariant.secondary,
            onPressed: _openShowcaseDialog,
          ),
          GlassButton(
            label: 'Open Bottom Sheet',
            variant: GlassButtonVariant.secondary,
            onPressed: _openShowcaseSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection() {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          NiyataSettingsTile(
            grouped: true,
            icon: Icons.workspace_premium_outlined,
            title: 'NIYATA Plus',
            subtitle: 'Explore optional monochrome customization',
            trailing: const NiyataStatusIndicator(
              label: 'PLUS',
              tone: NiyataStatusTone.active,
            ),
            onTap: _openShowcaseSheet,
          ),
          const Divider(indent: 64),
          NiyataSettingsTile(
            grouped: true,
            icon: Icons.brightness_high_outlined,
            title: 'Keep Screen Awake',
            subtitle: 'Prevent display sleep while active',
            trailing: GlassSwitch(
              value: _ambientAwake,
              onChanged: (value) => setState(() => _ambientAwake = value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GlassCard(
          child: Wrap(
            spacing: NiyataSpacing.xs,
            runSpacing: NiyataSpacing.xs,
            children: [
              NiyataStatusIndicator(
                label: 'NEUTRAL',
                tone: NiyataStatusTone.neutral,
              ),
              NiyataStatusIndicator(
                label: 'ACTIVE',
                tone: NiyataStatusTone.active,
              ),
              NiyataStatusIndicator(
                label: 'VERIFIED',
                tone: NiyataStatusTone.success,
                showDot: true,
              ),
              NiyataStatusIndicator(
                label: 'EXPIRING',
                tone: NiyataStatusTone.warning,
              ),
              NiyataStatusIndicator(
                label: 'ERROR',
                tone: NiyataStatusTone.error,
              ),
              NiyataStatusIndicator(
                label: 'LOCKED',
                tone: NiyataStatusTone.locked,
                icon: Icons.lock_outline,
              ),
            ],
          ),
        ),
        const SizedBox(height: NiyataSpacing.sm),
        const GlassCard(
          child: NiyataLoadingState(message: 'Syncing entitlement status...'),
        ),
        const SizedBox(height: NiyataSpacing.sm),
        NiyataEmptyState(
          icon: Icons.bookmarks_outlined,
          title: 'No Saved Presets',
          description:
              'Create your first focus preset to switch durations fast.',
          tone: NiyataFeedbackTone.empty,
          actionLabel: 'Create Preset',
          onAction: _openShowcaseDialog,
        ),
        const SizedBox(height: NiyataSpacing.sm),
        const NiyataEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Verification Unavailable',
          description:
              'Could not reach the backend. Cached access stays intact.',
          tone: NiyataFeedbackTone.error,
        ),
        const SizedBox(height: NiyataSpacing.sm),
        const NiyataEmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Plus Feature Locked',
          description: 'Optional upgrade required to unlock custom profiles.',
          tone: NiyataFeedbackTone.locked,
        ),
        const SizedBox(height: NiyataSpacing.sm),
        const NiyataEmptyState(
          icon: Icons.block_outlined,
          title: 'Control Disabled',
          description: 'Unavailable while offline verification is pending.',
          tone: NiyataFeedbackTone.disabled,
        ),
      ],
    );
  }
}
