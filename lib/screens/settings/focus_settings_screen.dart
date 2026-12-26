import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../models/app_preferences.dart';
import '../../models/focus_preset.dart';
import '../../services/auth_service.dart';
import '../../services/feature_access_service.dart';
import '../../services/preferences_service.dart';
import 'settings_shared.dart';

/// Sub-screen for Focus Presets, Focus/Break Durations, and Feedback & Alerts.
class FocusSettingsScreen extends StatefulWidget {
  final AppPreferences initialPreferences;
  final ValueListenable<AppPreferences>? preferencesListenable;
  final ValueChanged<AppPreferences> onPreferencesChanged;
  final ValueChanged<FocusPreset>? onPresetSelected;
  final FeatureAccessService featureAccessService;
  final PreferencesService preferencesService;
  final AuthService? authService;

  const FocusSettingsScreen({
    super.key,
    required this.initialPreferences,
    this.preferencesListenable,
    required this.onPreferencesChanged,
    this.onPresetSelected,
    required this.featureAccessService,
    required this.preferencesService,
    this.authService,
  });

  @override
  State<FocusSettingsScreen> createState() => _FocusSettingsScreenState();
}

class _FocusSettingsScreenState extends State<FocusSettingsScreen> {
  late AppPreferences _prefs;
  List<FocusPreset> _presets = const [];
  String? _selectedPresetId;

  @override
  void initState() {
    super.initState();
    _prefs = widget.preferencesListenable?.value ?? widget.initialPreferences;
    widget.preferencesListenable?.addListener(_onConfirmedPreferencesChanged);
    widget.featureAccessService.addListener(_onAccessChanged);
    _loadPresets();
  }

  @override
  void dispose() {
    widget.preferencesListenable?.removeListener(
      _onConfirmedPreferencesChanged,
    );
    widget.featureAccessService.removeListener(_onAccessChanged);
    super.dispose();
  }

  void _onConfirmedPreferencesChanged() {
    final next = widget.preferencesListenable?.value;
    if (!mounted || next == null || next == _prefs) return;
    setState(() {
      _prefs = next;
      if (_selectedPresetId != null) {
        final selected = _presets
            .where((p) => p.id == _selectedPresetId)
            .firstOrNull;
        if (selected == null ||
            selected.focusMinutes != next.focusDurationMinutes ||
            selected.breakMinutes != next.breakDurationMinutes) {
          _selectedPresetId = null;
        }
      }
    });
  }

  void _onAccessChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPresets() async {
    final presets = await widget.preferencesService.loadFocusPresets();
    final selectedId = await widget.preferencesService
        .loadSelectedFocusPresetId();
    if (!mounted) return;

    final hasSelected =
        selectedId != null && presets.any((p) => p.id == selectedId);
    if (selectedId != null && !hasSelected) {
      unawaited(widget.preferencesService.saveSelectedFocusPresetId(null));
    }

    setState(() {
      _presets = presets;
      _selectedPresetId = hasSelected ? selectedId : null;
    });
  }

  void _update(AppPreferences next) {
    String? nextSelectedId = _selectedPresetId;
    if (nextSelectedId != null) {
      final selected = _presets
          .where((p) => p.id == nextSelectedId)
          .firstOrNull;
      if (selected == null ||
          selected.focusMinutes != next.focusDurationMinutes ||
          selected.breakMinutes != next.breakDurationMinutes) {
        nextSelectedId = null;
        unawaited(widget.preferencesService.saveSelectedFocusPresetId(null));
      }
    }
    setState(() {
      _prefs = next;
      _selectedPresetId = nextSelectedId;
    });
    widget.onPreferencesChanged(next);
  }

  void _showLock(PlusFeature feature) {
    showSettingsPlusLockPrompt(
      context,
      feature: feature,
      authService: widget.authService,
      featureAccessService: widget.featureAccessService,
    );
  }

