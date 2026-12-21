import 'package:material_ui/material_ui.dart';

import '../../models/app_preferences.dart';
import '../design_system.dart';

/// Monochrome horological instrument showcase for the NIYATA design system.
class DesignSystemShowcase extends StatefulWidget {
  const DesignSystemShowcase({super.key});

  @override
  State<DesignSystemShowcase> createState() => _DesignSystemShowcaseState();
}

class _DesignSystemShowcaseState extends State<DesignSystemShowcase> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController(
    text: '42',
  );
  Brightness _brightness = Brightness.dark;
  bool _switchValue = true;
  double _sliderValue = 25;
  int _segment = 0;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = NiyataDesignTheme.buildThemeData(
      appFont: AppFont.inter,
      brightness: _brightness,
    );

    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final colors = NiyataColors.of(context);
          final typography = NiyataTypography.of(context);
          final spacing = NiyataSpacing.of(context);

          return Scaffold(
            backgroundColor: colors.bgCanvas,
            appBar: AppBar(
              title: const Text('NIYATA INSTRUMENT'),
              actions: [
                NiyataIconButton(
                  icon: _brightness == Brightness.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  tooltip: 'Toggle E-Ink Light Parity',
                  onPressed: () {
                    setState(() {
                      _brightness = _brightness == Brightness.dark
                          ? Brightness.light
                          : Brightness.dark;
                    });
                  },
                ),
                SizedBox(width: spacing.xs),
              ],
            ),
            body: ListView(
              padding: EdgeInsets.all(spacing.lg),
              children: [
                const SectionHeader(
                  title: 'Calibrated Surfaces',
                  trailing: StatusIndicator(label: 'LIVE', live: true),
                ),
                Row(
                  children: [
                    _SurfaceSwatch(label: 'CANVAS', color: colors.bgCanvas),
                    SizedBox(width: spacing.xs),
                    _SurfaceSwatch(label: 'SURF 1', color: colors.bgSurface1),
                    SizedBox(width: spacing.xs),
                    _SurfaceSwatch(label: 'SURF 2', color: colors.bgSurface2),
                    SizedBox(width: spacing.xs),
                    _SurfaceSwatch(label: 'SURF 3', color: colors.bgSurface3),
                  ],
                ),
                SizedBox(height: spacing.xl),

                const SectionHeader(title: 'Polarity Inversion Card'),
                NiyataCard(
                  tone: NiyataCardTone.inverted,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'NIYATA PLUS',
                            style: typography.monoBadge.copyWith(
                              color: colors.accentOnSolid,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '01 / EDITION',
                            style: typography.monoSmall.copyWith(
                              color: colors.accentOnSolid.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: spacing.sm),
                      Text(
                        'Precision Typography & Profiles',
                        style: typography.screenTitle.copyWith(
                          color: colors.accentOnSolid,
                        ),
                      ),
                      SizedBox(height: spacing.xxs),
                      Text(
                        'High-contrast inverted hardware tier card.',
                        style: typography.bodySecondary.copyWith(
                          color: colors.accentOnSolid.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: spacing.xl),

                const SectionHeader(title: 'Buttons & Segmented Bar'),
                NiyataSegmentedBar<int>(
                  expand: true,
                  selectedValue: _segment,
                  segments: const [
                    NiyataSegment(value: 0, label: 'CLOCK'),
                    NiyataSegment(value: 1, label: 'FOCUS'),
                    NiyataSegment(value: 2, label: 'BREAK'),
                  ],
                  onChanged: (value) => setState(() => _segment = value),
                ),
                SizedBox(height: spacing.md),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  children: [
                    NiyataButton(label: 'Primary', onPressed: () {}),
                    NiyataButton(
                      label: 'Secondary',
                      variant: NiyataButtonVariant.secondary,
                      onPressed: () {},
                    ),
                    NiyataButton(
                      label: 'Ghost',
                      variant: NiyataButtonVariant.ghost,
                      onPressed: () {},
                    ),
                    NiyataButton(
                      label: 'Sign Out',
                      icon: Icons.logout,
                      variant: NiyataButtonVariant.destructive,
                      onPressed: () {},
                    ),
                  ],
                ),
                SizedBox(height: spacing.xl),

                const SectionHeader(title: 'Grouped Instrument Controls'),
                NiyataGroup(
                  children: [
                    NiyataListTile(
                      icon: Icons.schedule,
                      title: 'Keep Screen Awake',
                      subtitle: 'Prevent display sleep while active',
                      trailing: NiyataSwitch(
                        value: _switchValue,
                        onChanged: (v) => setState(() => _switchValue = v),
                      ),
                    ),
                    NiyataListTile(
                      icon: Icons.timer_outlined,
                      title: 'Focus Duration',
                      trailingValue: '${_sliderValue.round()} MIN',
                      showChevron: true,
                      onTap: () => _openPreviewSheet(context),
                    ),
                    NiyataListTile(
                      icon: Icons.text_fields,
                      title: 'Custom Clock Font',
                      isLocked: true,
                      showChevron: true,
                      onTap: () {},
                    ),
                  ],
                ),
                SizedBox(height: spacing.sm),
                NiyataCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'SCALE CALIBRATION',
                            style: typography.sectionLabel,
                          ),
                          Text(
                            '${_sliderValue.round()} MIN',
                            style: typography.monoSmall.copyWith(
                              color: colors.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                      NiyataSlider(
                        value: _sliderValue,
                        min: 5,
                        max: 60,
                        divisions: 11,
                        onChanged: (v) => setState(() => _sliderValue = v),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: spacing.xl),

                const SectionHeader(title: 'Inputs & OTP Cells'),
                NiyataTextField(
                  controller: _emailController,
                  label: 'Email Address',
                  hintText: 'operator@niyata.app',
                  keyboardType: TextInputType.emailAddress,
                ),
                SizedBox(height: spacing.md),
                NiyataOtpField(controller: _otpController),
                SizedBox(height: spacing.xl),

                NiyataButton(
                  label: 'Open Calibration Sheet',
                  variant: NiyataButtonVariant.secondary,
                  expand: true,
                  onPressed: () => _openPreviewSheet(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openPreviewSheet(BuildContext context) {
    NiyataSheet.show<void>(
      context: context,
      builder: (sheetContext) => NiyataSheet(
        title: 'Focus Calibration',
        subtitle: 'Precision interval adjustment.',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const NiyataGroup(
              children: [
                NiyataListTile(
                  title: 'Focus Interval',
                  trailingValue: '25 MIN',
                ),
                NiyataListTile(
                  title: 'Break Interval',
                  trailingValue: '05 MIN',
                ),
              ],
            ),
            const SizedBox(height: 16),
            NiyataButton(
              label: 'Done',
              expand: true,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurfaceSwatch extends StatelessWidget {
  final String label;
  final Color color;

  const _SurfaceSwatch({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final radii = NiyataRadii.of(context);

    return Expanded(
      child: Container(
        height: 54,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: radii.medium,
          border: NiyataStrokes.subtle(colors),
        ),
        alignment: Alignment.bottomLeft,
        child: Text(label, style: typography.monoBadge),
      ),
    );
  }
}
