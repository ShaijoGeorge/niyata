import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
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

/// Shows a reusable dialog explaining a locked NIYATA Plus feature.
Future<void> showPlusFeaturePrompt({
  required BuildContext context,
  required PlusFeature feature,
  required VoidCallback onViewPlus,
}) {
  final info = PlusFeatureInfo.forFeature(feature);

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.surfaceBorder),
      ),
      title: Row(
        children: [
          Icon(info.icon, color: AppTheme.primaryText, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'NIYATA PLUS',
                  style: TextStyle(
                    color: AppTheme.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  info.title,
                  style: const TextStyle(
                    color: AppTheme.primaryText,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Text(
        '${info.lockMessage}\n\nThis feature is part of NIYATA Plus. Standard clock and focus timer controls remain free.',
        style: const TextStyle(
          color: AppTheme.secondaryText,
          fontSize: 14,
          height: 1.45,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: TextButton.styleFrom(foregroundColor: AppTheme.subtleText),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            onViewPlus();
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryText,
            foregroundColor: AppTheme.background,
          ),
          child: const Text('View NIYATA Plus'),
        ),
      ],
    ),
  );
}