  Future<void> _selectPreset(FocusPreset preset) async {
    if (!widget.featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showLock(PlusFeature.savedFocusPresets);
      return;
    }
    final saved = await widget.preferencesService.saveSelectedFocusPresetId(
      preset.id,
    );
    if (!mounted) return;
    if (!saved) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not select preset',
        message:
            'Your preset selection could not be saved to device storage. Please try again.',
      );
      return;
    }
    setState(() => _selectedPresetId = preset.id);
    _update(
      _prefs.copyWith(
        focusDurationMinutes: preset.focusMinutes,
        breakDurationMinutes: preset.breakMinutes,
      ),
    );
    widget.onPresetSelected?.call(preset);
  }

  Future<void> _showPresetEditorDialog({FocusPreset? editing}) async {
    if (!widget.featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showLock(PlusFeature.savedFocusPresets);
      return;
    }
    final saved = await NiyataDialog.show<FocusPreset>(
      context: context,
      builder: (_) => PresetEditorDialog(
        editing: editing,
        existingPresets: _presets,
        initialFocusMinutes: _prefs.focusDurationMinutes,
        initialBreakMinutes: _prefs.breakDurationMinutes,
      ),
    );
    if (saved == null || !mounted) return;

    final persisted = await widget.preferencesService.saveFocusPreset(saved);
    if (!mounted) return;
    if (!persisted) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not save preset',
        message:
            'Your focus preset could not be saved to device storage. Please try again.',
      );
      return;
    }

    final updated = List<FocusPreset>.from(_presets);
    final idx = updated.indexWhere((p) => p.id == saved.id);
    if (idx >= 0) {
      updated[idx] = saved;
    } else {
      updated.add(saved);
    }

    setState(() => _presets = updated);

    if (_selectedPresetId == saved.id) {
      await _selectPreset(saved);
    }
  }

  Future<void> _confirmDeletePreset(FocusPreset preset) async {
    if (!widget.featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showLock(PlusFeature.savedFocusPresets);
      return;
    }
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (ctx) => NiyataDialog(
        icon: NiyataIcons.delete,
        title: 'Delete preset?',
        message:
            'Remove "${preset.name}" (${preset.focusMinutes}m / ${preset.breakMinutes}m)?',
        actions: [
          NiyataButton(
            label: 'Cancel',
            variant: NiyataButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          NiyataButton(
            label: 'Delete',
            variant: NiyataButtonVariant.destructive,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final deleted = await widget.preferencesService.deleteFocusPreset(
      preset.id,
    );
    if (!mounted) return;
    if (!deleted) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not delete preset',
        message:
            'Your focus preset could not be removed from device storage. Please try again.',
      );
      return;
    }

    setState(() {
      _presets = _presets.where((p) => p.id != preset.id).toList();
      if (_selectedPresetId == preset.id) {
        _selectedPresetId = null;
      }
    });
  }

  Widget _buildFocusPresetsCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final presetAccess = widget.featureAccessService.evaluate(
      PlusFeature.savedFocusPresets,
    );
    final isLocked = !presetAccess.isAllowed;
    final subtitle = switch (presetAccess.status) {
      FeatureAccessStatus.allowed => 'Save and switch focus & break durations',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to save and switch presets',
    };

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(NiyataIcons.bookmark, color: colors.inkSecondary, size: 18),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked ? 'Focus Presets (Plus)' : 'Focus Presets',
                      style: typography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: typography.caption),
                  ],
                ),
              ),
              if (!isLocked)
                NiyataButton(
                  label: 'New',
                  icon: NiyataIcons.add,
                  variant: NiyataButtonVariant.secondary,
                  onPressed: () => _showPresetEditorDialog(),
                )
              else
                NiyataButton(
                  label: 'Unlock',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: () => _showLock(PlusFeature.savedFocusPresets),
                ),
            ],
          ),
          SizedBox(height: spacing.md),
          if (_presets.isEmpty)
            Text(
              'No saved presets yet. Tap New to save a focus and break pair.',
              style: typography.caption,
            )
          else
            Column(
              children: _presets.map((preset) {
                final isSelected = preset.id == _selectedPresetId;
                return Padding(
                  padding: EdgeInsets.only(top: spacing.xs),
                  child: NiyataPressable(
                    haptic: NiyataHaptic.selection,
                    onTap: () => _selectPreset(preset),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        spacing.sm,
                        spacing.xs,
                        spacing.xxs,
                        spacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bgCanvas,
                        borderRadius: radii.medium,
                        border: Border.fromBorderSide(
                          isSelected
                              ? NiyataStrokes.focusSide(colors)
                              : NiyataStrokes.subtleSide(colors),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? NiyataIcons.checkCircleFill
                                : NiyataIcons.circle,
                            size: 18,
                            color: isSelected
                                ? colors.accentSolid
                                : colors.inkMuted,
                          ),
                          SizedBox(width: spacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: typography.cardTitle,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${preset.focusMinutes}m focus · ${preset.breakMinutes}m break',
                                  style: typography.monoSmall,
                                ),
                              ],
                            ),
                          ),
                          NiyataIconButton(
                            icon: NiyataIcons.edit,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Edit preset',
                            onPressed: () =>
                                _showPresetEditorDialog(editing: preset),
                          ),
                          NiyataIconButton(
                            icon: NiyataIcons.delete,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Delete preset',
                            onPressed: () => _confirmDeletePreset(preset),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Focus & Timer')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const SectionHeader(title: 'Presets & Durations'),
          _buildFocusPresetsCard(context),
          SizedBox(height: spacing.sm),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.timer,
                title: 'Focus Duration',
                subtitle: 'Applies to next focus session (5–120 min)',
                trailing: SettingsStepper(
                  label: '${_prefs.focusDurationMinutes} min',
                  canDecrement:
                      _prefs.focusDurationMinutes >
                      AppPreferences.minFocusMinutes,
                  canIncrement:
                      _prefs.focusDurationMinutes <
                      AppPreferences.maxFocusMinutes,
                  onDecrement: () => _update(
                    _prefs.copyWith(
                      focusDurationMinutes:
                          _prefs.focusDurationMinutes -
                          AppPreferences.focusStepMinutes,
                    ),
                  ),
                  onIncrement: () => _update(
                    _prefs.copyWith(
                      focusDurationMinutes:
                          _prefs.focusDurationMinutes +
                          AppPreferences.focusStepMinutes,
                    ),
                  ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.breakCup,
                title: 'Break Duration',
                subtitle: 'Applies to next break session (1–30 min)',
                trailing: SettingsStepper(
                  label: '${_prefs.breakDurationMinutes} min',
                  canDecrement:
                      _prefs.breakDurationMinutes >
                      AppPreferences.minBreakMinutes,
                  canIncrement:
                      _prefs.breakDurationMinutes <
                      AppPreferences.maxBreakMinutes,
                  onDecrement: () => _update(
                    _prefs.copyWith(
                      breakDurationMinutes:
                          _prefs.breakDurationMinutes -
                          AppPreferences.breakStepMinutes,
                    ),
                  ),
                  onIncrement: () => _update(
                    _prefs.copyWith(
                      breakDurationMinutes:
                          _prefs.breakDurationMinutes +
                          AppPreferences.breakStepMinutes,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Feedback & Alerts'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.sound,
                title: 'Completion Sound',
                subtitle: 'Play chime when timer finishes',
                trailing: NiyataSwitch(
                  value: _prefs.soundEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(soundEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.vibration,
                title: 'Completion Vibration',
                subtitle: 'Haptic feedback when timer finishes',
                trailing: NiyataSwitch(
                  value: _prefs.vibrationEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(vibrationEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.notification,
                title: 'Timer Alerts',
                subtitle: 'Notify when focus or break completes in background',
                trailing: NiyataSwitch(
                  value: _prefs.notificationsEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(notificationsEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.ongoingNotification,
                title: 'Ongoing Countdown',
                subtitle: 'Show live timer countdown in notification shade',
                trailing: NiyataSwitch(
                  value: _prefs.ongoingNotificationEnabled,
                  onChanged: (value) => _update(
                    _prefs.copyWith(ongoingNotificationEnabled: value),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
