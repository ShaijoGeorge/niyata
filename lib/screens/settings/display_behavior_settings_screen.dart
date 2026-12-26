import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../models/app_preferences.dart';
import '../../services/auth_service.dart';
import '../../services/date_formatter.dart';
import '../../services/feature_access_service.dart';
import 'settings_shared.dart';

/// Sub-screen for Clock Format, Seconds, Milliseconds, Date & Date Format, Wordmark, and Keep Screen Awake.
class DisplayBehaviorSettingsScreen extends StatefulWidget {
  final AppPreferences initialPreferences;
  final ValueListenable<AppPreferences>? preferencesListenable;
  final ValueChanged<AppPreferences> onPreferencesChanged;
  final FeatureAccessService featureAccessService;
  final AuthService? authService;

  const DisplayBehaviorSettingsScreen({
    super.key,
    required this.initialPreferences,
    this.preferencesListenable,
    required this.onPreferencesChanged,
    required this.featureAccessService,
    this.authService,
  });

  @override
  State<DisplayBehaviorSettingsScreen> createState() =>
      _DisplayBehaviorSettingsScreenState();
}

class _DisplayBehaviorSettingsScreenState
    extends State<DisplayBehaviorSettingsScreen> {
  late AppPreferences _prefs;

  @override
  void initState() {
    super.initState();
    _prefs = widget.preferencesListenable?.value ?? widget.initialPreferences;
    widget.preferencesListenable?.addListener(_onConfirmedPreferencesChanged);
    widget.featureAccessService.addListener(_onAccessChanged);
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
    setState(() => _prefs = next);
  }

  void _onAccessChanged() {
    if (mounted) setState(() {});
  }

  void _update(AppPreferences next) {
    setState(() => _prefs = next);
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

  void _openClockFormatSheet() {
    showClockFormatSheet(
      context: context,
      initialPreferences: _prefs,
      preferencesListenable: widget.preferencesListenable,
      onPreferencesChanged: _update,
      featureAccessService: widget.featureAccessService,
      authService: widget.authService,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final activeLocale = Localizations.maybeLocaleOf(context);

    final msAccess = widget.featureAccessService.evaluate(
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

    final wordmarkAccess = widget.featureAccessService.evaluate(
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

    final dateFormatLocked = widget.featureAccessService.requiresPlus(
      PlusFeature.additionalDateFormats,
    );

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      appBar: AppBar(title: const Text('Display & Behavior')),
      body: ListView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          const SectionHeader(title: 'Clock Display'),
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
                icon: NiyataIcons.seconds,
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
                icon: NiyataIcons.speed,
                title: msLocked
                    ? 'Show Milliseconds (Plus)'
                    : 'Show Milliseconds',
                subtitle: msSubtitle,
                onTap: msLocked
                    ? () => _showLock(PlusFeature.millisecondsDisplay)
                    : null,
                trailing: NiyataSwitch(
                  value: msLocked ? false : _prefs.showMilliseconds,
                  onChanged: msLocked
                      ? (_) => _showLock(PlusFeature.millisecondsDisplay)
                      : (value) => _update(
                          _prefs.copyWith(
                            showMilliseconds: value,
                            showSeconds: value ? true : _prefs.showSeconds,
                          ),
                        ),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.calendar,
                title: 'Show Date',
                subtitle: 'Display date in clock mode',
                trailing: NiyataSwitch(
                  value: _prefs.showDate,
                  onChanged: (value) =>
                      _update(_prefs.copyWith(showDate: value)),
                ),
              ),
              NiyataListTile(
                icon: NiyataIcons.eye,
                title: wordmarkLocked
                    ? 'NIYATA wordmark (Plus)'
                    : 'NIYATA wordmark',
                subtitle: wordmarkSubtitle,
                onTap: wordmarkLocked
                    ? () => _showLock(PlusFeature.hideWordmark)
                    : null,
                trailing: NiyataSwitch(
                  value: wordmarkLocked ? true : _prefs.showWordmark,
                  onChanged: wordmarkLocked
                      ? (_) => _showLock(PlusFeature.hideWordmark)
                      : (value) =>
                            _update(_prefs.copyWith(showWordmark: value)),
                ),
              ),
            ],
          ),
          if (_prefs.showDate) ...[
            SizedBox(height: spacing.sm),
            SettingsChipSelectorCard<DateDisplayFormat>(
              icon: NiyataIcons.dateRange,
              title: 'Date Format',
              subtitle: DateFormatter.format(
                DateTime.now(),
                _prefs.dateFormat,
                locale: activeLocale,
              ),
              options: DateDisplayFormat.values,
              selected: _prefs.dateFormat,
              labelOf: (f) => f.displayName,
              familyOf: (_) => _prefs.appFont.fontFamily,
              isVariableOf: (_) => _prefs.appFont.isVariable,
              isLockedOf: (f) => f.isPlusOnly && dateFormatLocked,
              onSelected: (format) {
                if (format.isPlusOnly && dateFormatLocked) {
                  _showLock(PlusFeature.additionalDateFormats);
                  return;
                }
                _update(_prefs.copyWith(dateFormat: format));
              },
            ),
          ],
          SizedBox(height: spacing.xl),
          const SectionHeader(title: 'Screen Behavior'),
          NiyataGroup(
            children: [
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
        ],
      ),
    );
  }
}
