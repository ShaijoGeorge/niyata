import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../design_system/design_system.dart';
import '../models/app_preferences.dart';
import '../models/clock_appearance_profile.dart';
import '../models/focus_preset.dart';
import '../models/timer_state.dart';
import '../services/auth_service.dart';
import '../services/date_formatter.dart';
import '../services/feature_access_service.dart';
import '../services/measurement_service.dart';
import '../services/plus_entitlement_service.dart';
import '../services/preferences_service.dart';
import '../widgets/plus_lock_prompt.dart';
import 'account_screen.dart';
import 'plus_overview_screen.dart';

/// Application settings screen for clock, display, feedback, and durations.
class SettingsScreen extends StatefulWidget {
  final AppPreferences initialPreferences;
  final ValueChanged<AppPreferences>? onPreferencesChanged;
  final ValueChanged<FocusPreset>? onPresetSelected;
  final AuthService? authService;
  final MeasurementService? measurementService;
  final FeatureAccessService? featureAccessService;
  final PreferencesService? preferencesService;

  const SettingsScreen({
    super.key,
    this.initialPreferences = const AppPreferences(),
    this.onPreferencesChanged,
    this.onPresetSelected,
    this.authService,
    this.measurementService,
    this.featureAccessService,
    this.preferencesService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppPreferences _prefs;
  late final MeasurementService _measurementService;
  late final PreferencesService _preferencesService;
  late final FeatureAccessService _featureAccessService;
  PlusEntitlementService? _ownedEntitlementService;
  FeatureAccessService? _ownedFeatureAccessService;
  bool _analyticsOptedOut = false;
  List<FocusPreset> _presets = const [];
  String? _selectedPresetId;
  List<ClockAppearanceProfile> _appearanceProfiles = const [];
  String? _selectedAppearanceProfileId;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    _prefs = widget.initialPreferences;
    _measurementService = widget.measurementService ?? MeasurementService();
    _preferencesService = widget.preferencesService ?? PreferencesService();
    if (widget.featureAccessService != null) {
      _featureAccessService = widget.featureAccessService!;
    } else {
      final entitlement = PlusEntitlementService();
      _ownedEntitlementService = entitlement;
      _ownedFeatureAccessService = FeatureAccessService(
        entitlementService: entitlement,
      );
      _featureAccessService = _ownedFeatureAccessService!;
    }
    _featureAccessService.addListener(_onFeatureAccessChanged);
    _loadAnalyticsOptOut();
    _loadPresets();
    _loadAppearanceProfiles();
  }

  void _onFeatureAccessChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _featureAccessService.removeListener(_onFeatureAccessChanged);
    _ownedFeatureAccessService?.dispose();
    _ownedEntitlementService?.dispose();
    super.dispose();
  }

  Future<void> _loadAnalyticsOptOut() async {
    final optedOut = await _measurementService.isOptedOut();
    if (!mounted) return;
    setState(() => _analyticsOptedOut = optedOut);
  }

  Future<void> _loadPresets() async {
    final presets = await _preferencesService.loadFocusPresets();
    final selectedId = await _preferencesService.loadSelectedFocusPresetId();
    if (!mounted) return;

    final hasSelected =
        selectedId != null && presets.any((p) => p.id == selectedId);
    if (selectedId != null && !hasSelected) {
      unawaited(_preferencesService.saveSelectedFocusPresetId(null));
    }

    setState(() {
      _presets = presets;
      _selectedPresetId = hasSelected ? selectedId : null;
    });
  }

  Future<void> _loadAppearanceProfiles() async {
    final profiles = await _preferencesService.loadClockAppearanceProfiles();
    final selectedId = await _preferencesService
        .loadSelectedClockAppearanceProfileId();
    if (!mounted) return;

    final selected = selectedId == null
        ? null
        : profiles.where((p) => p.id == selectedId).firstOrNull;
    if (selectedId != null && selected == null) {
      unawaited(_preferencesService.saveSelectedClockAppearanceProfileId(null));
    }

    final isExactMatch =
        selected != null && selected.appearance.matchesPreferences(_prefs);

    setState(() {
      _appearanceProfiles = profiles;
      _selectedAppearanceProfileId = isExactMatch ? selectedId : null;
    });
  }

