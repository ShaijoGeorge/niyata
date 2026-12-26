import 'dart:async';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app/app_theme.dart';
import '../design_system/design_system.dart';
import '../models/app_preferences.dart';
import '../models/focus_preset.dart';
import '../models/timer_state.dart';
import '../services/auth_service.dart';
import '../services/date_formatter.dart';
import '../services/feature_access_service.dart';
import '../services/measurement_service.dart';
import '../services/plus_entitlement_service.dart';
import '../services/preferences_service.dart';
import '../services/timer_service.dart';
import '../widgets/clock_controls.dart';
import '../widgets/clock_layouts.dart';
import '../widgets/onboarding_tour.dart';
import '../widgets/rotation_overlay.dart';
import '../widgets/tutorial_dialog.dart';
import 'focus_screen.dart';
import 'settings_screen.dart';

class ClockScreen extends StatefulWidget {
  /// Standardised preview timestamp (1:59 PM / 13:59) so 12h vs 24h formats
  /// are immediately distinguishable across every preview in the app.
  static final DateTime defaultPreviewTime = DateTime(
    2026,
    1,
    1,
    13,
    59,
    42,
    385,
  );

  final bool startTourOnLaunch;
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;
  final bool isPreview;
  final AppPreferences? previewPreferences;
  final DateTime? previewTime;

  const ClockScreen({
    super.key,
    this.startTourOnLaunch = false,
    this.authService,
    this.featureAccessService,
    this.isPreview = false,
    this.previewPreferences,
    this.previewTime,
  });

  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  // Services
  final PreferencesService _preferencesService = PreferencesService();
  final TimerService _timerService = TimerService();
  final MeasurementService _measurementService = MeasurementService();
  late final FeatureAccessService _featureAccessService;
  PlusEntitlementService? _ownedEntitlementService;
  FeatureAccessService? _ownedFeatureAccessService;

  // Preferences & Clock State
  AppPreferences _prefs = const AppPreferences();
  AppPreferences _lastSavedPrefs = const AppPreferences();
  int _saveGeneration = 0;
  Timer? _timeTimer;
  late final Ticker _precisionTicker;
  bool _isAppActive = true;
  bool _isSettingsOpen = false;
  DateTime _currentTime = DateTime.now();
  AppMode _currentMode = AppMode.clock;

  // Controls Visibility State
  bool _areControlsVisible = true;
  Timer? _hideControlsTimer;
  bool _isTourActive = false;
  bool _showRotationOverlay = false;
  bool _rotationTargetLandscape = true;

  // OLED Burn-in Protection State
  static const Duration _burnInDimDelay = Duration(minutes: 1);
  static const Duration _burnInShiftInterval = Duration(minutes: 1);
  static const List<Offset> _burnInOffsets = [
    Offset.zero,
    Offset(2, 1),
    Offset(3, -1),
    Offset(1, -3),
    Offset(-2, -2),
    Offset(-3, 1),
    Offset(-1, 3),
    Offset(2, 2),
  ];
  Timer? _burnInIdleTimer;
  Timer? _burnInShiftTimer;
  bool _isBurnInDimmed = false;
  int _burnInOffsetIndex = 0;

  // Onboarding Tour Target Keys
  final GlobalKey _guideKey = GlobalKey();
  final GlobalKey _settingsKey = GlobalKey();
  final GlobalKey _orientationKey = GlobalKey();
  final GlobalKey _formatKey = GlobalKey();
  final GlobalKey _modeKey = GlobalKey();

