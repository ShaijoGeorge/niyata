import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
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
import '../widgets/settings_tile.dart';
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
    setState(() {
      _analyticsOptedOut = optedOut;
    });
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
    setState(() {
      _selectedAppearanceProfileId = profile.id;
    });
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
    final saved = await showDialog<ClockAppearanceProfile>(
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Delete profile?',
          style: TextStyle(color: AppTheme.primaryText),
        ),
        content: Text(
          'Remove "${profile.name}"? Your current clock appearance will not change.',
          style: const TextStyle(color: AppTheme.secondaryText, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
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

  Widget _buildAppearanceProfilesCard() {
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bookmarks_outlined,
                color: AppTheme.secondaryText,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked
                          ? 'Saved Appearance Profiles (Plus)'
                          : 'Saved Appearance Profiles',
                      style: const TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLocked)
                TextButton(
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.savedClockProfiles),
                  child: const Text('Unlock'),
                )
              else
                TextButton.icon(
                  onPressed: () => _showAppearanceProfileDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Save'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_appearanceProfiles.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.surfaceBorder),
              ),
              child: const Text(
                'No saved profiles yet. Tap Save to store your current clock appearance.',
                style: TextStyle(color: AppTheme.subtleText, fontSize: 12),
              ),
            )
          else
            Column(
              children: _appearanceProfiles.map((profile) {
                final isSelected =
                    profile.id == _selectedAppearanceProfileId &&
                    profile.appearance.matchesPreferences(_prefs);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryText
                          : AppTheme.surfaceBorder,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _applyAppearanceProfile(profile),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 18,
                            color: isSelected
                                ? AppTheme.primaryText
                                : AppTheme.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.name,
                                  style: TextStyle(
                                    color: AppTheme.primaryText,
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  profile.appearance.summaryLabel(),
                                  style: const TextStyle(
                                    color: AppTheme.subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _updateAppearanceProfileFromCurrent(profile),
                            icon: const Icon(Icons.sync, size: 18),
                            color: AppTheme.subtleText,
                            tooltip: 'Update profile with current appearance',
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _showAppearanceProfileDialog(renaming: profile),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            color: AppTheme.subtleText,
                            tooltip: 'Rename profile',
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _confirmDeleteAppearanceProfile(profile),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            color: AppTheme.subtleText,
                            tooltip: 'Delete profile',
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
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
    setState(() {
      _selectedPresetId = preset.id;
    });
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
    final saved = await showDialog<FocusPreset>(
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

    setState(() {
      _presets = updated;
    });

    if (_selectedPresetId == saved.id) {
      await _selectPreset(saved);
    }
  }

  Future<void> _confirmDeletePreset(FocusPreset preset) async {
    if (!_featureAccessService.canAccess(PlusFeature.savedFocusPresets)) {
      _showPlusLockPrompt(PlusFeature.savedFocusPresets);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Delete preset?',
          style: TextStyle(color: AppTheme.primaryText),
        ),
        content: Text(
          'Remove "${preset.name}" (${preset.focusMinutes}m / ${preset.breakMinutes}m)?',
          style: const TextStyle(color: AppTheme.secondaryText, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primaryText,
              foregroundColor: AppTheme.background,
            ),
            child: const Text('Delete'),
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

  Widget _buildFocusPresetsCard() {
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bookmarks_outlined,
                color: AppTheme.secondaryText,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked ? 'Focus Presets (Plus)' : 'Focus Presets',
                      style: const TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLocked)
                TextButton.icon(
                  onPressed: () => _showPresetEditorDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryText,
                    minimumSize: const Size(48, 40),
                  ),
                )
              else
                TextButton(
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.savedFocusPresets),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.subtleText,
                    minimumSize: const Size(48, 40),
                  ),
                  child: const Text('Unlock'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_presets.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'No saved presets yet. Tap New to save a focus and break pair.',
                style: TextStyle(
                  color: AppTheme.mutedText,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            )
          else
            Column(
              children: _presets.map((preset) {
                final isSelected = preset.id == _selectedPresetId;
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryText
                          : AppTheme.surfaceBorder,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _selectPreset(preset),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 18,
                            color: isSelected
                                ? AppTheme.primaryText
                                : AppTheme.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.name,
                                  style: TextStyle(
                                    color: AppTheme.primaryText,
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${preset.focusMinutes}m focus · ${preset.breakMinutes}m break',
                                  style: const TextStyle(
                                    color: AppTheme.subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _showPresetEditorDialog(editing: preset),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            color: AppTheme.subtleText,
                            tooltip: 'Edit preset',
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _confirmDeletePreset(preset),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            color: AppTheme.subtleText,
                            tooltip: 'Delete preset',
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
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

  Future<void> _toggleAnalytics(bool enabled) async {
    final optedOut = !enabled;
    setState(() {
      _analyticsOptedOut = optedOut;
    });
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

  Widget _buildFontPreviewCard() {
    final previewScale = _prefs.clockScale.clamp(0.60, 1.50);
    final clockStyle = AppTheme.displayTextStyle(clockFont: _prefs.clockFont)
        .copyWith(
          fontSize: 32 * previewScale,
          letterSpacing: _prefs.clockFont == ClockFont.digital7 ? 1.5 : 2.0,
        );
    final periodStyle = AppTheme.periodTextStyle(
      clockFont: _prefs.clockFont,
    ).copyWith(fontSize: 12 * previewScale, letterSpacing: 1.2);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LIVE PREVIEW',
            style: TextStyle(
              color: AppTheme.mutedText,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              fontFamily: _prefs.appFont.fontFamily,
              fontVariations: AppTheme.weightVariations(
                _prefs.appFont.isVariable,
                600,
              ),
              letterSpacing: 1.8,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: _buildPreviewContent(clockStyle, periodStyle),
                ),
              ),
              const SizedBox(width: 12),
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
                    style: TextStyle(
                      color: AppTheme.subtleText,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      fontFamily: _prefs.appFont.fontFamily,
                      fontVariations: AppTheme.weightVariations(
                        _prefs.appFont.isVariable,
                        500,
                      ),
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewContent(TextStyle clockStyle, TextStyle periodStyle) {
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
            Container(width: 1.5, height: 24, color: AppTheme.surfaceBorder),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('09', style: periodStyle),
                Text(
                  'PM',
                  style: periodStyle.copyWith(
                    fontSize: periodStyle.fontSize! * 0.75,
                    color: AppTheme.subtleText,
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
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.surfaceBorder),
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
                    color: AppTheme.secondaryText,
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

  Widget _buildFontSelectorCard<T>({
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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.secondaryText, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((option) {
              final isSelected = option == selected;
              final locked = isLockedOf?.call(option) ?? false;
              final label = locked
                  ? '${labelOf(option)} (Plus)'
                  : labelOf(option);
              return ChoiceChip(
                label: Text(
                  label,
                  style: TextStyle(
                    fontFamily: familyOf(option),
                    fontVariations: AppTheme.weightVariations(
                      isVariableOf(option),
                      isSelected ? 600 : 400,
                    ),
                    fontSize: 12,
                    color: isSelected
                        ? AppTheme.background
                        : (locked
                              ? AppTheme.mutedText
                              : AppTheme.secondaryText),
                  ),
                ),
                selected: isSelected,
                onSelected: (_) => onSelected(option),
                selectedColor: AppTheme.primaryText,
                backgroundColor: AppTheme.background,
                side: BorderSide(
                  color: isSelected
                      ? AppTheme.primaryText
                      : AppTheme.surfaceBorder,
                ),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFormatCard() {
    final activeLocale = Localizations.maybeLocaleOf(context);
    final isLockedByPlus = _featureAccessService.requiresPlus(
      PlusFeature.additionalDateFormats,
    );
    final sampleDate = DateTime.now();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.date_range_outlined,
                color: AppTheme.secondaryText,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Date Format',
                      style: TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormatter.format(
                        sampleDate,
                        _prefs.dateFormat,
                        locale: activeLocale,
                      ),
                      style: const TextStyle(
                        color: AppTheme.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DateDisplayFormat.values.map((format) {
              final isSelected = format == _prefs.dateFormat;
              final locked = format.isPlusOnly && isLockedByPlus;
              final label = locked
                  ? '${format.displayName} (Plus)'
                  : format.displayName;
              return ChoiceChip(
                label: Text(
                  label,
                  style: TextStyle(
                    fontFamily: _prefs.appFont.fontFamily,
                    fontSize: 12,
                    color: isSelected
                        ? AppTheme.background
                        : (locked
                              ? AppTheme.mutedText
                              : AppTheme.secondaryText),
                  ),
                ),
                selected: isSelected,
                onSelected: (_) {
                  if (locked) {
                    _showPlusLockPrompt(PlusFeature.additionalDateFormats);
                    return;
                  }
                  _update(_prefs.copyWith(dateFormat: format));
                },
                selectedColor: AppTheme.primaryText,
                backgroundColor: AppTheme.background,
                side: BorderSide(
                  color: isSelected
                      ? AppTheme.primaryText
                      : AppTheme.surfaceBorder,
                ),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildWordmarkTile() {
    final access = _featureAccessService.evaluate(PlusFeature.hideWordmark);
    final isLocked = access.isDenied;
    final subtitle = switch (access.status) {
      FeatureAccessStatus.allowed =>
        'Show the NIYATA wordmark on the clock screen',
      FeatureAccessStatus.loading => 'Checking Plus access...',
      FeatureAccessStatus.unavailable => 'Plus verification unavailable',
      FeatureAccessStatus.requiresPlus =>
        'Upgrade to Plus to hide the clock wordmark',
    };

    return SettingsTile(
      icon: Icons.visibility_outlined,
      title: isLocked ? 'NIYATA wordmark (Plus)' : 'NIYATA wordmark',
      subtitle: subtitle,
      onTap: isLocked
          ? () => _showPlusLockPrompt(PlusFeature.hideWordmark)
          : null,
      trailing: Switch(
        value: isLocked ? true : _prefs.showWordmark,
        onChanged: isLocked
            ? (_) => _showPlusLockPrompt(PlusFeature.hideWordmark)
            : (value) => _update(_prefs.copyWith(showWordmark: value)),
      ),
    );
  }

  Widget _buildClockLayoutCard() {
    final isLockedByPlus = _featureAccessService.requiresPlus(
      PlusFeature.additionalClockLayouts,
    );
    return _buildFontSelectorCard<ClockLayout>(
      icon: Icons.dashboard_outlined,
      title: 'Clock Layout',
      subtitle: 'Visual arrangement of clock digits',
      options: ClockLayout.values,
      selected: _prefs.clockLayout,
      labelOf: (l) => l.displayName,
      familyOf: (_) => _prefs.appFont.fontFamily,
      isVariableOf: (_) => _prefs.appFont.isVariable,
      isLockedOf: (l) => l.isPlusOnly && isLockedByPlus,
      onSelected: (layout) {
        if (layout.isPlusOnly && isLockedByPlus) {
          _showPlusLockPrompt(PlusFeature.additionalClockLayouts);
          return;
        }
        _update(_prefs.copyWith(clockLayout: layout));
      },
    );
  }

  Widget _buildClockScaleCard() {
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.format_size,
                color: AppTheme.secondaryText,
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLocked ? 'Clock Size (Plus)' : 'Clock Size',
                      style: const TextStyle(
                        color: AppTheme.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLocked)
                TextButton(
                  onPressed: () =>
                      _showPlusLockPrompt(PlusFeature.customClockScale),
                  child: const Text('Unlock'),
                )
              else if (!isDefault)
                TextButton(
                  onPressed: () => _update(
                    _prefs.copyWith(
                      clockScale: AppPreferences.defaultClockScale,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.subtleText,
                    minimumSize: const Size(48, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Reset', style: TextStyle(fontSize: 12)),
                ),
              Text(
                '$percent%',
                style: const TextStyle(
                  color: AppTheme.primaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Slider(
            value: effectiveScale,
            min: AppPreferences.minClockScale,
            max: AppPreferences.maxClockScale,
            divisions: 18,
            activeColor: AppTheme.primaryText,
            inactiveColor: AppTheme.surfaceBorder,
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

  Widget _buildStepper({
    required String label,
    required bool canDecrement,
    required bool canIncrement,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: canDecrement ? onDecrement : null,
          icon: const Icon(Icons.remove_circle_outline, size: 22),
          color: AppTheme.secondaryText,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
        SizedBox(
          width: 56,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.primaryText,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        IconButton(
          onPressed: canIncrement ? onIncrement : null,
          icon: const Icon(Icons.add_circle_outline, size: 22),
          color: AppTheme.secondaryText,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.primaryText,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildFontPreviewCard(),
          _buildFontSelectorCard<ClockFont>(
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
          _buildFontSelectorCard<AppFont>(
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
          _buildClockLayoutCard(),
          _buildClockScaleCard(),
          SettingsTile(
            icon: Icons.access_time,
            title: 'Clock Format',
            subtitle: _formatLabel(_prefs.clockFormat),
            trailing: const Icon(
              Icons.chevron_right,
              color: AppTheme.mutedText,
            ),
            onTap: _cycleClockFormat,
          ),
          SettingsTile(
            icon: Icons.timelapse,
            title: 'Show Seconds',
            subtitle: 'Display seconds on the clock',
            trailing: Switch(
              value: _prefs.showSeconds,
              onChanged: (value) => _update(
                _prefs.copyWith(
                  showSeconds: value,
                  showMilliseconds: value ? _prefs.showMilliseconds : false,
                ),
              ),
            ),
          ),
          Builder(
            builder: (_) {
              final msAccess = _featureAccessService.evaluate(
                PlusFeature.millisecondsDisplay,
              );
              final msLocked = msAccess.isDenied;
              final msSubtitle = switch (msAccess.status) {
                FeatureAccessStatus.allowed =>
                  'Display milliseconds alongside seconds',
                FeatureAccessStatus.loading => 'Checking Plus access...',
                FeatureAccessStatus.unavailable =>
                  'Plus verification unavailable',
                FeatureAccessStatus.requiresPlus =>
                  'Upgrade to Plus to display milliseconds',
              };
              return SettingsTile(
                icon: Icons.speed,
                title: msLocked
                    ? 'Show Milliseconds (Plus)'
                    : 'Show Milliseconds',
                subtitle: msSubtitle,
                onTap: msLocked
                    ? () => _showPlusLockPrompt(PlusFeature.millisecondsDisplay)
                    : null,
                trailing: Switch(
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
              );
            },
          ),
          SettingsTile(
            icon: Icons.calendar_today_outlined,
            title: 'Show Date',
            subtitle: 'Display date in clock mode',
            trailing: Switch(
              value: _prefs.showDate,
              onChanged: (value) => _update(_prefs.copyWith(showDate: value)),
            ),
          ),
          if (_prefs.showDate) _buildDateFormatCard(),
          _buildWordmarkTile(),
          _buildAppearanceProfilesCard(),
          SettingsTile(
            icon: Icons.brightness_high_outlined,
            title: 'Keep Screen Awake',
            subtitle: 'Prevent display sleep while active',
            trailing: Switch(
              value: _prefs.keepScreenAwake,
              onChanged: (value) =>
                  _update(_prefs.copyWith(keepScreenAwake: value)),
            ),
          ),
          _buildFocusPresetsCard(),
          SettingsTile(
            icon: Icons.timer_outlined,
            title: 'Focus Duration',
            subtitle: 'Applies to next focus session (5–120 min)',
            trailing: _buildStepper(
              label: '${_prefs.focusDurationMinutes} min',
              canDecrement:
                  _prefs.focusDurationMinutes > AppPreferences.minFocusMinutes,
              canIncrement:
                  _prefs.focusDurationMinutes < AppPreferences.maxFocusMinutes,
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
          SettingsTile(
            icon: Icons.free_breakfast_outlined,
            title: 'Break Duration',
            subtitle: 'Applies to next break session (1–30 min)',
            trailing: _buildStepper(
              label: '${_prefs.breakDurationMinutes} min',
              canDecrement:
                  _prefs.breakDurationMinutes > AppPreferences.minBreakMinutes,
              canIncrement:
                  _prefs.breakDurationMinutes < AppPreferences.maxBreakMinutes,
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
          SettingsTile(
            icon: Icons.volume_up_outlined,
            title: 'Completion Sound',
            subtitle: 'Play chime when timer finishes',
            trailing: Switch(
              value: _prefs.soundEnabled,
              onChanged: (value) =>
                  _update(_prefs.copyWith(soundEnabled: value)),
            ),
          ),
          SettingsTile(
            icon: Icons.vibration,
            title: 'Completion Vibration',
            subtitle: 'Haptic feedback when timer finishes',
            trailing: Switch(
              value: _prefs.vibrationEnabled,
              onChanged: (value) =>
                  _update(_prefs.copyWith(vibrationEnabled: value)),
            ),
          ),
          SettingsTile(
            icon: Icons.notifications_active_outlined,
            title: 'Timer Alerts',
            subtitle: 'Notify when focus or break completes in background',
            trailing: Switch(
              value: _prefs.notificationsEnabled,
              onChanged: (value) =>
                  _update(_prefs.copyWith(notificationsEnabled: value)),
            ),
          ),
          SettingsTile(
            icon: Icons.timer_10_select_outlined,
            title: 'Ongoing Countdown',
            subtitle: 'Show live timer countdown in notification shade',
            trailing: Switch(
              value: _prefs.ongoingNotificationEnabled,
              onChanged: (value) =>
                  _update(_prefs.copyWith(ongoingNotificationEnabled: value)),
            ),
          ),
          SettingsTile(
            icon: Icons.analytics_outlined,
            title: 'Anonymous Usage Metrics',
            subtitle:
                'Share a random install ID, app version, and daily activity. No ads or tracking.',
            trailing: Switch(
              value: !_analyticsOptedOut,
              onChanged: _toggleAnalytics,
            ),
          ),
          SettingsTile(
            icon: Icons.workspace_premium_outlined,
            title: 'NIYATA Plus',
            subtitle: 'Optional features and entitlement status',
            trailing: const Icon(
              Icons.chevron_right,
              color: AppTheme.mutedText,
            ),
            onTap: _openPlusOverview,
          ),
          SettingsTile(
            icon: Icons.account_circle_outlined,
            title: 'Account',
            subtitle: 'Optional sign-in and Plus recovery',
            trailing: const Icon(
              Icons.chevron_right,
              color: AppTheme.mutedText,
            ),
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
      setState(() {
        _errorText = validationError;
      });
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
    final isCreating = widget.editing == null;

    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(
        isCreating ? 'New Focus Preset' : 'Edit Focus Preset',
        style: const TextStyle(color: AppTheme.primaryText),
      ),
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
                  return ActionChip(
                    label: Text(
                      '${s.$1} (${s.$2}/${s.$3})',
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                    backgroundColor: AppTheme.background,
                    side: const BorderSide(color: AppTheme.surfaceBorder),
                    onPressed: () {
                      setState(() {
                        _nameController.text = s.$1;
                        _focusMinutes = s.$2;
                        _breakMinutes = s.$3;
                        _errorText = null;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _nameController,
              autofocus: isCreating,
              style: const TextStyle(color: AppTheme.primaryText),
              decoration: InputDecoration(
                labelText: 'Preset name',
                hintText: 'e.g. Deep Work',
                labelStyle: const TextStyle(color: AppTheme.subtleText),
                hintStyle: const TextStyle(color: AppTheme.mutedText),
                filled: true,
                fillColor: AppTheme.background,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.surfaceBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.primaryText),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Focus',
                  style: TextStyle(color: AppTheme.secondaryText, fontSize: 14),
                ),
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
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Break',
                  style: TextStyle(color: AppTheme.secondaryText, fontSize: 14),
                ),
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
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryText,
            foregroundColor: AppTheme.background,
          ),
          child: const Text('Save'),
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
      setState(() {
        _errorText = nameError;
      });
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
      setState(() {
        _errorText = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRenaming = widget.renaming != null;
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: Text(
        isRenaming ? 'Rename Appearance Profile' : 'Save Appearance Profile',
        style: const TextStyle(color: AppTheme.primaryText, fontSize: 17),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            style: const TextStyle(color: AppTheme.primaryText),
            decoration: const InputDecoration(
              labelText: 'Profile name',
              hintText: 'e.g. Minimal, Editorial, Study',
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 10),
          Text(
            (widget.renaming?.appearance ?? widget.currentAppearance)
                .summaryLabel(),
            style: const TextStyle(color: AppTheme.subtleText, fontSize: 12),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryText,
            foregroundColor: AppTheme.background,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
