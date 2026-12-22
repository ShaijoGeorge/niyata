import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../design_system/design_system.dart';
import '../models/timer_state.dart';

/// Ultra-recessed ghost corner overlay controls for guide, settings,
/// orientation, mode toggle, and date.
class ClockControls extends StatelessWidget {
  final bool visible;
  final bool highlighted;
  final AppMode currentMode;
  final String? formattedDate;
  final String? formatLabel;
  final VoidCallback onShowGuide;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onToggleFormat;
  final VoidCallback onToggleOrientation;
  final VoidCallback onToggleMode;
  final Key? guideKey;
  final Key? settingsKey;
  final Key? orientationKey;
  final Key? formatKey;
  final Key? modeKey;

  const ClockControls({
    super.key,
    required this.visible,
    this.highlighted = false,
    required this.currentMode,
    required this.onShowGuide,
    required this.onToggleOrientation,
    required this.onToggleMode,
    this.onOpenSettings,
    this.onToggleFormat,
    this.formattedDate,
    this.formatLabel,
    this.guideKey,
    this.settingsKey,
    this.orientationKey,
    this.formatKey,
    this.modeKey,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final motion = NiyataMotion.of(context);
    final duration = NiyataMotion.durationFor(
      context,
      motion.transitionStandard,
    );
    final idleColor = highlighted
        ? colors.inkPrimary
        : Colors.white.withValues(alpha: 0.45);

    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: SafeArea(
          child: Stack(
            children: [
              // Format & Mode Toggle Buttons (Bottom Right)
              Positioned(
                bottom: 20,
                right: 20,
                child: AnimatedOpacity(
                  opacity: visible ? 1.0 : 0.0,
                  duration: duration,
                  curve: motion.transitionCurve,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (currentMode == AppMode.clock &&
                          onToggleFormat != null &&
                          formatLabel != null)
                        Semantics(
                          button: true,
                          label: 'Clock format $formatLabel, tap to switch',
                          child: TextButton(
                            key: formatKey,
                            onPressed: visible ? onToggleFormat : null,
                            style: TextButton.styleFrom(
                              foregroundColor: idleColor,
                              minimumSize: const Size(
                                AppTheme.minTouchTarget,
                                AppTheme.minTouchTarget,
                              ),
                            ),
                            child: Text(
                              formatLabel!,
                              style: typography.monoBadge.copyWith(
                                color: idleColor,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      Semantics(
                        button: true,
                        label: currentMode == AppMode.clock
                            ? 'Switch to Focus Timer'
                            : 'Switch to Clock',
                        child: IconButton(
                          key: modeKey,
                          onPressed: visible ? onToggleMode : null,
                          icon: Icon(
                            currentMode == AppMode.clock
                                ? NiyataIcons.timerLight
                                : NiyataIcons.clockLight,
                            color: idleColor,
                            size: AppTheme.controlIconSize,
                          ),
                          tooltip: currentMode == AppMode.clock
                              ? 'Switch to Timer'
                              : 'Switch to Clock',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Rotation Toggle Button (Top Right)
              Positioned(
                top: 20,
                right: 20,
                child: AnimatedOpacity(
                  opacity: visible ? 1.0 : 0.0,
                  duration: duration,
                  curve: motion.transitionCurve,
                  child: Semantics(
                    button: true,
                    label: 'Rotate screen orientation',
                    child: IconButton(
                      key: orientationKey,
                      onPressed: visible ? onToggleOrientation : null,
                      icon: Icon(
                        NiyataIcons.rotateLight,
                        color: idleColor,
                        size: AppTheme.controlIconSize,
                      ),
                      tooltip: 'Rotate Screen',
                    ),
                  ),
                ),
              ),

              // Guide & Settings Buttons (Top Left)
              Positioned(
                top: 20,
                left: 20,
                child: AnimatedOpacity(
                  opacity: visible ? 1.0 : 0.0,
                  duration: duration,
                  curve: motion.transitionCurve,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: 'How to use guide',
                        child: IconButton(
                          key: guideKey,
                          onPressed: visible ? onShowGuide : null,
                          icon: Icon(
                            NiyataIcons.infoLight,
                            color: idleColor,
                            size: AppTheme.controlIconSize,
                          ),
                          tooltip: 'How to use',
                        ),
                      ),
                      if (onOpenSettings != null)
                        Semantics(
                          button: true,
                          label: 'Open settings',
                          child: IconButton(
                            key: settingsKey,
                            onPressed: visible ? onOpenSettings : null,
                            icon: Icon(
                              NiyataIcons.settingsLight,
                              color: idleColor,
                              size: AppTheme.controlIconSize,
                            ),
                            tooltip: 'Settings',
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              if (formattedDate != null)
                Positioned(
                  bottom: 32,
                  left: 28,
                  child: AnimatedOpacity(
                    opacity: visible ? 1.0 : 0.0,
                    duration: duration,
                    curve: motion.transitionCurve,
                    child: Semantics(
                      readOnly: true,
                      label: 'Current date $formattedDate',
                      child: Text(
                        formattedDate!,
                        style: AppTheme.dateTextStyle.copyWith(
                          color: colors.inkMuted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