  @override
  void initState() {
    super.initState();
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
    if (widget.isPreview) {
      _prefs = widget.previewPreferences ?? const AppPreferences();
      _currentTime = widget.previewTime ?? ClockScreen.defaultPreviewTime;
      _areControlsVisible = false;
      _precisionTicker = createTicker((_) {});
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    _timerService.addListener(_onTimerChanged);
    _timerService.onNotificationPermissionDenied =
        _handleNotificationPermissionDenied;

    _applyWakelock();

    _precisionTicker = createTicker((_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (now.millisecond != _currentTime.millisecond ||
          now.second != _currentTime.second) {
        setState(() {
          _currentTime = now;
        });
      }
    });
    _syncClockTicker();

    _startHideTimer();
    _startBurnInProtection();
    unawaited(_initializeState());
  }

  Future<void> _initializeState() async {
    final prefsFuture = _preferencesService.loadPreferences();
    final presetsFuture = _preferencesService.loadFocusPresets();
    final selectedIdFuture = _preferencesService.loadSelectedFocusPresetId();
    var loaded = await prefsFuture;
    final presets = await presetsFuture;
    final selectedPresetId = await selectedIdFuture;
    if (!mounted) return;

    if (selectedPresetId != null) {
      final FocusPreset? selected = presets
          .where((p) => p.id == selectedPresetId)
          .firstOrNull;
      if (selected == null) {
        unawaited(_preferencesService.saveSelectedFocusPresetId(null));
      } else if (_featureAccessService.canAccess(
            PlusFeature.savedFocusPresets,
          ) &&
          (loaded.focusDurationMinutes != selected.focusMinutes ||
              loaded.breakDurationMinutes != selected.breakMinutes)) {
        loaded = loaded.copyWith(
          focusDurationMinutes: selected.focusMinutes,
          breakDurationMinutes: selected.breakMinutes,
        );
        unawaited(_preferencesService.savePreferences(loaded));
      }
    }

    setState(() {
      _prefs = loaded;
      _lastSavedPrefs = loaded;
    });
    AppTheme.appFontNotifier.value = loaded.appFont;

    _applyWakelock();
    _applyOrientation();
    _syncClockTicker();
    await _timerService.restore();
    if (!mounted) return;

    _timerService.enableSound = loaded.soundEnabled;
    _timerService.enableVibration = loaded.vibrationEnabled;
    _timerService.updateNotificationPreferences(
      notificationsEnabled: loaded.notificationsEnabled,
      ongoingNotificationEnabled: loaded.ongoingNotificationEnabled,
    );
    _timerService.configureDurations(
      focusDuration: loaded.focusDuration,
      breakDuration: loaded.breakDuration,
    );

    if (widget.startTourOnLaunch || !loaded.seenTutorial) {
      _startOnboardingTour();
    }

    unawaited(_measurementService.pingIfDue());
  }

  Future<void> _handleNotificationPermissionDenied() async {
    final alreadyShown = await _preferencesService
        .hasShownNotificationPermissionHint();
    if (alreadyShown || !mounted) return;
    await _preferencesService.markNotificationPermissionHintShown();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Timer notifications are disabled. Enable them in system settings for background alerts.',
        ),
        duration: Duration(seconds: 4),
      ),
    );
  }

  void _onTimerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onFeatureAccessChanged() {
    if (!mounted) return;
    _syncClockTicker();
    setState(() {});
  }

  void _applyWakelock() {
    WakelockPlus.toggle(enable: _prefs.keepScreenAwake);
  }

  void _applyOrientation() {
    if (_isSettingsOpen) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      return;
    }
    if (_prefs.isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
  }

  void _startOnboardingTour() {
    _hideControlsTimer?.cancel();
    setState(() {
      _currentMode = AppMode.clock;
      _areControlsVisible = true;
      _isTourActive = true;
    });
  }

  void _completeOnboardingTour() {
    if (!mounted) return;
    final updated = _prefs.copyWith(seenTutorial: true);
    setState(() {
      _isTourActive = false;
      _prefs = updated;
    });
    unawaited(_preferencesService.markTutorialSeen());
    _startHideTimer();
  }

  List<OnboardingStep> _buildOnboardingSteps() {
    return [
      OnboardingStep(
        targetKey: _formatKey,
        icon: NiyataIcons.clock,
        title: 'Clock Format',
        description:
            'Tap here (or double-tap the clock) to cycle between 12H, 24H, and AM·PM formats.',
      ),
      OnboardingStep(
        targetKey: _modeKey,
        icon: NiyataIcons.timer,
        title: 'Focus & Break Timer',
        description:
            'Switch between the full-screen Clock and Pomodoro Focus Timer. Tap bottom controls or double-tap to start and pause.',
      ),
      OnboardingStep(
        targetKey: _orientationKey,
        icon: NiyataIcons.rotate,
        title: 'Rotate Screen',
        description:
            'Toggle between portrait and landscape orientation right from inside the app.',
      ),
      OnboardingStep(
        targetKey: _settingsKey,
        icon: NiyataIcons.settings,
        title: 'Settings',
        description:
            'Customize focus and break durations, seconds, date display, Keep Screen Awake, and completion alerts.',
      ),
      OnboardingStep(
        targetKey: _guideKey,
        icon: NiyataIcons.info,
        title: 'Quick Guide',
        description:
            'Tap here anytime to view gesture shortcuts or replay this guided tour.',
      ),
    ];
  }

  Future<void> _showTutorial() async {
    _hideControlsTimer?.cancel();
    await showDialog(
      context: context,
      useSafeArea: false,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (context) => TutorialDialog(onReplayTour: _startOnboardingTour),
    );
    if (!mounted || _isTourActive) return;
    _startHideTimer();
  }

  void _applyPreferencesState(AppPreferences updated) {
    setState(() {
      _prefs = updated;
    });
    AppTheme.appFontNotifier.value = updated.appFont;
    _applyWakelock();
    _syncClockTicker();
    _timerService.enableSound = updated.soundEnabled;
    _timerService.enableVibration = updated.vibrationEnabled;
    _timerService.updateNotificationPreferences(
      notificationsEnabled: updated.notificationsEnabled,
      ongoingNotificationEnabled: updated.ongoingNotificationEnabled,
    );
    _timerService.configureDurations(
      focusDuration: updated.focusDuration,
      breakDuration: updated.breakDuration,
    );
  }

  void _applyConfirmedPreferences(AppPreferences updated) {
    _lastSavedPrefs = updated;
    _applyPreferencesState(updated);
  }

  void _persistClockPreferences(AppPreferences updated) {
    _applyPreferencesState(updated);
    final generation = ++_saveGeneration;
    unawaited(
      _preferencesService.savePreferences(updated).then((saved) {
        if (!mounted || generation != _saveGeneration) return;
        if (saved) {
          _lastSavedPrefs = updated;
          return;
        }
        _applyPreferencesState(_lastSavedPrefs);
        final colors = NiyataColors.of(context);
        final typography = NiyataTypography.of(context);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: colors.bgSurface2,
              content: Text(
                'Could not save setting. Restored previous value.',
                style: typography.bodySecondary.copyWith(
                  color: colors.inkPrimary,
                ),
              ),
              action: SnackBarAction(
                label: 'Retry',
                textColor: colors.accentSolid,
                onPressed: () => _persistClockPreferences(updated),
              ),
            ),
          );
      }),
    );
  }

  Future<void> _reloadAfterSettings() async {
    final generation = _saveGeneration;
    final loaded = await _preferencesService.loadPreferences();
    if (!mounted || generation != _saveGeneration) return;

    if (loaded != _prefs || loaded != _lastSavedPrefs) {
      _applyConfirmedPreferences(loaded);
    }

    await _timerService.restore(resetIfMissing: true);
    if (!mounted) return;
    _timerService.enableSound = loaded.soundEnabled;
    _timerService.enableVibration = loaded.vibrationEnabled;
    _timerService.updateNotificationPreferences(
      notificationsEnabled: loaded.notificationsEnabled,
      ongoingNotificationEnabled: loaded.ongoingNotificationEnabled,
    );
    _timerService.configureDurations(
      focusDuration: loaded.focusDuration,
      breakDuration: loaded.breakDuration,
    );
  }

  Future<void> _openSettings() async {
    _hideControlsTimer?.cancel();
    _isSettingsOpen = true;
    _syncClockTicker();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          initialPreferences: _prefs,
          onPreferencesChanged: _applyConfirmedPreferences,
          authService: widget.authService,
          featureAccessService: _featureAccessService,
          preferencesService: _preferencesService,
        ),
      ),
    );
    _isSettingsOpen = false;
    if (!mounted) return;
    await _reloadAfterSettings();
    if (!mounted) return;
    _applyOrientation();
    _syncClockTicker();
    _startHideTimer();
  }

  bool get _effectiveShowMilliseconds =>
      _prefs.showMilliseconds &&
      _featureAccessService.canAccess(PlusFeature.millisecondsDisplay);

  ClockFont get _effectiveClockFont =>
      _prefs.clockFont.isPlusOnly &&
          !_featureAccessService.canAccess(PlusFeature.customClockFont)
      ? ClockFont.inter
      : _prefs.clockFont;

  double get _effectiveClockScale =>
      _featureAccessService.canAccess(PlusFeature.customClockScale)
      ? _prefs.clockScale
      : AppPreferences.defaultClockScale;

  ClockLayout get _effectiveClockLayout =>
      _prefs.clockLayout.isPlusOnly &&
          !_featureAccessService.canAccess(PlusFeature.additionalClockLayouts)
      ? ClockLayout.classic
      : _prefs.clockLayout;

  void _syncClockTicker() {
    final usePrecision =
        _currentMode == AppMode.clock &&
        _effectiveShowMilliseconds &&
        _isAppActive &&
        !_isSettingsOpen;

    if (usePrecision) {
      _timeTimer?.cancel();
      _timeTimer = null;
      if (!_precisionTicker.isActive) {
        _precisionTicker.start();
      }
      return;
    }

    if (_precisionTicker.isActive) {
      _precisionTicker.stop();
    }

    if (_isAppActive && _currentMode == AppMode.clock) {
      _timeTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          _currentTime = DateTime.now();
        });
      });
    } else {
      _timeTimer?.cancel();
      _timeTimer = null;
    }
  }

  @override
  void didUpdateWidget(covariant ClockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPreview &&
        widget.previewPreferences != null &&
        widget.previewPreferences != _prefs) {
      setState(() {
        _prefs = widget.previewPreferences!;
        _currentTime = widget.previewTime ?? DateTime(2026, 12, 18, 12, 45, 9);
      });
    }
  }

  @override
  void dispose() {
    if (!widget.isPreview) {
      WidgetsBinding.instance.removeObserver(this);
      _timerService.removeListener(_onTimerChanged);
      _timerService.dispose();
      WakelockPlus.disable();
      SystemChrome.setPreferredOrientations([]);
    }
    _timeTimer?.cancel();
    _precisionTicker.dispose();
    _hideControlsTimer?.cancel();
    _burnInIdleTimer?.cancel();
    _burnInShiftTimer?.cancel();
    _featureAccessService.removeListener(_onFeatureAccessChanged);
    _ownedFeatureAccessService?.dispose();
    _ownedEntitlementService?.dispose();
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppActive = true;
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      _applyWakelock();
      _applyOrientation();
      _syncClockTicker();
      _featureAccessService.syncExpiry();
      _timerService.syncWithClock();
      unawaited(_timerService.resyncNotifications());
      unawaited(_measurementService.pingIfDue());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _isAppActive = false;
      _syncClockTicker();
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.detached) {
        WakelockPlus.disable();
      }
    }
  }

  bool _canResetTimer(TimerState state) {
    return state.status != TimerStatus.idle ||
        state.remaining != state.configuredDuration;
  }

  Future<void> _requestTimerReset() async {
    _startHideTimer();
    final state = _timerService.state;
    if (!_canResetTimer(state)) return;
    if (state.isFinished) {
      _timerService.reset();
      return;
    }
    await _confirmResetTimer();
  }

  Future<void> _confirmResetTimer() async {
    final sessionName = _timerService.state.isBreak ? 'break' : 'focus';
    final minutes = _timerService.state.configuredDuration.inMinutes;
    final confirmed = await NiyataDialog.show<bool>(
      context: context,
      builder: (dialogContext) {
        return NiyataDialog(
          icon: NiyataIcons.reset,
          title: 'Reset timer?',
          message:
              'This will reset the current $sessionName session to ${minutes}m.',
          actions: [
            NiyataButton(
              label: 'Cancel',
              variant: NiyataButtonVariant.ghost,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            NiyataButton(
              label: 'Reset',
              variant: NiyataButtonVariant.destructive,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      _timerService.reset();
    }
  }

  void _startBurnInProtection() {
    _resetBurnInIdleTimer();
    _burnInShiftTimer?.cancel();
    _burnInShiftTimer = Timer.periodic(_burnInShiftInterval, (_) {
      if (!mounted || !_isAppActive) return;
      setState(() {
        _burnInOffsetIndex = (_burnInOffsetIndex + 1) % _burnInOffsets.length;
      });
    });
  }

  void _resetBurnInIdleTimer() {
    _burnInIdleTimer?.cancel();
    if (_isBurnInDimmed && mounted) {
      setState(() {
        _isBurnInDimmed = false;
      });
    }
    _burnInIdleTimer = Timer(_burnInDimDelay, () {
      if (!mounted || !_isAppActive || _isSettingsOpen || _isTourActive) {
        return;
      }
      setState(() {
        _isBurnInDimmed = true;
      });
    });
  }

  void _startHideTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _areControlsVisible = false;
      });
    });
  }

  void _toggleFormat() {
    final ClockFormat nextFormat;
    switch (_prefs.clockFormat) {
      case ClockFormat.h24:
        nextFormat = ClockFormat.h12AmPm;
        break;
      case ClockFormat.h12AmPm:
        nextFormat = ClockFormat.h12;
        break;
      case ClockFormat.h12:
        nextFormat = ClockFormat.h24;
        break;
    }

    final updated = _prefs.copyWith(clockFormat: nextFormat);
    _persistClockPreferences(updated);
  }

  void _toggleMode() {
    setState(() {
      _currentMode = _currentMode == AppMode.clock
          ? AppMode.pomodoro
          : AppMode.clock;
      _areControlsVisible = true;
    });
    _syncClockTicker();
    _startHideTimer();
  }

  void _toggleOrientation() {
    final updated = _prefs.copyWith(isLandscape: !_prefs.isLandscape);
    setState(() {
      _areControlsVisible = true;
      _rotationTargetLandscape = updated.isLandscape;
      _showRotationOverlay = true;
    });
    _startHideTimer();
    _persistClockPreferences(updated);
  }

  String _formatBadgeLabel() {
    switch (_prefs.clockFormat) {
      case ClockFormat.h12:
        return '12H';
      case ClockFormat.h12AmPm:
        return 'AM·PM';
      case ClockFormat.h24:
        return '24H';
    }
  }

  String _getFormattedTime() {
    final showMilliseconds = _effectiveShowMilliseconds;
    final showSeconds = _prefs.showSeconds || showMilliseconds;
    final msSuffix = showMilliseconds
        ? '.${_currentTime.millisecond.toString().padLeft(3, '0')}'
        : '';

    switch (_prefs.clockFormat) {
      case ClockFormat.h24:
        final base = DateFormat(
          showSeconds ? 'HH:mm:ss' : 'HH:mm',
        ).format(_currentTime);
        return '$base$msSuffix';
      case ClockFormat.h12AmPm:
      case ClockFormat.h12:
        final base = DateFormat(
          showSeconds ? 'h:mm:ss' : 'h:mm',
        ).format(_currentTime);
        return '$base$msSuffix';
    }
  }

  String? _getPeriodText() {
    if (_prefs.clockFormat != ClockFormat.h12AmPm) return null;
    return DateFormat('a').format(_currentTime);
  }

  ClockDisplayData _buildClockData() {
    final is24 = _prefs.clockFormat == ClockFormat.h24;
    final hoursText = DateFormat(is24 ? 'HH' : 'h').format(_currentTime);
    final minutesText = DateFormat('mm').format(_currentTime);
    final showMilliseconds = _effectiveShowMilliseconds;
    final showSeconds = _prefs.showSeconds || showMilliseconds;
    final msSuffix = showMilliseconds
        ? '.${_currentTime.millisecond.toString().padLeft(3, '0')}'
        : '';
    final secondsText = showSeconds
        ? '${DateFormat('ss').format(_currentTime)}$msSuffix'
        : null;
    final activeLocale =
        Localizations.maybeLocaleOf(context) ??
        WidgetsBinding.instance.platformDispatcher.locale;
    final effectiveDateFormat =
        _prefs.dateFormat.isPlusOnly &&
            !_featureAccessService.canAccess(PlusFeature.additionalDateFormats)
        ? DateDisplayFormat.standard
        : _prefs.dateFormat;
    final formattedDate = _prefs.showDate
        ? DateFormatter.format(
            _currentTime,
            effectiveDateFormat,
            locale: activeLocale,
            uppercase: true,
          )
        : null;

    final canHideWordmark = _featureAccessService.canAccess(
      PlusFeature.hideWordmark,
    );
    final effectiveShowWordmark = canHideWordmark ? _prefs.showWordmark : true;

    return ClockDisplayData(
      hoursText: hoursText,
      minutesText: minutesText,
      secondsText: secondsText,
      fullTimeText: _getFormattedTime(),
      periodText: _getPeriodText(),
      dateText: formattedDate,
      clockFont: _effectiveClockFont,
      clockScale: _effectiveClockScale,
      showWordmark: effectiveShowWordmark,
    );
  }

  @override
  Widget build(BuildContext context) {
    final timerState = _timerService.state;
    final clockData = _buildClockData();
    final effectiveLayout = _effectiveClockLayout;
    final showCornerDate =
        _currentMode == AppMode.clock &&
        _prefs.showDate &&
        (effectiveLayout == ClockLayout.classic ||
            effectiveLayout == ClockLayout.stacked);

    if (widget.isPreview) {
      return IgnorePointer(
        child: Scaffold(
          backgroundColor: AppTheme.background,
          body: Stack(
            children: [
              ClockLayoutView(layout: effectiveLayout, data: clockData),
              if (showCornerDate && clockData.dateText != null)
                Positioned(
                  bottom: 32,
                  left: 28,
                  child: Text(
                    clockData.dateText!,
                    style: AppTheme.dateTextStyle,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _resetBurnInIdleTimer(),
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _areControlsVisible = !_areControlsVisible;
                });
                if (_areControlsVisible) {
                  _startHideTimer();
                } else {
                  _hideControlsTimer?.cancel();
                }
              },
              onDoubleTap: () {
                if (_currentMode == AppMode.clock) {
                  _toggleFormat();
                } else if (!timerState.isFinished) {
                  _timerService.toggleStartPause();
                }
              },
              onLongPress: () {
                if (_currentMode == AppMode.pomodoro &&
                    _canResetTimer(_timerService.state)) {
                  unawaited(HapticFeedback.mediumImpact());
                  unawaited(_requestTimerReset());
                }
              },
              child: Stack(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _isBurnInDimmed ? 0.70 : 1.0),
                    duration: const Duration(milliseconds: 600),
                    builder: (context, opacity, child) {
                      return Opacity(
                        key: const ValueKey('oled-burn-in-layer'),
                        opacity: opacity,
                        child: child,
                      );
                    },
                    child: Transform.translate(
                      offset: _burnInOffsets[_burnInOffsetIndex],
                      child: _currentMode == AppMode.clock
                          ? ClockLayoutView(
                              layout: effectiveLayout,
                              data: clockData,
                            )
                          : FocusScreen(
                              timerState: timerState,
                              clockFont: _effectiveClockFont,
                              clockScale: _effectiveClockScale,
                              controlsVisible: _areControlsVisible,
                              onLifecycleSync: _timerService.syncWithClock,
                              onToggleStartPause: () {
                                _startHideTimer();
                                _timerService.toggleStartPause();
                              },
                              onReset: () => unawaited(_requestTimerReset()),
                              onStartBreak: _timerService.startBreak,
                              onStartFocus: _timerService.startFocus,
                              onSwitchSession: (type) {
                                _startHideTimer();
                                _timerService.switchSession(type);
                              },
                            ),
                    ),
                  ),

                  ClockControls(
                    visible: _areControlsVisible || _isTourActive,
                    highlighted: _isTourActive,
                    currentMode: _currentMode,
                    formattedDate: showCornerDate ? clockData.dateText : null,
                    formatLabel: _formatBadgeLabel(),
                    onShowGuide: _showTutorial,
                    onOpenSettings: _openSettings,
                    onToggleFormat: () {
                      _startHideTimer();
                      _toggleFormat();
                    },
                    onToggleOrientation: _toggleOrientation,
                    onToggleMode: _toggleMode,
                    guideKey: _guideKey,
                    settingsKey: _settingsKey,
                    orientationKey: _orientationKey,
                    formatKey: _formatKey,
                    modeKey: _modeKey,
                  ),
                ],
              ),
            ),
            if (_showRotationOverlay)
              ScreenRotationOverlay(
                toLandscape: _rotationTargetLandscape,
                pureBlackBackground: true,
                onFinished: () {
                  if (!mounted) return;
                  setState(() {
                    _showRotationOverlay = false;
                  });
                  _applyOrientation();
                },
              ),
            if (_isTourActive)
              OnboardingTour(
                steps: _buildOnboardingSteps(),
                onComplete: _completeOnboardingTour,
              ),
          ],
        ),
      ),
    );
  }
}
