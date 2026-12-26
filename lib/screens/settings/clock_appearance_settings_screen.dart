import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../design_system/design_system.dart';
import '../../models/app_preferences.dart';
import '../../models/clock_appearance_profile.dart';
import '../../models/timer_state.dart';
import '../../services/auth_service.dart';
import '../../services/feature_access_service.dart';
import '../../services/preferences_service.dart';
import '../clock_screen.dart';
import 'settings_shared.dart';

/// Sub-screen for Clock Font, App Font, Clock Layout, Clock Size, and Saved Appearance Profiles.
class ClockAppearanceSettingsScreen extends StatefulWidget {
  final AppPreferences initialPreferences;
  final ValueListenable<AppPreferences>? preferencesListenable;
  final ValueChanged<AppPreferences> onPreferencesChanged;
  final FeatureAccessService featureAccessService;
  final PreferencesService preferencesService;
  final AuthService? authService;

  const ClockAppearanceSettingsScreen({
    super.key,
    required this.initialPreferences,
    this.preferencesListenable,
    required this.onPreferencesChanged,
    required this.featureAccessService,
    required this.preferencesService,
    this.authService,
  });

  @override
  State<ClockAppearanceSettingsScreen> createState() =>
      _ClockAppearanceSettingsScreenState();
}

class _ClockAppearanceSettingsScreenState
    extends State<ClockAppearanceSettingsScreen> {
  late AppPreferences _prefs;
  List<ClockAppearanceProfile> _appearanceProfiles = const [];
  String? _selectedAppearanceProfileId;

  @override
  void initState() {
    super.initState();
    _prefs = widget.preferencesListenable?.value ?? widget.initialPreferences;
    widget.preferencesListenable?.addListener(_onConfirmedPreferencesChanged);
    widget.featureAccessService.addListener(_onAccessChanged);
    _loadAppearanceProfiles();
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
    if (!mounted || next == null) return;
    if (AppTheme.appFontNotifier.value != next.appFont) {
      AppTheme.appFontNotifier.value = next.appFont;
    }
    if (next == _prefs) return;
    final matchedProfile = _appearanceProfiles
        .where((p) => p.appearance.matchesPreferences(next))
        .firstOrNull;
    setState(() {
      _prefs = next;
      if (_selectedAppearanceProfileId != null) {
        final selected = _appearanceProfiles
            .where((p) => p.id == _selectedAppearanceProfileId)
            .firstOrNull;
        if (selected == null || !selected.appearance.matchesPreferences(next)) {
          _selectedAppearanceProfileId = matchedProfile?.id;
        }
      }
    });
  }

  void _onAccessChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadAppearanceProfiles() async {
    final profiles = await widget.preferencesService
        .loadClockAppearanceProfiles();
    final selectedId = await widget.preferencesService
        .loadSelectedClockAppearanceProfileId();
    if (!mounted) return;

    final selected = selectedId == null
        ? null
        : profiles.where((p) => p.id == selectedId).firstOrNull;
    if (selectedId != null && selected == null) {
      unawaited(
        widget.preferencesService.saveSelectedClockAppearanceProfileId(null),
      );
    }

    final isExactMatch =
        selected != null && selected.appearance.matchesPreferences(_prefs);

    setState(() {
      _appearanceProfiles = profiles;
      _selectedAppearanceProfileId = isExactMatch ? selectedId : null;
    });
  }

  void _update(AppPreferences next) {
    String? nextSelectedProfileId = _selectedAppearanceProfileId;
    if (nextSelectedProfileId != null) {
      final selectedProfile = _appearanceProfiles
          .where((p) => p.id == nextSelectedProfileId)
          .firstOrNull;
      if (selectedProfile == null ||
          !selectedProfile.appearance.matchesPreferences(next)) {
        nextSelectedProfileId = null;
        unawaited(
          widget.preferencesService.saveSelectedClockAppearanceProfileId(null),
        );
      }
    }
    setState(() {
      _prefs = next;
      _selectedAppearanceProfileId = nextSelectedProfileId;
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

  Future<void> _applyAppearanceProfile(ClockAppearanceProfile profile) async {
    if (!widget.featureAccessService.canAccess(
      PlusFeature.savedClockProfiles,
    )) {
      _showLock(PlusFeature.savedClockProfiles);
      return;
    }
    final savedSelection = await widget.preferencesService
        .saveSelectedClockAppearanceProfileId(profile.id);
    if (!mounted) return;
    if (!savedSelection) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not select profile',
        message:
            'Your appearance profile selection could not be saved to device storage. Please try again.',
      );
      return;
    }
    final next = profile.appearance.applyTo(_prefs);
    setState(() => _selectedAppearanceProfileId = profile.id);
    _update(next);
  }

  Future<void> _updateAppearanceProfileFromCurrent(
    ClockAppearanceProfile profile,
  ) async {
    if (!widget.featureAccessService.canAccess(
      PlusFeature.savedClockProfiles,
    )) {
      _showLock(PlusFeature.savedClockProfiles);
      return;
    }
    final updated = profile.copyWith(
      appearance: ClockAppearanceSnapshot.fromPreferences(_prefs),
    );
    final persisted = await widget.preferencesService
        .saveClockAppearanceProfile(updated);
    if (!mounted) return;
    if (!persisted) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not update profile',
        message:
            'Your appearance profile could not be saved to device storage. Please try again.',
      );
      return;
    }
    final savedSelection = await widget.preferencesService
        .saveSelectedClockAppearanceProfileId(updated.id);
    if (!mounted) return;
    setState(() {
      _appearanceProfiles = _appearanceProfiles
          .map((p) => p.id == updated.id ? updated : p)
          .toList();
      if (savedSelection) {
        _selectedAppearanceProfileId = updated.id;
      }
    });
  }

  Future<void> _showAppearanceProfileDialog({
    ClockAppearanceProfile? renaming,
  }) async {
    if (!widget.featureAccessService.canAccess(
      PlusFeature.savedClockProfiles,
    )) {
      _showLock(PlusFeature.savedClockProfiles);
      return;
    }
    final saved = await NiyataDialog.show<ClockAppearanceProfile>(
      context: context,
      builder: (_) => AppearanceProfileNameDialog(
        existingProfiles: _appearanceProfiles,
        renaming: renaming,
        currentAppearance: ClockAppearanceSnapshot.fromPreferences(_prefs),
      ),
    );
    if (saved == null || !mounted) return;

    final persisted = await widget.preferencesService
        .saveClockAppearanceProfile(saved);
    if (!mounted) return;
    if (!persisted) {
      await showSettingsStorageErrorDialog(
        context,
        title: renaming != null
            ? 'Could not rename profile'
            : 'Could not save profile',
        message:
            'Your appearance profile could not be saved to device storage. Please try again.',
      );
      return;
    }

    var savedSelection = false;
    if (renaming == null) {
      savedSelection = await widget.preferencesService
          .saveSelectedClockAppearanceProfileId(saved.id);
      if (!mounted) return;
    }

    setState(() {
      if (renaming != null) {
        _appearanceProfiles = _appearanceProfiles
            .map((p) => p.id == saved.id ? saved : p)
            .toList();
      } else {
        _appearanceProfiles = [..._appearanceProfiles, saved];
        if (savedSelection) {
          _selectedAppearanceProfileId = saved.id;
        }
      }
    });
  }

  Future<void> _confirmDeleteAppearanceProfile(
    ClockAppearanceProfile profile,
  ) async {
    if (!widget.featureAccessService.canAccess(
      PlusFeature.savedClockProfiles,
    )) {
      _showLock(PlusFeature.savedClockProfiles);
      return;
    }
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (ctx) => NiyataDialog(
        icon: NiyataIcons.delete,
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

    final deleted = await widget.preferencesService
        .deleteClockAppearanceProfile(profile.id);
    if (!mounted) return;
    if (!deleted) {
      await showSettingsStorageErrorDialog(
        context,
        title: 'Could not delete profile',
        message:
            'Your appearance profile could not be removed from device storage. Please try again.',
      );
      return;
    }
    setState(() {
      _appearanceProfiles = _appearanceProfiles
          .where((p) => p.id != profile.id)
          .toList();
      if (_selectedAppearanceProfileId == profile.id) {
        _selectedAppearanceProfileId = null;
      }
    });
  }

  Future<void> _showProfileActionsSheet(ClockAppearanceProfile profile) async {
    await NiyataSheet.show<void>(
      context: context,
      builder: (sheetContext) {
        return NiyataSheet(
          title: profile.name,
          subtitle: profile.appearance.summaryLabel(),
          child: NiyataGroup(
            children: [
              NiyataListTile(
                icon: NiyataIcons.checkCircle,
                title: 'Apply profile',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_applyAppearanceProfile(profile));
                },
              ),
              NiyataListTile(
                icon: NiyataIcons.sync,
                title: 'Update with current look',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_updateAppearanceProfileFromCurrent(profile));
                },
              ),
              NiyataListTile(
                icon: NiyataIcons.edit,
                title: 'Rename profile',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_showAppearanceProfileDialog(renaming: profile));
                },
              ),
              NiyataListTile(
                icon: NiyataIcons.delete,
                title: 'Delete profile',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_confirmDeleteAppearanceProfile(profile));
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildClockScaleCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final access = widget.featureAccessService.evaluate(
      PlusFeature.customClockScale,
    );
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
              Icon(NiyataIcons.fontSize, color: colors.inkSecondary, size: 18),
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
                  onPressed: () => _showLock(PlusFeature.customClockScale),
                )
              else
                IgnorePointer(
                  ignoring: isDefault,
                  child: Opacity(
                    opacity: isDefault ? 0.0 : 1.0,
                    child: NiyataButton(
                      label: 'Reset',
                      variant: NiyataButtonVariant.ghost,
                      onPressed: () => _update(
                        _prefs.copyWith(
                          clockScale: AppPreferences.defaultClockScale,
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 52,
                child: Text(
                  '$percent%',
                  textAlign: TextAlign.right,
                  style: typography.monoSmall.copyWith(
                    color: colors.inkPrimary,
                  ),
                ),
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
                _showLock(PlusFeature.customClockScale);
                return;
              }
              _update(_prefs.copyWith(clockScale: value));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceProfilesSection(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final access = widget.featureAccessService.evaluate(
      PlusFeature.savedClockProfiles,
    );
    final isLocked = access.isDenied;

    final miniAction = isLocked
        ? NiyataPressable(
            haptic: NiyataHaptic.light,
            onTap: () => _showLock(PlusFeature.savedClockProfiles),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: colors.bgSurface1,
                borderRadius: radii.pillRadius,
                border: NiyataStrokes.strong(colors),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(NiyataIcons.lock, size: 13, color: colors.inkPrimary),
                  const SizedBox(width: 5),
                  Text(
                    'Unlock',
                    style: typography.label.copyWith(
                      fontSize: 12,
                      color: colors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          )
        : NiyataPressable(
            haptic: NiyataHaptic.light,
            onTap: () => _showAppearanceProfileDialog(),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: colors.accentSolid,
                borderRadius: radii.pillRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(NiyataIcons.add, size: 14, color: colors.accentOnSolid),
                  const SizedBox(width: 4),
                  Text(
                    'Save',
                    style: typography.label.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.accentOnSolid,
                    ),
                  ),
                ],
              ),
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: isLocked
              ? 'Saved Appearance Profiles (Plus)'
              : 'Saved Appearance Profiles',
          trailing: miniAction,
        ),
        if (_appearanceProfiles.isEmpty)
          NiyataCard(
            tone: NiyataCardTone.surface1,
            padding: EdgeInsets.all(spacing.md),
            child: Text(
              'No saved profiles yet. Tap Save to store your current clock appearance.',
              style: typography.caption,
            ),
          )
        else
          for (int i = 0; i < _appearanceProfiles.length; i++) ...[
            if (i > 0) SizedBox(height: spacing.xs),
            Builder(
              builder: (context) {
                final profile = _appearanceProfiles[i];
                final isSelected =
                    profile.id == _selectedAppearanceProfileId &&
                    profile.appearance.matchesPreferences(_prefs);
                return NiyataPressable(
                  haptic: NiyataHaptic.selection,
                  onTap: () => _applyAppearanceProfile(profile),
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      spacing.md,
                      spacing.sm,
                      spacing.xs,
                      spacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: colors.bgSurface1,
                      borderRadius: radii.card,
                      border: Border.fromBorderSide(
                        isSelected
                            ? NiyataStrokes.focusSide(colors)
                            : NiyataStrokes.subtleSide(colors),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top row: preview chip + full name + ACTIVE badge
                        Padding(
                          padding: EdgeInsets.only(right: spacing.sm),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: colors.bgCanvas,
                                  borderRadius: radii.small,
                                  border: NiyataStrokes.subtle(colors),
                                ),
                                child: Text(
                                  _prefs.clockFormat == ClockFormat.h24
                                      ? '13:59'
                                      : '1:59',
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
                        ),
                        SizedBox(height: spacing.xxs),
                        // Bottom row: single-line spec + actions menu button
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                profile.appearance.summaryLabel(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: typography.monoSmall.copyWith(
                                  fontSize: 11,
                                  color: colors.inkSecondary,
                                ),
                              ),
                            ),
                            NiyataIconButton(
                              icon: NiyataIcons.more,
                              iconSize: 18,
                              variant: NiyataIconButtonVariant.ghost,
                              tooltip: 'Profile actions',
                              onPressed: () =>
                                  _showProfileActionsSheet(profile),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
      ],
    );
  }

  Widget _buildLiveClockPreviewCard(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return NiyataCard(
      tone: NiyataCardTone.surface1,
      padding: EdgeInsets.all(spacing.md),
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
          ClipRRect(
            borderRadius: radii.medium,
            child: Container(
              decoration: BoxDecoration(
                color: colors.bgCanvas,
                borderRadius: radii.medium,
                border: NiyataStrokes.subtle(colors),
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 800,
                    height: 450,
                    child: ClockScreen(
                      isPreview: true,
                      previewTime: ClockScreen.defaultPreviewTime,
                      previewPreferences: _prefs,
                      featureAccessService: widget.featureAccessService,
                    ),
                  ),
                ),
              ),
            ),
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
      appBar: AppBar(title: const Text('Clock Appearance')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          _buildLiveClockPreviewCard(context),
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Typography & Layout'),
          SettingsChipSelectorCard<ClockFont>(
            icon: NiyataIcons.textFont,
            title: 'Clock Font',
            subtitle: 'Typography for clock & Pomodoro digits',
            options: ClockFont.values,
            selected: _prefs.clockFont,
            labelOf: (f) => f.displayName,
            familyOf: (f) => f.fontFamily,
            isVariableOf: (f) => f.isVariable,
            isLockedOf: (f) =>
                f.isPlusOnly &&
                widget.featureAccessService.requiresPlus(
                  PlusFeature.customClockFont,
                ),
            onSelected: (font) {
              if (font.isPlusOnly &&
                  widget.featureAccessService.requiresPlus(
                    PlusFeature.customClockFont,
                  )) {
                _showLock(PlusFeature.customClockFont);
                return;
              }
              _update(_prefs.copyWith(clockFont: font));
            },
          ),
          SizedBox(height: spacing.sm),
          SettingsChipSelectorCard<AppFont>(
            icon: NiyataIcons.palette,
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
          SettingsChipSelectorCard<ClockLayout>(
            icon: NiyataIcons.layout,
            title: 'Clock Layout',
            subtitle: 'Visual arrangement of clock digits',
            options: ClockLayout.values,
            selected: _prefs.clockLayout,
            labelOf: (l) => l.displayName,
            familyOf: (_) => _prefs.appFont.fontFamily,
            isVariableOf: (_) => _prefs.appFont.isVariable,
            isLockedOf: (l) =>
                l.isPlusOnly &&
                widget.featureAccessService.requiresPlus(
                  PlusFeature.additionalClockLayouts,
                ),
            onSelected: (layout) {
              if (layout.isPlusOnly &&
                  widget.featureAccessService.requiresPlus(
                    PlusFeature.additionalClockLayouts,
                  )) {
                _showLock(PlusFeature.additionalClockLayouts);
                return;
              }
              _update(_prefs.copyWith(clockLayout: layout));
            },
          ),
          SizedBox(height: spacing.sm),
          _buildClockScaleCard(context),
          SizedBox(height: spacing.xl),
          _buildAppearanceProfilesSection(context),
        ],
      ),
    );
  }
}
