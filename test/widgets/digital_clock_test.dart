import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:niyata/models/timer_state.dart';
import 'package:niyata/widgets/digital_clock.dart';
import 'package:niyata/widgets/focus_timer.dart';

void main() {
  testWidgets('DigitalClock renders display text and optional helper text', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DigitalClock(displayText: '10:45:30', helperText: 'PAUSED'),
        ),
      ),
    );

    expect(find.text('10:45:30'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'DigitalClock omits empty helper text and exposes semantic label',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DigitalClock(
              displayText: '25:00',
              helperText: '',
              semanticLabel: 'Focus timer 25 minutes remaining',
            ),
          ),
        ),
      );

      expect(find.text('25:00'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Focus timer 25 minutes remaining')),
        findsOneWidget,
      );
      expect(find.text('NIYATA'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('DigitalClock renders subtle NIYATA wordmark when enabled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DigitalClock(displayText: '10:45:30', showWordmark: true),
        ),
      ),
    );

    expect(find.text('NIYATA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'DigitalClock scales cleanly at 60% and 150% without overflow in portrait and landscape',
    (WidgetTester tester) async {
      for (final size in [const Size(360, 720), const Size(800, 360)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final scale in [0.60, 1.0, 1.50]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: DigitalClock(
                  displayText: '12:45:09',
                  periodText: 'PM',
                  clockScale: scale,
                ),
              ),
            ),
          );
          expect(find.textContaining('12:45:09'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );

  testWidgets(
    'DigitalClock helperText never overlaps display digits in portrait or landscape',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in [const Size(360, 720), const Size(800, 360)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final entry in [
          ('25:00', 'PAUSED'),
          ('DONE', 'FOCUS COMPLETE • TAP SCREEN TO RESET'),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: DigitalClock(
                  displayText: entry.$1,
                  helperText: entry.$2,
                  clockScale: 1.50,
                ),
              ),
            ),
          );

          final digitsRect = tester.getRect(find.byType(FittedBox));
          final helperRect = tester.getRect(find.text(entry.$2));
          expect(
            helperRect.top,
            greaterThanOrEqualTo(digitsRect.bottom),
            reason: 'Helper "${entry.$2}" overlapped "${entry.$1}" at $size',
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'FocusTimer helperText never overlaps digits or bottom buttons in portrait or landscape',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in [const Size(360, 720), const Size(800, 360)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        // Paused state
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FocusTimer(
                timerState: const TimerState(
                  sessionType: TimerSessionType.focus,
                  status: TimerStatus.paused,
                  focusDuration: Duration(minutes: 25),
                  breakDuration: Duration(minutes: 5),
                  remaining: Duration(minutes: 12, seconds: 34),
                ),
                clockScale: 1.50,
                onToggleStartPause: () {},
                onReset: () {},
                onSwitchSession: (_) {},
              ),
            ),
          ),
        );

        final pausedDigitsRect = tester.getRect(find.byType(FittedBox));
        final pausedHelperRect = tester.getRect(find.text('PAUSED'));
        final startBtnRect = tester.getRect(find.byTooltip('Start Timer'));
        expect(
          pausedHelperRect.top,
          greaterThanOrEqualTo(pausedDigitsRect.bottom),
        );
        expect(pausedHelperRect.bottom, lessThanOrEqualTo(startBtnRect.top));

        // Finished state
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FocusTimer(
                timerState: const TimerState(
                  sessionType: TimerSessionType.focus,
                  status: TimerStatus.finished,
                  focusDuration: Duration(minutes: 25),
                  breakDuration: Duration(minutes: 5),
                  remaining: Duration.zero,
                ),
                clockScale: 1.50,
                onStartBreak: () {},
                onReset: () {},
                onSwitchSession: (_) {},
              ),
            ),
          ),
        );

        final doneDigitsRect = tester.getRect(find.byType(FittedBox));
        final doneHelperRect = tester.getRect(
          find.text('FOCUS COMPLETE • TAP SCREEN TO RESET'),
        );
        final breakBtnRect = tester.getRect(find.text('START 5M BREAK'));
        expect(doneHelperRect.top, greaterThanOrEqualTo(doneDigitsRect.bottom));
        expect(doneHelperRect.bottom, lessThanOrEqualTo(breakBtnRect.top));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
