import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../design_system/design_system.dart';
import '../../models/app_preferences.dart';
import '../../models/clock_appearance_profile.dart';
import '../../models/focus_preset.dart';
import '../../models/timer_state.dart';
import '../../services/auth_service.dart';
import '../../services/feature_access_service.dart';
import '../../widgets/plus_lock_prompt.dart';
import '../clock_screen.dart';
import '../plus_overview_screen.dart';

String formatClockFormatLabel(ClockFormat format) {
  switch (format) {
    case ClockFormat.h12:
      return '12-hour';
    case ClockFormat.h12AmPm:
      return '12-hour (AM/PM)';
    case ClockFormat.h24:
      return '24-hour';
  }
}

String shortClockFormatBadge(
  ClockFormat format, {
  bool? showSeconds,
  bool showMilliseconds = false,
}) {
  final base = switch (format) {
    ClockFormat.h12 => '12H',
    ClockFormat.h12AmPm => '12H AM·PM',
    ClockFormat.h24 => '24H',
  };
  if (showMilliseconds) return '$base · MS';
  if (showSeconds == true) return '$base · SEC';
  return base;
}

/// Opens a compact sheet with a live clock preview for configuring Clock Format.
Future<void> showClockFormatSheet({
  required BuildContext context,
  required AppPreferences initialPreferences,
  ValueListenable<AppPreferences>? preferencesListenable,
  required ValueChanged<AppPreferences> onPreferencesChanged,
  required FeatureAccessService featureAccessService,
  AuthService? authService,
}) {
  var current = preferencesListenable?.value ?? initialPreferences;
  VoidCallback? listenableCallback;
  var sheetActive = true;

  return NiyataSheet.show<void>(
    context: context,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          if (preferencesListenable != null && listenableCallback == null) {
            listenableCallback = () {
              if (!sheetActive) return;
              final confirmed = preferencesListenable.value;
              if (confirmed != current) {
                setSheetState(() => current = confirmed);
              }
            };
            preferencesListenable.addListener(listenableCallback!);
          }
          final colors = NiyataColors.of(context);
          final typography = NiyataTypography.of(context);
          final spacing = NiyataSpacing.of(context);
          final radii = NiyataRadii.of(context);

          void apply(AppPreferences next) {
            setSheetState(() => current = next);
            onPreferencesChanged(next);
          }

          return NiyataSheet(
            title: 'Clock Format',
            subtitle: 'Preview updates immediately.',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Fixed-height live preview reusing the real ClockScreen renderer
                Container(
                  height: 112,
                  decoration: BoxDecoration(
                    color: colors.bgCanvas,
                    borderRadius: radii.medium,
                    border: NiyataStrokes.subtle(colors),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 800,
                        height: 450,
                        child: ClockScreen(
                          isPreview: true,
                          previewTime: ClockScreen.defaultPreviewTime,
                          previewPreferences: current,
                          featureAccessService: featureAccessService,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: spacing.md),
                // Fixed-geometry format selector cells
                Row(
                  children: [
                    for (int i = 0; i < ClockFormat.values.length; i++) ...[
                      if (i > 0) SizedBox(width: spacing.xs),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final format = ClockFormat.values[i];
                            final isSelected = current.clockFormat == format;
                            final label = switch (format) {
                              ClockFormat.h12 => '12H',
                              ClockFormat.h12AmPm => '12H AM/PM',
                              ClockFormat.h24 => '24H',
                            };
                            return NiyataPressable(
                              haptic: NiyataHaptic.selection,
                              onTap: () =>
                                  apply(current.copyWith(clockFormat: format)),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? colors.accentSolid
                                      : colors.bgCanvas,
                                  borderRadius: radii.small,
                                  border: Border.fromBorderSide(
                                    isSelected
                                        ? BorderSide(color: colors.accentSolid)
                                        : NiyataStrokes.subtleSide(colors),
                                  ),
                                ),
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: typography.monoSmall.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: isSelected
                                        ? colors.accentOnSolid
                                        : colors.inkSecondary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: spacing.md),
                NiyataSegmentedBar<ClockPrecision>(
                  expand: true,
                  selectedValue: current.clockPrecision,
                  segments: const [
                    NiyataSegment(value: ClockPrecision.minutes, label: 'MIN'),
                    NiyataSegment(value: ClockPrecision.seconds, label: 'SEC'),
                    NiyataSegment(
                      value: ClockPrecision.milliseconds,
                      label: 'MS',
                    ),
                  ],
                  onChanged: (precision) {
                    if (precision == ClockPrecision.milliseconds &&
                        featureAccessService.requiresPlus(
                          PlusFeature.millisecondsDisplay,
                        )) {
                      unawaited(
                        showPlusFeaturePrompt(
                          context: context,
                          feature: PlusFeature.millisecondsDisplay,
                          onViewPlus: () {
                            Navigator.of(sheetContext).pop();
                            openPlusOverviewScreen(
                              context,
                              authService: authService,
                              featureAccessService: featureAccessService,
                            );
                          },
                        ),
                      );
                      return;
                    }
                    apply(current.withClockPrecision(precision));
                  },
                ),
                SizedBox(height: spacing.md),
                NiyataGroup(
                  children: [
                    NiyataListTile(
                      title: 'Show Date',
                      trailing: NiyataSwitch(
                        value: current.showDate,
                        onChanged: (value) =>
                            apply(current.copyWith(showDate: value)),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.lg),
                NiyataButton(
                  label: 'Done',
                  variant: NiyataButtonVariant.primary,
                  expand: true,
                  borderRadius: radii.pillRadius,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          );
        },
      );
    },
  ).whenComplete(() {
    sheetActive = false;
    if (preferencesListenable != null && listenableCallback != null) {
      preferencesListenable.removeListener(listenableCallback!);
    }
  });
}

void openPlusOverviewScreen(
  BuildContext context, {
  AuthService? authService,
  required FeatureAccessService featureAccessService,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlusOverviewScreen(
        authService: authService,
        featureAccessService: featureAccessService,
      ),
    ),
  );
}

void showSettingsPlusLockPrompt(
  BuildContext context, {
  required PlusFeature feature,
  AuthService? authService,
  required FeatureAccessService featureAccessService,
}) {
  unawaited(
    showPlusFeaturePrompt(
      context: context,
      feature: feature,
      onViewPlus: () => openPlusOverviewScreen(
        context,
        authService: authService,
        featureAccessService: featureAccessService,
      ),
    ),
  );
}

/// Surfaces a clear error dialog when saving or deleting settings data fails.
Future<void> showSettingsStorageErrorDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return NiyataDialog.show<void>(
    context: context,
    builder: (dialogContext) => NiyataDialog(
      icon: NiyataIcons.error,
      title: title,
      message: message,
      actions: [
        NiyataButton(
          label: 'Close',
          variant: NiyataButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}

/// Precision monochrome stepper for numeric duration controls.
class SettingsStepper extends StatelessWidget {
  final String label;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const SettingsStepper({
    super.key,
    required this.label,
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NiyataIconButton(
          icon: NiyataIcons.remove,
          iconSize: 16,
          variant: NiyataIconButtonVariant.outlined,
          haptic: NiyataHaptic.selection,
          onPressed: canDecrement ? onDecrement : null,
        ),
        SizedBox(
          width: 56,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: typography.monoSmall.copyWith(color: colors.inkPrimary),
          ),
        ),
        NiyataIconButton(
          icon: NiyataIcons.add,
          iconSize: 16,
          variant: NiyataIconButtonVariant.outlined,
          haptic: NiyataHaptic.selection,
          onPressed: canIncrement ? onIncrement : null,
        ),
      ],
    );
  }
}

/// Monochrome chip selector card for fonts, layouts, and date formats.
class SettingsChipSelectorCard<T> extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final String Function(T) familyOf;
  final bool Function(T) isVariableOf;
  final bool Function(T)? isLockedOf;
  final ValueChanged<T> onSelected;

  const SettingsChipSelectorCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.familyOf,
    required this.isVariableOf,
    this.isLockedOf,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: colors.inkSecondary, size: 18),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: typography.cardTitle),
                    const SizedBox(height: 2),
                    Text(subtitle, style: typography.caption),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Column(
            children: [
              for (int row = 0; row < (options.length + 1) ~/ 2; row++) ...[
                if (row > 0) SizedBox(height: spacing.xs),
                Row(
                  children: [
                    for (int col = 0; col < 2; col++) ...[
                      if (col == 1) SizedBox(width: spacing.xs),
                      if (row * 2 + col < options.length)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final option = options[row * 2 + col];
                              final isSelected = option == selected;
                              final locked = isLockedOf?.call(option) ?? false;
                              final label = locked
                                  ? '${labelOf(option)} (Plus)'
                                  : labelOf(option);

                              return NiyataPressable(
                                haptic: NiyataHaptic.selection,
                                onTap: () => onSelected(option),
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colors.accentSolid
                                        : colors.bgCanvas,
                                    borderRadius: radii.small,
                                    border: Border.fromBorderSide(
                                      isSelected
                                          ? BorderSide(
                                              color: colors.accentSolid,
                                              width: NiyataStrokes.hairline,
                                            )
                                          : NiyataStrokes.subtleSide(colors),
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: familyOf(option),
                                      fontVariations: AppTheme.weightVariations(
                                        isVariableOf(option),
                                        500,
                                      ),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isSelected
                                          ? colors.accentOnSolid
                                          : (locked
                                                ? colors.inkMuted
                                                : colors.inkSecondary),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      else
                        const Expanded(child: SizedBox(height: 44)),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class PresetEditorDialog extends StatefulWidget {
  final FocusPreset? editing;
  final List<FocusPreset> existingPresets;
  final int initialFocusMinutes;
  final int initialBreakMinutes;

  const PresetEditorDialog({
    super.key,
    required this.editing,
    required this.existingPresets,
    required this.initialFocusMinutes,
    required this.initialBreakMinutes,
  });

  @override
  State<PresetEditorDialog> createState() => _PresetEditorDialogState();
}

class _PresetEditorDialogState extends State<PresetEditorDialog> {
  static const List<(String, int, int)> _suggestions = [
    ('Deep Work', 50, 10),
    ('Short Focus', 25, 5),
    ('Long Study', 90, 15),
  ];

  late final TextEditingController _nameController;
  late int _focusMinutes;
  late int _breakMinutes;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.editing?.name ?? '');
    _focusMinutes = widget.editing?.focusMinutes ?? widget.initialFocusMinutes;
    _breakMinutes = widget.editing?.breakMinutes ?? widget.initialBreakMinutes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final nameError = FocusPreset.validateName(
      _nameController.text,
      existing: widget.existingPresets,
      excludeId: widget.editing?.id,
    );
    final focusError = FocusPreset.validateFocusMinutes(_focusMinutes);
    final breakError = FocusPreset.validateBreakMinutes(_breakMinutes);
    final validationError = nameError ?? focusError ?? breakError;
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    final result = widget.editing == null
        ? FocusPreset.create(
            name: _nameController.text,
            focusMinutes: _focusMinutes,
            breakMinutes: _breakMinutes,
            existing: widget.existingPresets,
          )
        : widget.editing!.copyWith(
            name: _nameController.text,
            focusMinutes: _focusMinutes,
            breakMinutes: _breakMinutes,
            existing: widget.existingPresets,
          );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final isCreating = widget.editing == null;

    return NiyataDialog(
      title: isCreating ? 'New Focus Preset' : 'Edit Focus Preset',
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCreating) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _suggestions.map((s) {
                  return NiyataPressable(
                    haptic: NiyataHaptic.selection,
                    onTap: () {
                      setState(() {
                        _nameController.text = s.$1;
                        _focusMinutes = s.$2;
                        _breakMinutes = s.$3;
                        _errorText = null;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bgCanvas,
                        borderRadius: radii.small,
                        border: NiyataStrokes.subtle(colors),
                      ),
                      child: Text(
                        '${s.$1} (${s.$2}/${s.$3})',
                        style: typography.monoSmall.copyWith(fontSize: 11),
                      ),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: spacing.md),
            ],
            NiyataTextField(
              controller: _nameController,
              autofocus: isCreating,
              maxLength: FocusPreset.maxNameLength,
              label: 'Preset name',
              hintText:
                  'e.g. Deep Work (max ${FocusPreset.maxNameLength} chars)',
            ),
            SizedBox(height: spacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Focus', style: typography.bodySecondary),
                SettingsStepper(
                  label: '$_focusMinutes min',
                  canDecrement: _focusMinutes > AppPreferences.minFocusMinutes,
                  canIncrement: _focusMinutes < AppPreferences.maxFocusMinutes,
                  onDecrement: () => setState(() {
                    _focusMinutes -= AppPreferences.focusStepMinutes;
                  }),
                  onIncrement: () => setState(() {
                    _focusMinutes += AppPreferences.focusStepMinutes;
                  }),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Break', style: typography.bodySecondary),
                SettingsStepper(
                  label: '$_breakMinutes min',
                  canDecrement: _breakMinutes > AppPreferences.minBreakMinutes,
                  canIncrement: _breakMinutes < AppPreferences.maxBreakMinutes,
                  onDecrement: () => setState(() {
                    _breakMinutes -= AppPreferences.breakStepMinutes;
                  }),
                  onIncrement: () => setState(() {
                    _breakMinutes += AppPreferences.breakStepMinutes;
                  }),
                ),
              ],
            ),
            if (_errorText != null) ...[
              SizedBox(height: spacing.sm),
              Text(
                _errorText!,
                style: typography.caption.copyWith(color: colors.inkPrimary),
              ),
            ],
          ],
        ),
      ),
      actions: [
        NiyataButton(
          label: 'Cancel',
          variant: NiyataButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        NiyataButton(
          label: 'Save',
          variant: NiyataButtonVariant.primary,
          onPressed: _save,
        ),
      ],
    );
  }
}

class AppearanceProfileNameDialog extends StatefulWidget {
  final List<ClockAppearanceProfile> existingProfiles;
  final ClockAppearanceProfile? renaming;
  final ClockAppearanceSnapshot currentAppearance;

  const AppearanceProfileNameDialog({
    super.key,
    required this.existingProfiles,
    required this.currentAppearance,
    this.renaming,
  });

  @override
  State<AppearanceProfileNameDialog> createState() =>
      _AppearanceProfileNameDialogState();
}

class _AppearanceProfileNameDialogState
    extends State<AppearanceProfileNameDialog> {
  late final TextEditingController _nameController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.renaming?.name ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text;
    final nameError = ClockAppearanceProfile.validateName(
      name,
      existing: widget.existingProfiles,
      excludeId: widget.renaming?.id,
    );
    if (nameError != null) {
      setState(() => _errorText = nameError);
      return;
    }

    try {
      final result = widget.renaming != null
          ? widget.renaming!.copyWith(
              name: name,
              existing: widget.existingProfiles,
            )
          : ClockAppearanceProfile.create(
              name: name,
              appearance: widget.currentAppearance,
              existing: widget.existingProfiles,
            );
      Navigator.of(context).pop(result);
    } on ClockAppearanceProfileValidationException catch (e) {
      setState(() => _errorText = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final isRenaming = widget.renaming != null;

    return NiyataDialog(
      title: isRenaming
          ? 'Rename Appearance Profile'
          : 'Save Appearance Profile',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NiyataTextField(
            controller: _nameController,
            autofocus: true,
            maxLength: ClockAppearanceProfile.maxNameLength,
            label: 'Profile name',
            hintText:
                'e.g. Minimal, Editorial (max ${ClockAppearanceProfile.maxNameLength} chars)',
            onSubmitted: (_) => _save(),
          ),
          SizedBox(height: spacing.xs),
          Text(
            (widget.renaming?.appearance ?? widget.currentAppearance)
                .summaryLabel(),
            style: typography.caption,
          ),
          if (_errorText != null) ...[
            SizedBox(height: spacing.xs),
            Text(
              _errorText!,
              style: typography.caption.copyWith(color: colors.inkPrimary),
            ),
          ],
        ],
      ),
      actions: [
        NiyataButton(
          label: 'Cancel',
          variant: NiyataButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        NiyataButton(
          label: 'Save',
          variant: NiyataButtonVariant.primary,
          onPressed: _save,
        ),
      ],
    );
  }
}
