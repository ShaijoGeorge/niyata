import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/feature_access_service.dart';

/// Display metadata for the implemented NIYATA Plus features.
@immutable
class PlusFeatureInfo {
  final PlusFeature feature;
  final String title;
  final String description;
  final String lockMessage;
  final IconData icon;

  const PlusFeatureInfo({
    required this.feature,
    required this.title,
    required this.description,
    required this.lockMessage,
    required this.icon,
  });

  static const List<PlusFeatureInfo> all = [
    PlusFeatureInfo(
      feature: PlusFeature.customClockFont,
      title: 'Additional Clock Fonts',
      description:
          'Choose from Roboto Mono, IBM Plex Mono, Space Grotesk, JetBrains Mono, and Digital-7.',
      lockMessage:
          'Use additional clock digit fonts beyond the default Inter font.',
      icon: Icons.text_fields,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.customClockScale,
      title: 'Custom Clock Scale',
      description: 'Adjust clock digit scale between 60% and 150%.',
      lockMessage:
          'Customize the clock size beyond the default responsive scale.',
      icon: Icons.format_size,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.additionalClockLayouts,
      title: 'Additional Clock Layouts',
      description:
          'Switch between Classic, Editorial, Compact, and Stacked layouts.',
      lockMessage: 'Unlock Editorial, Compact, and Stacked clock layouts.',
      icon: Icons.dashboard_outlined,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.millisecondsDisplay,
      title: 'Milliseconds Display',
      description: 'Show centiseconds alongside hours, minutes, and seconds.',
      lockMessage:
          'Display milliseconds alongside seconds on the clock screen.',
      icon: Icons.speed,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.additionalDateFormats,
      title: 'Additional Date Formats',
      description: 'Additional clock date presentation options.',
      lockMessage: 'Choose from additional date presentation formats.',
      icon: Icons.calendar_today_outlined,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.hideWordmark,
      title: 'Hide NIYATA Wordmark',
      description: 'Option to hide the clock wordmark.',
      lockMessage:
          'Choose a cleaner clock display without the NIYATA wordmark.',
      icon: Icons.visibility_off_outlined,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.savedClockProfiles,
      title: 'Saved Clock Appearance Profiles',
      description: 'Save and apply named clock appearance configurations.',
      lockMessage: 'Save different clock appearances and switch between them.',
      icon: Icons.style_outlined,
    ),
    PlusFeatureInfo(
      feature: PlusFeature.savedFocusPresets,
      title: 'Saved Focus Presets',
      description: 'Save and switch between focus and break configurations.',
      lockMessage:
          'Save and switch between your favourite focus configurations.',
      icon: Icons.bookmarks_outlined,
    ),
  ];

  static PlusFeatureInfo forFeature(PlusFeature feature) {
    return all.firstWhere(
      (info) => info.feature == feature,
      orElse: () => all.first,
    );
  }
}

/// Shows a tight `NiyataSheet` explaining a locked NIYATA Plus feature.
Future<void> showPlusFeaturePrompt({
  required BuildContext context,
  required PlusFeature feature,
  required VoidCallback onViewPlus,
}) {
  final info = PlusFeatureInfo.forFeature(feature);

  return NiyataSheet.show<void>(
    context: context,
    builder: (sheetContext) {
      final colors = NiyataColors.of(sheetContext);
      final typography = NiyataTypography.of(sheetContext);
      final spacing = NiyataSpacing.of(sheetContext);
      final radii = NiyataRadii.of(sheetContext);

      return NiyataSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.bgSurface1,
                    border: NiyataStrokes.strong(colors),
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    size: 20,
                    color: colors.inkPrimary,
                  ),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const NiyataBadge(
                        label: 'NIYATA PLUS',
                        tone: NiyataBadgeTone.solid,
                      ),
                      SizedBox(height: spacing.xs),
                      Text(info.title, style: typography.cardTitle),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.md),
            NiyataCard(
              tone: NiyataCardTone.surface1,
              padding: EdgeInsets.all(spacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(info.icon, size: 18, color: colors.inkSecondary),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      '${info.lockMessage}\n\nThis feature is part of NIYATA Plus. Standard clock and focus timer controls remain free.',
                      style: typography.bodySecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.lg),
            NiyataButton(
              label: 'View NIYATA Plus',
              variant: NiyataButtonVariant.primary,
              expand: true,
              borderRadius: radii.pillRadius,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                onViewPlus();
              },
            ),
            SizedBox(height: spacing.xs),
            NiyataButton(
              label: 'Not now',
              variant: NiyataButtonVariant.ghost,
              expand: true,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}
