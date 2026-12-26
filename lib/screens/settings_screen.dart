import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

import '../design_system/design_system.dart';
import '../models/app_preferences.dart';
import '../models/clock_appearance_profile.dart';
import '../models/focus_preset.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/feedback_attachment_picker.dart';
import '../services/feedback_service.dart';
import '../services/measurement_service.dart';
import '../services/plus_entitlement_service.dart';
import '../services/preferences_service.dart';
import '../services/share_service.dart';
import 'account_screen.dart';
import 'feedback/feedback_hub_screen.dart';
import 'settings/about_privacy_settings_screen.dart';
import 'settings/clock_appearance_settings_screen.dart';
import 'settings/display_behavior_settings_screen.dart';
import 'settings/focus_settings_screen.dart';
import 'settings/our_story_screen.dart';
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
  final FeedbackService? feedbackService;
  final FeedbackAttachmentPicker? feedbackAttachmentPicker;

  const SettingsScreen({
    super.key,
    this.initialPreferences = const AppPreferences(),
    this.onPreferencesChanged,
    this.onPresetSelected,
    this.authService,
    this.measurementService,
    this.featureAccessService,
    this.preferencesService,
    this.feedbackService,
    this.feedbackAttachmentPicker,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppPreferences _prefs;
  late AppPreferences _lastSavedPrefs;
  late final ValueNotifier<AppPreferences> _prefsNotifier;
  int _saveGeneration = 0;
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
    _lastSavedPrefs = widget.initialPreferences;
    _prefsNotifier = ValueNotifier<AppPreferences>(_prefs);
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
    _prefsNotifier.dispose();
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
    _prefsNotifier.value = next;
    if (widget.preferencesService == null) {
      _lastSavedPrefs = next;
      widget.onPreferencesChanged?.call(next);
      return;
    }

    final generation = ++_saveGeneration;
    unawaited(
      _preferencesService.savePreferences(next).then((saved) async {
        if (!mounted || generation != _saveGeneration) return;
        if (saved) {
          _lastSavedPrefs = next;
          widget.onPreferencesChanged?.call(next);
          return;
        }
        AppTheme.appFontNotifier.value = _lastSavedPrefs.appFont;
        setState(() => _prefs = _lastSavedPrefs);
        _prefsNotifier.value = _lastSavedPrefs;
        widget.onPreferencesChanged?.call(_lastSavedPrefs);
        await showSettingsStorageErrorDialog(
          context,
          title: 'Could not save setting',
          message:
              'Your preference could not be saved to device storage. Please try again.',
        );
      }),
    );
  }

  void _openClockFormatSheet() {
    unawaited(
      showClockFormatSheet(
        context: context,
        initialPreferences: _prefs,
        preferencesListenable: _prefsNotifier,
        onPreferencesChanged: _update,
        featureAccessService: _featureAccessService,
        authService: widget.authService,
      ),
    );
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
    final precision = _prefs.showMilliseconds
        ? 'MS ON'
        : (_prefs.showSeconds ? 'SEC ON' : 'SEC OFF');
    return _prefs.showDate ? '$precision · DATE' : precision;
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
          entitlementService: _featureAccessService.entitlementService,
          isPlusActive: _featureAccessService.entitlementService.isPlusActive,
        ),
      ),
    );
  }

  void _openFeedbackHub() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FeedbackHubScreen(
          feedbackService: widget.feedbackService,
          attachmentPicker: widget.feedbackAttachmentPicker,
        ),
      ),
    );
  }

  Widget _buildAccountBanner(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final user = widget.authService?.currentUser;
    final isPlus = _featureAccessService.entitlementService.isPlusActive;

    const heroBg = Color(0xFFF0F0EE);
    const heroInk = Color(0xFF000000);
    const heroInkMuted = Color(0xB3000000);
    const heroHairline = Color(0x1F000000);

    final badgeLabel = user == null ? 'SIGN IN' : (isPlus ? 'PLUS' : 'FREE');
    final title = user != null
        ? (user.displayName?.trim().isNotEmpty == true
              ? user.displayName!
              : (user.email ?? 'Signed in'))
        : 'Sign in to Niyata';
    final subtitle = user != null
        ? (user.email ?? 'Account linked')
        : 'Link account & recover Plus';

    String initials = 'N';
    if (user != null) {
      final source = (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : (user.email ?? user.id).trim();
      final parts = source
          .split(RegExp(r'[\s@._-]+'))
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        initials = '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      } else if (source.isNotEmpty) {
        initials = source[0].toUpperCase();
      }
    }

    return NiyataCard(
      tone: NiyataCardTone.inverted,
      borderRadius: radii.dialog,
      padding: EdgeInsets.all(spacing.md),
      onTap: _openAccount,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: heroInk,
                  borderRadius: radii.small,
                ),
                child: Text(
                  'NIYATA ACCOUNT',
                  style: typography.monoBadge.copyWith(
                    fontSize: 10,
                    color: heroBg,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: radii.small,
                  border: Border.all(color: heroHairline),
                ),
                child: Text(
                  badgeLabel,
                  style: typography.monoBadge.copyWith(
                    fontSize: 10,
                    color: heroInk,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: heroInk, width: 1.0),
                ),
                child: user == null
                    ? const Icon(NiyataIcons.user, size: 18, color: heroInk)
                    : Text(
                        initials,
                        style: typography.monoSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: heroInk,
                        ),
                      ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.cardTitle.copyWith(color: heroInk),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.caption.copyWith(color: heroInkMuted),
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.xs),
              const Icon(NiyataIcons.chevronRight, size: 18, color: heroInk),
            ],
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
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          _buildAccountBanner(context),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Quick Controls'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.clock,
                title: 'Clock Format',
                subtitle: formatClockFormatLabel(_prefs.clockFormat),
                trailingValue: shortClockFormatBadge(
                  _prefs.clockFormat,
                  showSeconds: _prefs.showSeconds,
                  showMilliseconds: _prefs.showMilliseconds,
                ),
                showChevron: true,
                onTap: _openClockFormatSheet,
              ),
              NiyataListTile(
                icon: NiyataIcons.sun,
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
                icon: NiyataIcons.textFont,
                title: 'Clock Appearance',
                subtitle: 'Fonts, layout, scale, and profiles',
                trailingValue: _appearanceSummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  ClockAppearanceSettingsScreen(
                    initialPreferences: _prefs,
                    preferencesListenable: _prefsNotifier,
                    onPreferencesChanged: _update,
                    featureAccessService: _featureAccessService,
                    preferencesService: _preferencesService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.tune,
                title: 'Display & Behavior',
                subtitle: 'Seconds, milliseconds, date, and wordmark',
                trailingValue: _displaySummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  DisplayBehaviorSettingsScreen(
                    initialPreferences: _prefs,
                    preferencesListenable: _prefsNotifier,
                    onPreferencesChanged: _update,
                    featureAccessService: _featureAccessService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.timer,
                title: 'Focus & Timer',
                subtitle: 'Durations, presets, audio, and alerts',
                trailingValue: _focusSummary(),
                showChevron: true,
                onTap: () => _pushSubScreen(
                  FocusSettingsScreen(
                    initialPreferences: _prefs,
                    preferencesListenable: _prefsNotifier,
                    onPreferencesChanged: _update,
                    onPresetSelected: widget.onPresetSelected,
                    featureAccessService: _featureAccessService,
                    preferencesService: _preferencesService,
                    authService: widget.authService,
                  ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.shield,
                title: 'Privacy & Account',
                subtitle: 'Privacy, Plus, and account',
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

          const SectionHeader(title: 'About'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.info,
                title: 'Our Story',
                subtitle: 'Why Niyata exists and the story behind it',
                showChevron: true,
                onTap: () => _pushSubScreen(const OurStoryScreen()),
              ),
              Builder(
                builder: (tileContext) => NiyataListTile(
                  icon: NiyataIcons.share,
                  title: 'Share Niyata',
                  subtitle: 'Invite a friend to quiet the noise',
                  onTap: () => unawaited(
                    ShareService.shareNiyata(
                      sharePositionOrigin: ShareService.shareOriginFromContext(
                        tileContext,
                      ),
                    ),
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
                icon: NiyataIcons.premium,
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
                icon: NiyataIcons.userCircle,
                title: 'Account',
                subtitle: 'Optional sign-in and Plus recovery',
                showChevron: true,
                onTap: _openAccount,
              ),
            ],
          ),
          SizedBox(height: spacing.xl),

          const SectionHeader(title: 'Help & Support'),
          NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.feedback,
                title: 'Feedback',
                subtitle: 'Share thoughts, report issues, or suggest ideas',
                showChevron: true,
                onTap: _openFeedbackHub,
              ),
            ],
          ),
          SizedBox(height: spacing.xxl),
          Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: spacing.sm),
              child: Text(
                'Niyata v${MeasurementService.defaultAppVersion}',
                style: NiyataTypography.of(
                  context,
                ).caption.copyWith(color: colors.inkMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
