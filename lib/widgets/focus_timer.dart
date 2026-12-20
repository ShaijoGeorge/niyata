import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../models/app_preferences.dart';
import '../models/timer_state.dart';
import 'digital_clock.dart';

/// Renders the focus/break countdown, subtle session label, and minimal controls.
class FocusTimer extends StatefulWidget {
  final TimerState timerState;
  final ClockFont clockFont;
  final double clockScale;
  final bool controlsVisible;
  final VoidCallback? onToggleStartPause;
  final VoidCallback? onReset;
  final VoidCallback? onStartBreak;
  final VoidCallback? onStartFocus;
  final ValueChanged<TimerSessionType>? onSwitchSession;

  const FocusTimer({
    super.key,
    required this.timerState,
    this.clockFont = ClockFont.inter,
    this.clockScale = AppPreferences.defaultClockScale,
    this.controlsVisible = true,
    this.onToggleStartPause,
    this.onReset,
    this.onStartBreak,
    this.onStartFocus,
    this.onSwitchSession,
  });

  @override
  State<FocusTimer> createState() => _FocusTimerState();
}

class _FocusTimerState extends State<FocusTimer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didUpdateWidget(covariant FocusTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.timerState.isFinished && widget.timerState.isFinished) {
      _pulseController.forward(from: 0.0);
    } else if (oldWidget.timerState.isFinished &&
        !widget.timerState.isFinished) {
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timerState = widget.timerState;
    final textColor = !timerState.isRunning
        ? AppTheme.secondaryText
        : AppTheme.primaryText;

    final String helperText;
    if (timerState.isFinished) {
      helperText = timerState.isBreak
          ? 'Break complete · ${timerState.breakDuration.inMinutes}m'
          : 'Focus complete · ${timerState.focusDuration.inMinutes}m';
    } else if (timerState.isPaused) {
      helperText = 'PAUSED';
    } else {
      helperText = '';
    }

    final showSessionSwitch =
        !timerState.isRunning && widget.onSwitchSession != null;

    return SafeArea(
      left: false,
      right: false,
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              if (!_pulseController.isAnimating ||
                  _pulseController.value == 0.0) {
                return const SizedBox.shrink();
              }
              final t = _pulseController.value;
              // Two gentle expanding rings over the 1.4s completion pulse.
              final wave = (t * 2.0) % 1.0;
              final fade = (1.0 - wave) * (1.0 - t * 0.5);
              final size = 140.0 + (180.0 * wave);
              return Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35 * fade),
                          width: 2.0,
                        ),
                        gradient: RadialGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.08 * fade),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          DigitalClock(
            displayText: timerState.displayText,
            clockFont: widget.clockFont,
            clockScale: widget.clockScale,
            textColor: textColor,
            helperText: helperText,
            showWordmark: !widget.controlsVisible && !timerState.isFinished,
          ),

          // Subtle Session Type Label (Top Center)
          Positioned(
            top: 20,
            left: 0,
            right: 0,
            child: Center(
              child: Semantics(
                button: showSessionSwitch,
                label: showSessionSwitch
                    ? 'Session type ${timerState.sessionLabel}, tap to switch'
                    : 'Session type ${timerState.sessionLabel}',
                child: TextButton(
                  onPressed: showSessionSwitch
                      ? () => widget.onSwitchSession!(
                          timerState.isBreak
                              ? TimerSessionType.focus
                              : TimerSessionType.breakSession,
                        )
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.subtleText,
                    disabledForegroundColor: AppTheme.mutedText,
                    minimumSize: const Size(88, AppTheme.minTouchTarget),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Text(
                    timerState.sessionLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppTheme.fontFamily,
                      letterSpacing: 2.4,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Minimal Bottom Controls (Primary Start/Pause + Secondary Reset or Completion Action)
          if (timerState.isFinished)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: timerState.isBreak
                        ? widget.onStartFocus
                        : widget.onStartBreak,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryText,
                      side: const BorderSide(color: AppTheme.surfaceBorder),
                      backgroundColor: AppTheme.surface,
                      minimumSize: const Size(0, AppTheme.minTouchTarget),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: Text(
                      timerState.isBreak
                          ? 'START ${timerState.focusDuration.inMinutes}M FOCUS'
                          : 'START ${timerState.breakDuration.inMinutes}M BREAK',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: AppTheme.fontFamily,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  if (widget.onReset != null) ...[
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: widget.onReset,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppTheme.mutedText,
                        size: AppTheme.controlIconSize,
                      ),
                      tooltip: 'Reset Timer',
                    ),
                  ],
                ],
              ),
            )
          else
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !widget.controlsVisible,
                child: ExcludeSemantics(
                  excluding: !widget.controlsVisible,
                  child: AnimatedOpacity(
                    opacity: widget.controlsVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.onToggleStartPause != null)
                          IconButton(
                            onPressed: widget.controlsVisible
                                ? widget.onToggleStartPause
                                : null,
                            icon: Icon(
                              timerState.isRunning
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppTheme.primaryText,
                              size: 32,
                            ),
                            tooltip: timerState.isRunning
                                ? 'Pause Timer'
                                : 'Start Timer',
                          ),
                        if ((timerState.isRunning || timerState.isPaused) &&
                            widget.onReset != null) ...[
                          const SizedBox(width: 12),
                          IconButton(
                            onPressed: widget.controlsVisible
                                ? widget.onReset
                                : null,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: AppTheme.mutedText,
                              size: AppTheme.controlIconSize,
                            ),
                            tooltip: 'Reset Timer',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