  Future<void> _applyAppearanceProfile(ClockAppearanceProfile profile) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedClockProfiles)) {
      _showPlusLockPrompt(PlusFeature.savedClockProfiles);
      return;
    }
    final next = profile.appearance.applyTo(_prefs);
    setState(() => _selectedAppearanceProfileId = profile.id);
    _update(next);
    await _preferencesService.saveSelectedClockAppearanceProfileId(profile.id);
  }

  Future<void> _updateAppearanceProfileFromCurrent(
    ClockAppearanceProfile profile,
  ) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedClockProfiles)) {
      _showPlusLockPrompt(PlusFeature.savedClockProfiles);
      return;
    }
    final updated = profile.copyWith(
      appearance: ClockAppearanceSnapshot.fromPreferences(_prefs),
    );
    await _preferencesService.saveClockAppearanceProfile(updated);
    await _preferencesService.saveSelectedClockAppearanceProfileId(updated.id);
    if (!mounted) return;
    setState(() {
      _appearanceProfiles = _appearanceProfiles
          .map((p) => p.id == updated.id ? updated : p)
          .toList();
      _selectedAppearanceProfileId = updated.id;
    });
  }

  Future<void> _showAppearanceProfileDialog({
    ClockAppearanceProfile? renaming,
  }) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedClockProfiles)) {
      _showPlusLockPrompt(PlusFeature.savedClockProfiles);
      return;
    }
    final saved = await NiyataDialog.show<ClockAppearanceProfile>(
      context: context,
      builder: (_) => _AppearanceProfileNameDialog(
        existingProfiles: _appearanceProfiles,
        renaming: renaming,
        currentAppearance: ClockAppearanceSnapshot.fromPreferences(_prefs),
      ),
    );
    if (saved == null || !mounted) return;

    await _preferencesService.saveClockAppearanceProfile(saved);
    if (renaming == null) {
      await _preferencesService.saveSelectedClockAppearanceProfileId(saved.id);
    }
    if (!mounted) return;
    setState(() {
      if (renaming != null) {
        _appearanceProfiles = _appearanceProfiles
            .map((p) => p.id == saved.id ? saved : p)
            .toList();
      } else {
        _appearanceProfiles = [..._appearanceProfiles, saved];
        _selectedAppearanceProfileId = saved.id;
      }
    });
  }

  Future<void> _confirmDeleteAppearanceProfile(
    ClockAppearanceProfile profile,
  ) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedClockProfiles)) {
      _showPlusLockPrompt(PlusFeature.savedClockProfiles);
      return;
    }
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (ctx) => NiyataDialog(
        icon: Icons.delete_outline,
        title: 'Delete profile?',
        message:
            'Remove "${profile.name}"? Your current clock appearance will not change.',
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

    await _preferencesService.deleteClockAppearanceProfile(profile.id);
    if (!mounted) return;
    setState(() {
      _appearanceProfiles = _appearanceProfiles
          .where((p) => p.id != profile.id)
          .toList();
      if (_selectedAppearanceProfileId == profile.id) {
        _selectedAppearanceProfileId = null;
      }
    });
  }

  void _openPlusOverview() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlusOverviewScreen(
          authService: widget.authService,
          featureAccessService: _featureAccessService,
        ),
      ),
    );
  }

  void _showPlusLockPrompt(PlusFeature feature) {
    unawaited(
      showPlusFeaturePrompt(
        context: context,
        feature: feature,
        onViewPlus: _openPlusOverview,
      ),
    );
  }

  Future<void> _selectPreset(FocusPreset preset) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showPlusLockPrompt(PlusFeature.savedFocusPresets);
      return;
    }
    setState(() => _selectedPresetId = preset.id);
    await _preferencesService.saveSelectedFocusPresetId(preset.id);
    _update(
      _prefs.copyWith(
        focusDurationMinutes: preset.focusMinutes,
        breakDurationMinutes: preset.breakMinutes,
      ),
    );
    widget.onPresetSelected?.call(preset);
  }

  Future<void> _showPresetEditorDialog({FocusPreset? editing}) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showPlusLockPrompt(PlusFeature.savedFocusPresets);
      return;
    }
    final saved = await NiyataDialog.show<FocusPreset>(
      context: context,
      builder: (_) => _PresetEditorDialog(
        editing: editing,
        existingPresets: _presets,
        initialFocusMinutes: _prefs.focusDurationMinutes,
        initialBreakMinutes: _prefs.breakDurationMinutes,
        buildStepper: _buildStepper,
      ),
    );
    if (saved == null || !mounted) return;

    await _preferencesService.saveFocusPreset(saved);
    final updated = List<FocusPreset>.from(_presets);
    final idx = updated.indexWhere((p) => p.id == saved.id);
    if (idx >= 0) {
      updated[idx] = saved;
    } else {
      updated.add(saved);
    }
    if (!mounted) return;

    setState(() => _presets = updated);

    if (_selectedPresetId == saved.id) {
      await _selectPreset(saved);
    }
  }

  Future<void> _confirmDeletePreset(FocusPreset preset) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showPlusLockPrompt(PlusFeature.savedFocusPresets);
      return;
    }
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (ctx) => NiyataDialog(
        icon: Icons.delete_outline,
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

    await _preferencesService.deleteFocusPreset(preset.id);
    if (!mounted) return;

    setState(() {
      _presets = _presets.where((p) => p.id != preset.id).toList();
      if (_selectedPresetId == preset.id) {
        _selectedPresetId = null;
      }
    });
  }

  Future<void> _toggleAnalytics(bool enabled) async {
    final optedOut = !enabled;
    setState(() => _analyticsOptedOut = optedOut);
    await _measurementService.setOptedOut(optedOut);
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
        unawaited(_preferencesService.saveSelectedFocusPresetId(null));
      }
    }
    String? nextSelectedProfileId = _selectedAppearanceProfileId;
    if (nextSelectedProfileId != null) {
      final selectedProfile = _appearanceProfiles
          .where((p) => p.id == nextSelectedProfileId)
          .firstOrNull;
      if (selectedProfile == null ||
          !selectedProfile.appearance.matchesPreferences(next)) {
        nextSelectedProfileId = null;
        unawaited(
          _preferencesService.saveSelectedClockAppearanceProfileId(null),
        );
      }
    }
    setState(() {
      _prefs = next;
      _selectedPresetId = nextSelectedId;
      _selectedAppearanceProfileId = nextSelectedProfileId;
    });
    widget.onPreferencesChanged?.call(next);
  }

  String _formatLabel(ClockFormat format) {
    switch (format) {
      case ClockFormat.h12:
        return '12-hour';
      case ClockFormat.h12AmPm:
        return '12-hour (AM/PM)';
      case ClockFormat.h24:
        return '24-hour';
    }
  }

  void _cycleClockFormat() {
    final ClockFormat next;
    switch (_prefs.clockFormat) {
      case ClockFormat.h12:
        next = ClockFormat.h24;
        break;
      case ClockFormat.h24:
        next = ClockFormat.h12AmPm;
        break;
      case ClockFormat.h12AmPm:
        next = ClockFormat.h12;
        break;
    }
    _update(_prefs.copyWith(clockFormat: next));
  }

  Widget _buildFontPreviewCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final previewScale = _prefs.clockScale.clamp(0.60, 1.50);
    final clockStyle = AppTheme.displayTextStyle(clockFont: _prefs.clockFont)
        .copyWith(
          fontSize: 32 * previewScale,
          letterSpacing: _prefs.clockFont == ClockFont.digital7 ? 1.5 : 2.0,
        );
    final periodStyle = AppTheme.periodTextStyle(
      clockFont: _prefs.clockFont,
    ).copyWith(fontSize: 12 * previewScale, letterSpacing: 1.2);

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('LIVE PREVIEW', style: typography.sectionLabel),
              const Spacer(),
              Text(
                _prefs.clockLayout.displayName.toUpperCase(),
                style: typography.monoBadge.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: _buildPreviewContent(
                    context,
                    clockStyle,
                    periodStyle,
                  ),
                ),
              ),
              SizedBox(width: spacing.sm),
              if (_prefs.showDate)
                Flexible(
                  child: Text(
                    DateFormatter.format(
                      DateTime(2026, 12, 18),
                      _prefs.dateFormat,
                      locale: Localizations.maybeLocaleOf(context),
                      uppercase: true,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typography.monoSmall.copyWith(
                      fontSize: 11,
                      color: colors.inkSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewContent(
    BuildContext context,
    TextStyle clockStyle,
    TextStyle periodStyle,
  ) {
    final colors = NiyataColors.of(context);
    final radii = NiyataRadii.of(context);

    switch (_prefs.clockLayout) {
      case ClockLayout.classic:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('12:45:09', style: clockStyle),
            const SizedBox(width: 6),
            Text('PM', style: periodStyle),
          ],
        );
      case ClockLayout.editorial:
        return Row(
          children: [
            Text('12:45', style: clockStyle),
            const SizedBox(width: 10),
            Container(width: 1, height: 24, color: colors.borderStrong),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('09', style: periodStyle),
                Text(
                  'PM',
                  style: periodStyle.copyWith(
                    fontSize: periodStyle.fontSize! * 0.75,
                    color: colors.inkSecondary,
                  ),
                ),
              ],
            ),
          ],
        );
      case ClockLayout.compact:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.bgCanvas,
            borderRadius: radii.small,
            border: NiyataStrokes.subtle(colors),
          ),
          child: Row(
            children: [
              Text(
                '12:45:09',
                style: clockStyle.copyWith(
                  fontSize: clockStyle.fontSize! * 0.75,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'PM',
                style: periodStyle.copyWith(
                  fontSize: periodStyle.fontSize! * 0.8,
                ),
              ),
            ],
          ),
        );
      case ClockLayout.stacked:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '12',
                  style: clockStyle.copyWith(
                    fontSize: clockStyle.fontSize! * 0.72,
                    height: 0.95,
                  ),
                ),
                Text(
                  '45',
                  style: clockStyle.copyWith(
                    fontSize: clockStyle.fontSize! * 0.72,
                    color: colors.inkSecondary,
                    height: 0.95,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            Text('09 PM', style: periodStyle),
          ],
        );
    }
  }

  Widget _buildChipSelectorCard<T>(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required List<T> options,
    required T selected,
    required String Function(T) labelOf,
    required String Function(T) familyOf,
    required bool Function(T) isVariableOf,
    bool Function(T)? isLockedOf,
    required ValueChanged<T> onSelected,
  }) {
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
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: options.map((option) {
              final isSelected = option == selected;
              final locked = isLockedOf?.call(option) ?? false;
              final label = locked
                  ? '${labelOf(option)} (Plus)'
                  : labelOf(option);

              return NiyataPressable(
                haptic: NiyataHaptic.selection,
                onTap: () => onSelected(option),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? colors.accentSolid : colors.bgCanvas,
                    borderRadius: radii.small,
                    border: Border.fromBorderSide(
                      isSelected
                          ? BorderSide(color: colors.accentSolid)
                          : NiyataStrokes.subtleSide(colors),
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: familyOf(option),
                      fontVariations: AppTheme.weightVariations(
                        isVariableOf(option),
                        isSelected ? 600 : 400,
                      ),
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: isSelected
                          ? colors.accentOnSolid
                          : (locked ? colors.inkMuted : colors.inkSecondary),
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

  Widget _buildClockScaleCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final access = _featureAccessService.evaluate(PlusFeature.customClockScale);
    final isLocked = access.isDenied;
    final effectiveScale = isLocked
        ? AppPreferences.defaultClockScale
        : _prefs.clockScale;
    final percent = (effectiveScale * 100).round();
    final isDefault = percent == 100;
    final subtitle = switch (access.status) {
      FeatureAccessStatus.allowed => 'Scale clock digits (60%–150%)',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to customize clock scale (60%–150%)',
    };

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.md,
        spacing.md,
        spacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_size, color: colors.inkSecondary, size: 18),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked ? 'Clock Size (Plus)' : 'Clock Size',
                      style: typography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: typography.caption),
                  ],
                ),
              ),
              if (isLocked)
                NiyataButton(
                  label: 'Unlock',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.customClockScale),
                )
              else if (!isDefault)
                NiyataButton(
                  label: 'Reset',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: () => _update(
                    _prefs.copyWith(
                      clockScale: AppPreferences.defaultClockScale,
                    ),
                  ),
                ),
              Text(
                '$percent%',
                style: typography.monoSmall.copyWith(color: colors.inkPrimary),
              ),
            ],
          ),
          NiyataSlider(
            value: effectiveScale,
            min: AppPreferences.minClockScale,
            max: AppPreferences.maxClockScale,
            divisions: 18,
            onChanged: (value) {
              if (isLocked) {
                _showPlusLockPrompt(PlusFeature.customClockScale);
                return;
              }
              _update(_prefs.copyWith(clockScale: value));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDateFormatCard(BuildContext context) {
    final activeLocale = Localizations.maybeLocaleOf(context);
    final isLockedByPlus = _featureAccessService.requiresPlus(
      PlusFeature.additionalDateFormats,
    );
    final sampleDate = DateTime.now();

    return _buildChipSelectorCard<DateDisplayFormat>(
      context,
      icon: Icons.date_range_outlined,
      title: 'Date Format',
      subtitle: DateFormatter.format(
        sampleDate,
        _prefs.dateFormat,
        locale: activeLocale,
      ),
      options: DateDisplayFormat.values,
      selected: _prefs.dateFormat,
      labelOf: (f) => f.displayName,
      familyOf: (_) => _prefs.appFont.fontFamily,
      isVariableOf: (_) => _prefs.appFont.isVariable,
      isLockedOf: (f) => f.isPlusOnly && isLockedByPlus,
      onSelected: (format) {
        if (format.isPlusOnly && isLockedByPlus) {
          _showPlusLockPrompt(PlusFeature.additionalDateFormats);
          return;
        }
        _update(_prefs.copyWith(dateFormat: format));
      },
    );
  }

  Widget _buildAppearanceProfilesCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final access = _featureAccessService.evaluate(
      PlusFeature.savedClockProfiles,
    );
    final isLocked = access.isDenied;
    final subtitle = switch (access.status) {
      FeatureAccessStatus.allowed =>
        'Save and switch clock appearance configurations',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to save and apply appearance profiles',
    };

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bookmarks_outlined,
                color: colors.inkSecondary,
                size: 18,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked
                          ? 'Saved Appearance Profiles (Plus)'
                          : 'Saved Appearance Profiles',
                      style: typography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: typography.caption),
                  ],
                ),
              ),
              if (isLocked)
                NiyataButton(
                  label: 'Unlock',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.savedClockProfiles),
                )
              else
                NiyataButton(
                  label: 'Save',
                  icon: Icons.add,
                  variant: NiyataButtonVariant.secondary,
                  onPressed: () => _showAppearanceProfileDialog(),
                ),
            ],
          ),
          SizedBox(height: spacing.md),
          if (_appearanceProfiles.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.bgCanvas,
                borderRadius: radii.medium,
                border: NiyataStrokes.subtle(colors),
              ),
              child: Text(
                'No saved profiles yet. Tap Save to store your current clock appearance.',
                style: typography.caption,
              ),
            )
          else
            Column(
              children: _appearanceProfiles.map((profile) {
                final isSelected =
                    profile.id == _selectedAppearanceProfileId &&
                    profile.appearance.matchesPreferences(_prefs);
                return Padding(
                  padding: EdgeInsets.only(bottom: spacing.xs),
                  child: NiyataPressable(
                    haptic: NiyataHaptic.selection,
                    onTap: () => _applyAppearanceProfile(profile),
                    child: Container(
                      padding: EdgeInsets.all(spacing.sm),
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
                          Container(
                            width: 44,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors.bgSurface1,
                              borderRadius: radii.small,
                              border: NiyataStrokes.subtle(colors),
                            ),
                            child: Text(
                              '12:45',
                              style: TextStyle(
                                fontFamily:
                                    profile.appearance.clockFont.fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: colors.inkPrimary,
                              ),
                            ),
                          ),
                          SizedBox(width: spacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: typography.cardTitle,
                                      ),
                                    ),
                                    if (isSelected) ...[
                                      SizedBox(width: spacing.xs),
                                      const NiyataBadge(
                                        label: 'ACTIVE',
                                        tone: NiyataBadgeTone.solid,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  profile.appearance.summaryLabel(),
                                  style: typography.caption,
                                ),
                              ],
                            ),
                          ),
                          NiyataIconButton(
                            icon: Icons.sync,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Update profile with current appearance',
                            onPressed: () =>
                                _updateAppearanceProfileFromCurrent(profile),
                          ),
                          NiyataIconButton(
                            icon: Icons.edit_outlined,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Rename profile',
                            onPressed: () =>
                                _showAppearanceProfileDialog(renaming: profile),
                          ),
                          NiyataIconButton(
                            icon: Icons.delete_outline,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Delete profile',
                            onPressed: () =>
                                _confirmDeleteAppearanceProfile(profile),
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

  Widget _buildFocusPresetsCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final presetAccess = _featureAccessService.evaluate(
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
              Icon(
                Icons.bookmarks_outlined,
                color: colors.inkSecondary,
                size: 18,
              ),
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
                  icon: Icons.add,
                  variant: NiyataButtonVariant.secondary,
                  onPressed: () => _showPresetEditorDialog(),
                )
              else
                NiyataButton(
                  label: 'Unlock',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.savedFocusPresets),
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
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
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
                                Text(preset.name, style: typography.cardTitle),
                                const SizedBox(height: 2),
                                Text(
                                  '${preset.focusMinutes}m focus · ${preset.breakMinutes}m break',
                                  style: typography.monoSmall,
                                ),
                              ],
                            ),
                          ),
                          NiyataIconButton(
                            icon: Icons.edit_outlined,
                            iconSize: 16,
                            variant: NiyataIconButtonVariant.ghost,
                            tooltip: 'Edit preset',
                            onPressed: () =>
                                _showPresetEditorDialog(editing: preset),
                          ),
                          NiyataIconButton(
                            icon: Icons.delete_outline,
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

  Widget _buildStepper({
    required String label,
    required bool canDecrement,
    required bool canIncrement,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Builder(
      builder: (context) {
        final colors = NiyataColors.of(context);
        final typography = NiyataTypography.of(context);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            NiyataIconButton(
              icon: Icons.remove,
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
              icon: Icons.add,
              iconSize: 16,
              variant: NiyataIconButtonVariant.outlined,
              haptic: NiyataHaptic.selection,
              onPressed: canIncrement ? onIncrement : null,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final msAccess = _featureAccessService.evaluate(
      PlusFeature.millisecondsDisplay,
    );
    final msLocked = msAccess.isDenied;
    final msSubtitle = switch (msAccess.status) {
      FeatureAccessStatus.allowed => 'Display milliseconds alongside seconds',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to display milliseconds',
    };

    final wordmarkAccess = _featureAccessService.evaluate(
      PlusFeature.hideWordmark,
    );
    final wordmarkLocked = wordmarkAccess.isDenied;
    final wordmarkSubtitle = switch (wordmarkAccess.status) {
      FeatureAccessStatus.allowed =>
        'Show the NIYATA wordmark on the clock screen',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to hide the clock wordmark',
    };

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.all(spacing.lg),
        children: [
          _buildFontPreviewCard(context),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Typography & Layout'),
          _buildChipSelectorCard<ClockFont>(
            context,
            icon: Icons.text_fields,
            title: 'Clock Font',
            subtitle: 'Typography for clock & Pomodoro digits',
            options: ClockFont.values,
            selected: _prefs.clockFont,
            labelOf: (f) => f.displayName,
            familyOf: (f) => f.fontFamily,
            isVariableOf: (f) => f.isVariable,
            isLockedOf: (f) =>
                f.isPlusOnly &&
                _featureAccessService.requiresPlus(PlusFeature.customClockFont),
            onSelected: (font) {
              if (font.isPlusOnly &&
                  _featureAccessService.requiresPlus(
                    PlusFeature.customClockFont,
                  )) {
                _showPlusLockPrompt(PlusFeature.customClockFont);
                return;
              }
              _update(_prefs.copyWith(clockFont: font));
            },
          ),
          SizedBox(height: spacing.sm),
          _buildChipSelectorCard<AppFont>(
            context,
            icon: Icons.font_download_outlined,
            title: 'App Font',
            subtitle: 'Typography for settings, dialogs & onboarding',
            options: AppFont.values,
            selected: _prefs.appFont,
            labelOf: (f) => f.displayName,
            familyOf: (f) => f.fontFamily,
            isVariableOf: (f) => f.isVariable,
            onSelected: (font) {
              AppTheme.appFontNotifier.value = font;
              _update(_prefs.copyWith(appFont: font));
            },
          ),
          SizedBox(height: spacing.sm),
          _buildChipSelectorCard<ClockLayout>(
            context,
            icon: Icons.dashboard_outlined,
            title: 'Clock Layout',
            subtitle: 'Visual arrangement of clock digits',
            options: ClockLayout.values,
            selected: _prefs.clockLayout,
            labelOf: (l) => l.displayName,
            familyOf: (_) => _prefs.appFont.fontFamily,
            isVariableOf: (_) => _prefs.appFont.isVariable,
            isLockedOf: (l) =>
                l.isPlusOnly &&
                _featureAccessService.requiresPlus(
                  PlusFeature.additionalClockLayouts,
                ),
            onSelected: (layout) {
              if (layout.isPlusOnly &&
                  _featureAccessService.requiresPlus(
                    PlusFeature.additionalClockLayouts,
                  )) {
                _showPlusLockPrompt(PlusFeature.additionalClockLayouts);
                return;
              }
              _update(_prefs.copyWith(clockLayout: layout));
            },
          ),
          SizedBox(height: spacing.sm),
          _buildClockScaleCard(context),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Clock Display'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.access_time,
                title: 'Clock Format',
                subtitle: _formatLabel(_prefs.clockFormat),
                showChevron: true,
                onTap: _cycleClockFormat,
              ),
              NiyataListTile(
                icon: Icons.timelapse,
                title: 'Show Seconds',
                subtitle: 'Display seconds on the clock',
                trailing: NiyataSwitch(
                  value: _prefs.showSeconds,
                  onChanged: (value) => _update(
                    _prefs.copyWith(
                      showSeconds: value,
                      showMilliseconds: value ? _prefs.showMilliseconds : false,
                    ),
                  ),
                ),
              ),
              NiyataListTile(
                icon: Icons.speed,
                title: msLocked
                    ? 'Show Milliseconds (Plus)'
                    : 'Show Milliseconds',
                subtitle: msSubtitle,
                onTap: msLocked
                    ? () => _showPlusLockPrompt(PlusFeature.millisecondsDisplay)
                    : null,
                trailing: NiyataSwitch(
                  value: msLocked ? false : _prefs.showMilliseconds,
                  onChanged: msLocked
                      ? (_) =>
                            _showPlusLockPrompt(PlusFeature.millisecondsDisplay)
                      : (value) => _update(
                          _prefs.copyWith(
                            showMilliseconds: value,
                            showSeconds: value ? true : _prefs.showSeconds,
                          ),
                        ),
                ),
              ),
              NiyataListTile(
                icon: Icons.calendar_today_outlined,
                title: 'Show Date',
                subtitle: 'Display date in clock mode',
                trailing: NiyataSwitch(
                  value: _prefs.showDate,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(showDate: value)),
                ),
              ),
              NiyataListTile(
                icon: Icons.visibility_outlined,
                title: wordmarkLocked
                    ? 'NIYATA wordmark (Plus)'
                    : 'NIYATA wordmark',
                subtitle: wordmarkSubtitle,
                onTap: wordmarkLocked
                    ? () => _showPlusLockPrompt(PlusFeature.hideWordmark)
                    : null,
                trailing: NiyataSwitch(
                  value: wordmarkLocked ? true : _prefs.showWordmark,
                  onChanged: wordmarkLocked
                      ? (_) => _showPlusLockPrompt(PlusFeature.hideWordmark)
                      : (value) =>
                            _update(_prefs.copyWith(showWordmark: value)),
                ),
              ),
            ],
          ),
          if (_prefs.showDate) ...[
            SizedBox(height: spacing.sm),
            _buildDateFormatCard(context),
          ],
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Appearance Profiles'),
          _buildAppearanceProfilesCard(context),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Focus & Timer'),
          _buildFocusPresetsCard(context),
          SizedBox(height: spacing.sm),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.brightness_high_outlined,
                title: 'Keep Screen Awake',
                subtitle: 'Prevent display sleep while active',
                trailing: NiyataSwitch(
                  value: _prefs.keepScreenAwake,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(keepScreenAwake: value)),
                ),
              ),
              NiyataListTile(
                icon: Icons.timer_outlined,
                title: 'Focus Duration',
                subtitle: 'Applies to next focus session (5–120 min)',
                trailing: _buildStepper(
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
                icon: Icons.free_breakfast_outlined,
                title: 'Break Duration',
                subtitle: 'Applies to next break session (1–30 min)',
                trailing: _buildStepper(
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
                icon: Icons.volume_up_outlined,
                title: 'Completion Sound',
                subtitle: 'Play chime when timer finishes',
                trailing: NiyataSwitch(
                  value: _prefs.soundEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(soundEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: Icons.vibration,
                title: 'Completion Vibration',
                subtitle: 'Haptic feedback when timer finishes',
                trailing: NiyataSwitch(
                  value: _prefs.vibrationEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(vibrationEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: Icons.notifications_active_outlined,
                title: 'Timer Alerts',
                subtitle: 'Notify when focus or break completes in background',
                trailing: NiyataSwitch(
                  value: _prefs.notificationsEnabled,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(notificationsEnabled: value)),
                ),
              ),
              NiyataListTile(
                icon: Icons.timer_10_select_outlined,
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
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Account & Privacy'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.analytics_outlined,
                title: 'Anonymous Usage Metrics',
                subtitle:
                    'Share a random install ID, app version, and daily activity. No ads or tracking.',
                trailing: NiyataSwitch(
                  value: !_analyticsOptedOut,
                  onChanged: _toggleAnalytics,
                ),
              ),
              NiyataListTile(
                icon: Icons.workspace_premium_outlined,
                title: 'NIYATA Plus',
                subtitle: 'Optional features and entitlement status',
                showChevron: true,
                onTap: _openPlusOverview,
              ),
              NiyataListTile(
                icon: Icons.account_circle_outlined,
                title: 'Account',
                subtitle: 'Optional sign-in and Plus recovery',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          AccountScreen(authService: widget.authService),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetEditorDialog extends StatefulWidget {
  final FocusPreset? editing;
  final List<FocusPreset> existingPresets;
  final int initialFocusMinutes;
  final int initialBreakMinutes;
  final Widget Function({
    required String label,
    required bool canDecrement,
    required bool canIncrement,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  })
  buildStepper;

  const _PresetEditorDialog({
    required this.editing,
    required this.existingPresets,
    required this.initialFocusMinutes,
    required this.initialBreakMinutes,
    required this.buildStepper,
  });

  @override
  State<_PresetEditorDialog> createState() => _PresetEditorDialogState();
}

class _PresetEditorDialogState extends State<_PresetEditorDialog> {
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
              label: 'Preset name',
              hintText: 'e.g. Deep Work',
            ),
            SizedBox(height: spacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Focus', style: typography.bodySecondary),
                widget.buildStepper(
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
                widget.buildStepper(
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

class _AppearanceProfileNameDialog extends StatefulWidget {
  final List<ClockAppearanceProfile> existingProfiles;
  final ClockAppearanceProfile? renaming;
  final ClockAppearanceSnapshot currentAppearance;

  const _AppearanceProfileNameDialog({
    required this.existingProfiles,
    required this.currentAppearance,
    this.renaming,
  });

  @override
  State<_AppearanceProfileNameDialog> createState() =>
      _AppearanceProfileNameDialogState();
}

class _AppearanceProfileNameDialogState
    extends State<_AppearanceProfileNameDialog> {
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
            label: 'Profile name',
            hintText: 'e.g. Minimal, Editorial, Study',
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
