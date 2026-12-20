import 'dart:async';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app/app_theme.dart';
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
  final bool startTourOnLaunch;
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;

  const ClockScreen({
    super.key,
    this.startTourOnLaunch = false,
    this.authService,
    this.featureAccessService,
  });

  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // Services
  final PreferencesService _preferencesService = PreferencesService();
  final TimerService _timerService = TimerService();
  final MeasurementService _measurementService = MeasurementService();
  late final FeatureAccessService _featureAccessService;
  PlusEntitlementService? _ownedEntitlementService;
  FeatureAccessService? _ownedFeatureAccessService;

  // Preferences & Clock State
  AppPreferences _prefs = const AppPreferences();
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
  late final AnimationController _holdResetController;
  bool _isHoldingToReset = false;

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
    WidgetsBinding.instance.addObserver(this);
    _timerService.addListener(_onTimerChanged);
    _timerService.onNotificationPermissionDenied =
        _handleNotificationPermissionDenied;

    _applyWakelock();

    _precisionTicker = createTicker((_) {
      if (!mounted) return;
      final now = DateTime.now();
      if ((now.millisecond ~/ 10) != (_currentTime.millisecond ~/ 10) ||
          now.second != _currentTime.second) {
        setState(() {
          _currentTime = now;
        });
      }
    });
    _syncClockTicker();

    _holdResetController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 700),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _completeHoldToReset();
          }
        });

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
        icon: Icons.schedule,
        title: 'Clock Format',
        description:
            'Tap here (or double-tap the clock) to cycle between 12H, 24H, and AM·PM formats.',
      ),
      OnboardingStep(
        targetKey: _modeKey,
        icon: Icons.timer_outlined,
        title: 'Focus & Break Timer',
        description:
            'Switch between the full-screen Clock and Pomodoro Focus Timer. Tap bottom controls or double-tap to start and pause.',
      ),
      OnboardingStep(
        targetKey: _orientationKey,
        icon: Icons.screen_rotation_alt,
        title: 'Rotate Screen',
        description:
            'Toggle between portrait and landscape orientation right from inside the app.',
      ),
      OnboardingStep(
        targetKey: _settingsKey,
        icon: Icons.settings_outlined,
        title: 'Settings',
        description:
            'Customize focus and break durations, seconds, date display, Keep Screen Awake, and completion alerts.',
      ),
      OnboardingStep(
        targetKey: _guideKey,
        icon: Icons.info_outline,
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
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (context) => TutorialDialog(onReplayTour: _startOnboardingTour),
    );
    if (!mounted || _isTourActive) return;
    _startHideTimer();
  }

  void _applyPreferences(AppPreferences updated) {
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
    unawaited(_preferencesService.savePreferences(updated));
  }

  Future<void> _openSettings() async {
    _hideControlsTimer?.cancel();
    _isSettingsOpen = true;
    _syncClockTicker();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          initialPreferences: _prefs,
          onPreferencesChanged: _applyPreferences,
          authService: widget.authService,
          featureAccessService: _featureAccessService,
          preferencesService: _preferencesService,
        ),
      ),
    );
    _isSettingsOpen = false;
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
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerService.removeListener(_onTimerChanged);
    _timerService.dispose();
    WakelockPlus.disable();
    SystemChrome.setPreferredOrientations([]);
    _timeTimer?.cancel();
    _precisionTicker.dispose();
    _holdResetController.dispose();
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

  void _startHoldToReset() {
    if (_currentMode != AppMode.pomodoro ||
        !_canResetTimer(_timerService.state)) {
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _isHoldingToReset = true;
    });
    _holdResetController.forward(from: 0.0);
  }

  void _cancelHoldToReset() {
    if (!_isHoldingToReset && !_holdResetController.isAnimating) return;
    _holdResetController.stop();
    _holdResetController.value = 0.0;
    if (mounted) {
      setState(() {
        _isHoldingToReset = false;
      });
    }
  }

  void _completeHoldToReset() {
    _holdResetController.value = 0.0;
    if (mounted) {
      setState(() {
        _isHoldingToReset = false;
      });
    }
    unawaited(HapticFeedback.mediumImpact());
    _resetTimerWithUndo();
  }

  void _resetTimerWithUndo() {
    final previousState = _timerService.state;
    _timerService.reset();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Reset'),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            _timerService.restoreSnapshot(previousState);
          },
        ),
      ),
    );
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
    setState(() {
      _prefs = updated;
    });
    unawaited(_preferencesService.savePreferences(updated));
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
      _prefs = updated;
      _areControlsVisible = true;
      _rotationTargetLandscape = updated.isLandscape;
      _showRotationOverlay = true;
    });
    _startHideTimer();
    unawaited(_preferencesService.savePreferences(updated));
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
        ? '.${(_currentTime.millisecond ~/ 10).toString().padLeft(2, '0')}'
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
        ? '.${(_currentTime.millisecond ~/ 10).toString().padLeft(2, '0')}'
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
              onLongPressStart: (_) => _startHoldToReset(),
              onLongPressEnd: (_) => _cancelHoldToReset(),
              onLongPressCancel: _cancelHoldToReset,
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
                              onReset: () {
                                _startHideTimer();
                                _resetTimerWithUndo();
                              },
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
                    visible: _areControlsVisible,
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
                  if (_isHoldingToReset)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: AnimatedBuilder(
                            animation: _holdResetController,
                            builder: (context, _) {
                              return Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: AppTheme.surface.withValues(
                                    alpha: 0.92,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.surfaceBorder,
                                  ),
                                ),
                                child: SizedBox(
                                  width: 72,
                                  height: 72,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        value: _holdResetController.value,
                                        strokeWidth: 3.5,
                                        color: AppTheme.primaryText,
                                        backgroundColor: Colors.white12,
                                      ),
                                      const Icon(
                                        Icons.refresh_rounded,
                                        color: AppTheme.primaryText,
                                        size: 28,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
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
