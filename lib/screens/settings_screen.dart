import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../models/app_preferences.dart';
import '../models/clock_appearance_profile.dart';
import '../models/focus_preset.dart';
import '../models/timer_state.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/measurement_service.dart';
import '../services/plus_entitlement_service.dart';
import '../services/preferences_service.dart';
import 'account_screen.dart';
import 'settings/about_privacy_settings_screen.dart';
import 'settings/clock_appearance_settings_screen.dart';
import 'settings/display_behavior_settings_screen.dart';
import 'settings/focus_settings_screen.dart';
import 'settings/settings_shared.dart';

/// Hub-and-spoke settings screen for clock, display, focus, and account controls.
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
    _featureAccessService.addListener(_onStateChanged);
    widget.authService?.addListener(_onStateChanged);
    _loadSummaries();
  }

  void _onStateChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    widget.authService?.removeListener(_onStateChanged);
    _featureAccessService.removeListener(_onStateChanged);
    _ownedFeatureAccessService?.dispose();
    _ownedEntitlementService?.dispose();
    super.dispose();
  }

  Future<void> _loadSummaries() async {
    final optedOut = await _measurementService.isOptedOut();
    final presets = await _preferencesService.loadFocusPresets();
    final selectedPresetId = await _preferencesService
        .loadSelectedFocusPresetId();
    final profiles = await _preferencesService.loadClockAppearanceProfiles();
    final selectedProfileId = await _preferencesService
        .loadSelectedClockAppearanceProfileId();
    if (!mounted) return;

    final hasPreset =
        selectedPresetId != null &&
        presets.any((p) => p.id == selectedPresetId);
    final selectedProfile = selectedProfileId == null
        ? null
        : profiles.where((p) => p.id == selectedProfileId).firstOrNull;
    final profileMatches =
        selectedProfile != null &&
        selectedProfile.appearance.matchesPreferences(_prefs);

    setState(() {
      _analyticsOptedOut = optedOut;
      _presets = presets;
      _selectedPresetId = hasPreset ? selectedPresetId : null;
      _appearanceProfiles = profiles;
      _selectedAppearanceProfileId = profileMatches ? selectedProfileId : null;
    });
  }

  void _update(AppPreferences next) {
    setState(() => _prefs = next);
    widget.onPreferencesChanged?.call(next);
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

  String _appearanceSummary() {
    if (_selectedAppearanceProfileId != null) {
      final profile = _appearanceProfiles
          .where((p) => p.id == _selectedAppearanceProfileId)
          .firstOrNull;
      if (profile != null && profile.appearance.matchesPreferences(_prefs)) {
        return profile.name.toUpperCase();
      }
    }
    return '${_prefs.clockFont.displayName.toUpperCase()} · ${_prefs.clockLayout.displayName.toUpperCase()}';
  }

  String _displaySummary() {
    final sec = _prefs.showSeconds ? 'SEC ON' : 'SEC OFF';
    return _prefs.showDate ? '$sec · DATE' : sec;
  }

  String _focusSummary() {
    if (_selectedPresetId != null) {
      final preset = _presets
          .where((p) => p.id == _selectedPresetId)
          .firstOrNull;
      if (preset != null &&
          preset.focusMinutes == _prefs.focusDurationMinutes &&
          preset.breakMinutes == _prefs.breakDurationMinutes) {
        return '${preset.name.toUpperCase()} · ${preset.focusMinutes}/${preset.breakMinutes}M';
      }
    }
    final focus = _prefs.focusDurationMinutes.toString().padLeft(2, '0');
    final brk = _prefs.breakDurationMinutes.toString().padLeft(2, '0');
    return '$focus / $brk MIN';
  }

  Future<void> _pushSubScreen(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (!mounted) return;
    await _loadSummaries();
  }

  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountScreen(
          authService: widget.authService,
          isPlusActive: _featureAccessService.entitlementService.isPlusActive,
        ),
      ),
    );
  }

  Widget _buildAccountBanner(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final user = widget.authService?.currentUser;
    final isPlus = _featureAccessService.entitlementService.isPlusActive;
    final title = user != null
        ? (user.displayName?.trim().isNotEmpty == true
              ? user.displayName!
              : (user.email ?? 'Signed in'))
        : 'Guest Mode';
    final subtitle = user != null
        ? (user.email ?? 'Account linked')
        : 'Sign in optionally for Plus recovery';

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      onTap: _openAccount,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.bgSurface2,
              border: NiyataStrokes.strong(colors),
            ),
            child: Icon(
              user != null ? Icons.person : Icons.person_outline,
              size: 18,
              color: colors.inkPrimary,
            ),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.cardTitle,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.caption,
                ),
              ],
            ),
          ),
          SizedBox(width: spacing.xs),
          NiyataBadge(
            label: isPlus ? 'PLUS' : 'FREE',
            tone: isPlus ? NiyataBadgeTone.solid : NiyataBadgeTone.outlined,
          ),
          SizedBox(width: spacing.xxs),
          Icon(Icons.chevron_right, size: 18, color: colors.inkMuted),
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
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.all(spacing.lg),
        children: [
          _buildAccountBanner(context),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Quick Controls'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.access_time,
                title: 'Clock Format',
                subtitle: formatClockFormatLabel(_prefs.clockFormat),
                trailingValue: shortClockFormatBadge(_prefs.clockFormat),
                showChevron: true,
                onTap: _cycleClockFormat,
              ),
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
            ],
          ),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Configuration'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.text_fields,
                title: 'Clock Appearance',
                subtitle: 'Fonts, layout, scale, and profiles',
                trailingValue: _appearanceSummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  ClockAppearanceSettingsScreen(
                    initialPreferences: _prefs,
                    onPreferencesChanged: _update,
                    featureAccessService: _featureAccessService,
                    preferencesService: _preferencesService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: Icons.tune,
                title: 'Display & Behavior',
                subtitle: 'Seconds, milliseconds, date, and wordmark',
                trailingValue: _displaySummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  DisplayBehaviorSettingsScreen(
                    initialPreferences: _prefs,
                    onPreferencesChanged: _update,
                    featureAccessService: _featureAccessService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: Icons.timer_outlined,
                title: 'Focus & Timer',
                subtitle: 'Durations, presets, audio, and alerts',
                trailingValue: _focusSummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  FocusSettingsScreen(
                    initialPreferences: _prefs,
                    onPreferencesChanged: _update,
                    onPresetSelected: widget.onPresetSelected,
                    featureAccessService: _featureAccessService,
                    preferencesService: _preferencesService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: Icons.shield_outlined,
                title: 'Privacy & Account',
                subtitle: 'Usage metrics, Plus, and identity',
                trailingValue: _analyticsOptedOut
                    ? 'METRICS OFF'
                    : 'METRICS ON',
                showChevron: true,
                onTap: () => _pushSubScreen(
                  AboutPrivacySettingsScreen(
                    measurementService: _measurementService,
                    featureAccessService: _featureAccessService,
                    authService: widget.authService,
                    initialAnalyticsOptedOut: _analyticsOptedOut,
                    onAnalyticsOptOutChanged: (v) =>
                        setState(() => _analyticsOptedOut = v),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Account & Plus'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: Icons.workspace_premium_outlined,
                title: 'NIYATA Plus',
                subtitle: 'Optional features and entitlement status',
                showChevron: true,
                onTap: () => openPlusOverviewScreen(
                  context,
                  authService: widget.authService,
                  featureAccessService: _featureAccessService,
                ),
              ),
              NiyataListTile(
                icon: Icons.account_circle_outlined,
                title: 'Account',
                subtitle: 'Optional sign-in and Plus recovery',
                showChevron: true,
                onTap: _openAccount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
