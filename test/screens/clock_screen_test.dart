import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niyata/app/app.dart';
import 'package:niyata/app/app_theme.dart';
import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/models/app_preferences.dart';
import 'package:niyata/models/clock_appearance_profile.dart';
import 'package:niyata/models/timer_state.dart';
import 'package:niyata/screens/clock_screen.dart';
import 'package:niyata/screens/rotation_screen.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/screens/splash_screen.dart';
import 'package:niyata/screens/welcome_screen.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:niyata/services/preferences_service.dart';
import 'package:niyata/widgets/clock_layouts.dart';
import 'package:niyata/widgets/digital_clock.dart';
import 'package:niyata/widgets/onboarding_tour.dart';
import 'package:niyata/widgets/rotation_overlay.dart';
import 'package:niyata/widgets/tutorial_dialog.dart';

Future<void> _doubleTapCenter(WidgetTester tester) async {
  final center = tester.getCenter(find.byType(ClockScreen));
  await tester.tapAt(center);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(center);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'seenTutorial': true});
  });

  testWidgets(
    'App launches with splash screen and transitions to ClockScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(const NiyataApp());

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Niyata'), findsOneWidget);
      expect(find.text('v2.0.0'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(find.byType(RotationScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);

      await tester.pump(const Duration(milliseconds: 1850));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ClockScreen), findsOneWidget);
      expect(find.byType(RotationScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Clock and Pomodoro focus modes are accessible', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    expect(find.byIcon(NiyataIcons.timerLight), findsOneWidget);

    await tester.tap(find.byIcon(NiyataIcons.timerLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('25:00'), findsOneWidget);
    expect(find.byIcon(NiyataIcons.clockLight), findsOneWidget);

    await tester.tap(find.byIcon(NiyataIcons.clockLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byIcon(NiyataIcons.timerLight), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Clock format cycles through 12h, 24h, and 12h AM/PM via double tap',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();

      final amPmFinder = find.descendant(
        of: find.byType(DigitalClock),
        matching: find.textContaining(RegExp(r'\b(AM|PM)\b')),
      );
      expect(amPmFinder, findsNothing);

      // h12 -> h24
      await _doubleTapCenter(tester);
      expect(amPmFinder, findsNothing);

      // h24 -> h12AmPm
      await _doubleTapCenter(tester);
      expect(amPmFinder, findsOneWidget);

      // h12AmPm -> h12
      await _doubleTapCenter(tester);
      expect(amPmFinder, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Visible format, start/pause, and reset controls work', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    // Visible format button cycles 12H -> 24H -> AM·PM -> 12H
    expect(find.text('12H'), findsOneWidget);
    await tester.tap(find.text('12H'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('24H'), findsOneWidget);

    await tester.tap(find.text('24H'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('AM·PM'), findsOneWidget);

    // Switch to Pomodoro and use visible Start/Pause & Reset buttons
    await tester.tap(find.byIcon(NiyataIcons.timerLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('FOCUS'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(seconds: 2));

    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Reset timer?'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('25:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Guide / controls dialog can be opened and closed', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    await tester.tap(find.byIcon(NiyataIcons.infoLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(TutorialDialog), findsOneWidget);
    expect(find.text('GESTURES'), findsOneWidget);
    expect(find.text('BUTTONS'), findsOneWidget);

    await tester.tap(find.text('TAP ANYWHERE TO CLOSE'));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(TutorialDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ClockScreen opens SettingsScreen from top-left button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    await tester.tap(find.byIcon(NiyataIcons.settingsLight));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Controls auto-hide after 3s and reappear on tap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    expect(
      tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first)
          .opacity,
      1.0,
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first)
          .opacity,
      0.0,
    );
    expect(find.text('NIYATA'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(ClockScreen)));
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first)
          .opacity,
      1.0,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Touch targets meet 48x48 minimum and landscape renders cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();

      for (final icon in [
        NiyataIcons.infoLight,
        NiyataIcons.settingsLight,
        NiyataIcons.rotateLight,
        NiyataIcons.timerLight,
      ]) {
        final size = tester.getSize(
          find.ancestor(
            of: find.byIcon(icon),
            matching: find.byType(IconButton),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ClockScreen restores persisted running timer on launch', (
    WidgetTester tester,
  ) async {
    final futureEnd = DateTime.now().add(const Duration(minutes: 12));
    SharedPreferences.setMockInitialValues({
      'seenTutorial': true,
      'timer_session_type': 'focus',
      'timer_status': 'running',
      'timer_remaining_ms': const Duration(minutes: 15).inMilliseconds,
      'timer_focus_seconds': const Duration(minutes: 25).inSeconds,
      'timer_break_seconds': const Duration(minutes: 5).inSeconds,
      'timer_end_time_ms': futureEnd.millisecondsSinceEpoch,
    });

    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byIcon(NiyataIcons.timerLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(find.text('25:00'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'First launch runs guided onboarding tour and steps through controls',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'seenTutorial': false});

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingTour), findsOneWidget);
      expect(find.text('Clock Format'), findsOneWidget);
      expect(find.text('01 / 05'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(find.text('Focus & Break Timer'), findsOneWidget);
      expect(find.text('02 / 05'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pump();
      expect(find.text('Clock Format'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(find.byType(OnboardingTour), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'First launch routes from SplashScreen to WelcomeScreen and starts tour',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(const NiyataApp());
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('Take a Quick Tour'), findsOneWidget);

      await tester.tap(find.text('Take a Quick Tour'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(RotationScreen), findsOneWidget);
      expect(find.byType(ScreenRotationOverlay), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1850));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RotationScreen), findsNothing);
      expect(find.byType(ClockScreen), findsOneWidget);
      expect(find.byType(OnboardingTour), findsOneWidget);
      expect(find.text('Clock Format'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Rotate button shows screen rotation animation and dismisses cleanly',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();

      await tester.tap(find.byIcon(NiyataIcons.rotateLight));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(ScreenRotationOverlay), findsOneWidget);
      expect(find.text('Rotate your phone'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1850));
      await tester.pump();

      expect(find.byType(ScreenRotationOverlay), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ScreenRotationOverlay updates illustration and direction when orientation reverses mid-animation',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();

      // Default is landscape; tapping rotate starts cue toward portrait (toLandscape: false).
      await tester.tap(find.byIcon(NiyataIcons.rotateLight));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(ScreenRotationOverlay), findsOneWidget);
      expect(
        tester
            .widget<ScreenRotationOverlay>(find.byType(ScreenRotationOverlay))
            .toLandscape,
        isFalse,
      );
      expect(
        find.descendant(
          of: find.byType(ScreenRotationOverlay),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.constraints?.minWidth == 76.0 &&
                w.constraints?.minHeight == 44.0,
          ),
        ),
        findsOneWidget,
      );

      // Reverse mid-animation before 1.8s completes.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byIcon(NiyataIcons.rotateLight));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(ScreenRotationOverlay), findsOneWidget);
      expect(
        tester
            .widget<ScreenRotationOverlay>(find.byType(ScreenRotationOverlay))
            .toLandscape,
        isTrue,
      );
      expect(
        find.descendant(
          of: find.byType(ScreenRotationOverlay),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.constraints?.minWidth == 44.0 &&
                w.constraints?.minHeight == 76.0,
          ),
        ),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 1850));
      await tester.pump();
      expect(find.byType(ScreenRotationOverlay), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Guide dialog can launch the guided tour', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();

    await tester.tap(find.byIcon(NiyataIcons.infoLight));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(TutorialDialog), findsOneWidget);
    expect(find.text('TAKE GUIDED TOUR'), findsOneWidget);

    await tester.tap(find.text('TAKE GUIDED TOUR'));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(TutorialDialog), findsNothing);
    expect(find.byType(OnboardingTour), findsOneWidget);
    expect(find.text('Clock Format'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Milliseconds display formats HH:mm:ss.SSS in 12h/24h and pauses when inactive or in focus mode',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_show_milliseconds': true,
        'pref_clock_format': 'h24',
      });

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.descendant(
          of: find.byType(DigitalClock),
          matching: find.textContaining(RegExp(r'^\d{2}:\d{2}:\d{2}\.\d{3}$')),
        ),
        findsOneWidget,
      );

      // Cycle to 12h AM/PM and verify milliseconds stay formatted before AM/PM.
      await tester.tap(find.text('24H'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.descendant(
          of: find.byType(DigitalClock),
          matching: find.textContaining(
            RegExp(r'^\d{1,2}:\d{2}:\d{2}\.\d{3}\s(AM|PM)$'),
          ),
        ),
        findsOneWidget,
      );

      // Pause/inactive lifecycle stops precision ticker cleanly without errors.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(milliseconds: 50));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 50));

      // Switching to Pomodoro mode stops precision ticker cleanly.
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('25:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ClockScreen restores and applies saved ClockFont and AppFont', (
    WidgetTester tester,
  ) async {
    addTearDown(() => AppTheme.appFontNotifier.value = AppFont.inter);
    SharedPreferences.setMockInitialValues({
      'seenTutorial': true,
      'pref_clock_font': 'digital7',
      'pref_app_font': 'robotoMono',
      'pref_clock_scale': 0.75,
    });

    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final clockWidget = tester.widget<DigitalClock>(find.byType(DigitalClock));
    expect(clockWidget.clockFont, ClockFont.digital7);
    expect(clockWidget.clockScale, 0.75);
    expect(AppTheme.appFontNotifier.value, AppFont.robotoMono);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ClockScreen restores and renders saved ClockLayout', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'seenTutorial': true,
      'pref_clock_layout': 'stacked',
    });

    await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final layoutView = tester.widget<ClockLayoutView>(
      find.byType(ClockLayoutView),
    );
    expect(layoutView.layout, ClockLayout.stacked);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ClockScreen restores paused timer without overwriting remaining time when a selected preset exists',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 4, 30);
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_focus_minutes': 25,
        'pref_break_minutes': 5,
        'pref_focus_presets_v1': jsonEncode([
          {
            'id': 'preset-deep',
            'name': 'Deep Work',
            'focus_minutes': 50,
            'break_minutes': 10,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
        ]),
        'pref_selected_focus_preset_id': 'preset-deep',
        'timer_session_type': 'focus',
        'timer_status': 'paused',
        'timer_remaining_ms': const Duration(minutes: 18).inMilliseconds,
        'timer_focus_seconds': 25 * 60,
        'timer_break_seconds': 5 * 60,
      });

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Switch to Focus mode: paused remaining time (18:00) is preserved.
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('18:00'), findsOneWidget);

      // Resetting the timer picks up the restored selected preset (50:00).
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Reset timer?'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('50:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ClockScreen does not reapply stored Plus preset for non-Plus user when gating is enforced',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 4, 30);
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_focus_minutes': 25,
        'pref_break_minutes': 5,
        'pref_focus_presets_v1': jsonEncode([
          {
            'id': 'preset-deep',
            'name': 'Deep Work',
            'focus_minutes': 50,
            'break_minutes': 10,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
        ]),
        'pref_selected_focus_preset_id': 'preset-deep',
      });

      final entitlement = PlusEntitlementService(
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(home: ClockScreen(featureAccessService: gate)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Free duration (25:00) is retained; stored 50m preset is not applied.
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('25:00'), findsOneWidget);

      // Saved preset data and selected ID remain preserved in storage.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pref_focus_presets_v1'), isNotNull);
      expect(prefs.getString('pref_selected_focus_preset_id'), 'preset-deep');
    },
  );

  testWidgets(
    'Runtime entitlement expiry preserves active timer session and locks preset management',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 4, 30);
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_focus_presets_v1': jsonEncode([
          {
            'id': 'preset-deep',
            'name': 'Deep Work',
            'focus_minutes': 50,
            'break_minutes': 10,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
        ]),
        'pref_selected_focus_preset_id': 'preset-deep',
      });

      final provider = _ToggleablePlusProvider(now);
      final entitlement = PlusEntitlementService(
        provider: provider,
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      await entitlement.refresh(userId: 'user-plus');

      await tester.pumpWidget(
        MaterialApp(home: ClockScreen(featureAccessService: gate)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Switch to Focus mode and start the 50-minute preset session.
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('50:00'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);

      // Lose Plus access while the timer is actively running.
      provider.isPlus = false;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();

      // Active running session is preserved and not reset to 25:00 or idle.
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      expect(find.text('25:00'), findsNothing);

      // Open Settings: Focus Presets are locked while saved data remains.
      await tester.tap(find.byIcon(NiyataIcons.settingsLight));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Focus & Timer'), 200);
      await tester.ensureVisible(find.text('Focus & Timer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Focus & Timer'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Focus Presets (Plus)'), 200);
      await tester.pump();
      expect(find.text('Focus Presets (Plus)'), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);
    },
  );

  testWidgets(
    'ClockScreen enforces wordmark visibility on expiry, restart, and Plus restoration without losing preference',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_show_wordmark': false,
      });

      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final provider = _ToggleablePlusProvider(now)..isPlus = true;
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      // Before Plus is verified (signed-out/unknown), wordmark stays visible.
      await tester.pumpWidget(
        MaterialApp(
          home: ClockScreen(
            startTourOnLaunch: false,
            featureAccessService: gate,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('NIYATA'), findsOneWidget);

      // Plus verified -> stored showWordmark: false takes effect.
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();
      expect(find.text('NIYATA'), findsNothing);

      // Runtime expiry -> wordmark immediately becomes visible, preference kept.
      provider.isPlus = false;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();
      expect(find.text('NIYATA'), findsOneWidget);
      expect(
        (await PreferencesService().loadPreferences()).showWordmark,
        isFalse,
      );

      // App restart without Plus -> wordmark stays visible.
      final restartedEntitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final restartedGate = FeatureAccessService(
        entitlementService: restartedEntitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        restartedGate.dispose();
        restartedEntitlement.dispose();
      });
      await restartedEntitlement.refresh(userId: 'user-plus');
      await tester.pumpWidget(
        MaterialApp(
          home: ClockScreen(
            key: const ValueKey('restarted-clock'),
            startTourOnLaunch: false,
            featureAccessService: restartedGate,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('NIYATA'), findsOneWidget);

      // Plus restored -> saved hidden preference is reinstated automatically.
      provider.isPlus = true;
      await restartedEntitlement.refresh(userId: 'user-plus');
      await tester.pump();
      expect(find.text('NIYATA'), findsNothing);

      // Unmount ClockScreen and cancel FeatureAccessService's 72h expiry timer
      // before testWidgets verifies there are no pending timers.
      await tester.pumpWidget(const SizedBox.shrink());
      restartedGate.dispose();
    },
  );

  testWidgets(
    'Applying an appearance profile updates ClockScreen without altering timer state or auto-applying on restart',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final editorialProfile = ClockAppearanceProfile.create(
        name: 'Studio Editorial',
        appearance: const ClockAppearanceSnapshot(
          clockLayout: ClockLayout.editorial,
          clockFont: ClockFont.digital7,
          clockScale: 1.25,
          showDate: false,
          showSeconds: false,
          showWordmark: false,
        ),
        now: now,
        idGenerator: () => 'prof-editorial',
      );
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_clock_appearance_profiles_v1': jsonEncode([
          editorialProfile.toJson(),
        ]),
        'pref_selected_clock_appearance_profile_id': editorialProfile.id,
      });

      final provider = _ToggleablePlusProvider(now)..isPlus = false;
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      // Restarting without Plus does NOT auto-apply stored profile: Classic stays active.
      await tester.pumpWidget(
        MaterialApp(
          home: ClockScreen(
            startTourOnLaunch: false,
            featureAccessService: gate,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('NIYATA'), findsOneWidget);

      // Unlock Plus, open Settings, and apply Studio Editorial profile.
      provider.isPlus = true;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();

      await tester.tap(find.byIcon(NiyataIcons.settingsLight));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Clock Appearance'), 200);
      await tester.ensureVisible(find.text('Clock Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clock Appearance'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Studio Editorial'), 200);
      await tester.pump();
      await tester.tap(find.text('Studio Editorial'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // ClockScreen reflects Editorial profile (wordmark hidden) & timer remains 25:00.
      expect(find.text('NIYATA'), findsNothing);
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('25:00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      gate.dispose();
    },
  );

  testWidgets(
    'ClockScreen falls back to Free font, layout, scale, and seconds when Plus features are gated and restores on Plus activation',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_clock_font': ClockFont.digital7.name,
        'pref_clock_layout': ClockLayout.editorial.name,
        'pref_clock_scale': 1.40,
        'pref_show_seconds': true,
        'pref_show_milliseconds': true,
      });

      final provider = _ToggleablePlusProvider(now)..isPlus = false;
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ClockScreen(
            startTourOnLaunch: false,
            featureAccessService: gate,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // While Free, Classic layout (DigitalClock) and Inter font are used; milliseconds are hidden.
      final clockView = tester.widget<ClockLayoutView>(
        find.byType(ClockLayoutView),
      );
      expect(clockView.layout, ClockLayout.classic);
      expect(clockView.data.clockFont, ClockFont.inter);
      expect(clockView.data.clockScale, AppPreferences.defaultClockScale);
      expect(clockView.data.secondsText?.contains('.'), isFalse);

      // Granting Plus restores the user's saved Editorial layout, Digital-7 font, 1.4x scale, and ms.
      provider.isPlus = true;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();
      final unlockedView = tester.widget<ClockLayoutView>(
        find.byType(ClockLayoutView),
      );
      expect(unlockedView.layout, ClockLayout.editorial);
      expect(unlockedView.data.clockFont, ClockFont.digital7);
      expect(unlockedView.data.clockScale, 1.40);
      expect(unlockedView.data.secondsText?.contains('.'), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      gate.dispose();
    },
  );

  testWidgets('Long-press in Pomodoro asks for confirmation before resetting', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'seenTutorial': true});

    await tester.pumpWidget(
      const MaterialApp(home: ClockScreen(startTourOnLaunch: false)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Switch to Pomodoro and start timer
    await tester.tap(find.byIcon(NiyataIcons.timerLight));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Long press opens confirmation dialog without resetting yet
    final center = tester.getCenter(find.text('25:00'));
    await tester.longPressAt(center);
    await tester.pumpAndSettle();

    expect(find.text('Reset timer?'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Cancel preserves the running session
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Reset timer?'), findsNothing);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Confirming Reset resets to idle
    await tester.longPressAt(center);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(find.text('Reset timer?'), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Reset button in Pomodoro asks for confirmation before resetting',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_notification_permission_hint_shown': true,
      });

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pump();

      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Reset timer?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Reset'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Finished state keeps 00:00 dimmed, toggles controls on tap without resetting, and resets only via button',
    (WidgetTester tester) async {
      // Seed an already-expired running timer so ClockScreen completes on restore.
      final pastEnd = DateTime.now().subtract(const Duration(seconds: 5));
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'timer_session_type': 'focus',
        'timer_status': 'running',
        'timer_focus_seconds': 25 * 60,
        'timer_break_seconds': 5 * 60,
        'timer_remaining_ms': 5000,
        'timer_end_time_ms': pastEnd.millisecondsSinceEpoch,
      });

      await tester.pumpWidget(
        const MaterialApp(home: ClockScreen(startTourOnLaunch: false)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Switch to Pomodoro mode to view finished state.
      await tester.tap(find.byIcon(NiyataIcons.timerLight));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('Focus complete · 25m'), findsOneWidget);
      expect(find.text('START 5M BREAK'), findsOneWidget);

      // Tapping the clock area hides/shows controls instead of resetting.
      await tester.tapAt(tester.getCenter(find.text('00:00')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('Focus complete · 25m'), findsOneWidget);

      // Explicit Reset button resets to 25:00.
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('Focus complete · 25m'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'OLED burn-in protection dims to 0.70 and shifts layout after 1 minute, then wakes on tap',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'seenTutorial': true});

      await tester.pumpWidget(
        const MaterialApp(home: ClockScreen(startTourOnLaunch: false)),
      );
      await tester.pump();

      Opacity layer = tester.widget<Opacity>(
        find.byKey(const ValueKey('oled-burn-in-layer')),
      );
      expect(layer.opacity, 1.0);
      Transform transform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(const ValueKey('oled-burn-in-layer')),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(transform.transform.getTranslation().x, 0.0);
      expect(transform.transform.getTranslation().y, 0.0);

      // Advance 1 minute without interaction -> dims to 0.70 and shifts by 1-3px.
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(milliseconds: 650));

      layer = tester.widget<Opacity>(
        find.byKey(const ValueKey('oled-burn-in-layer')),
      );
      expect(layer.opacity, 0.70);

      transform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(const ValueKey('oled-burn-in-layer')),
              matching: find.byType(Transform),
            )
            .first,
      );
      final dx = transform.transform.getTranslation().x;
      final dy = transform.transform.getTranslation().y;
      expect(dx != 0.0 || dy != 0.0, isTrue);
      expect(dx.abs(), lessThanOrEqualTo(3.0));
      expect(dy.abs(), lessThanOrEqualTo(3.0));

      // Pointer tap wakes brightness back to 1.0.
      await tester.tapAt(tester.getCenter(find.byType(ClockScreen)));
      await tester.pumpAndSettle();
      layer = tester.widget<Opacity>(
        find.byKey(const ValueKey('oled-burn-in-layer')),
      );
      expect(layer.opacity, 1.0);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('SplashScreen centers content horizontally in portrait', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'seenTutorial': true});
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 500));

    final viewportCenterX = 200.0;
    expect(
      (tester.getCenter(find.text('Niyata')).dx - viewportCenterX).abs(),
      lessThan(1.0),
    );
    expect(
      (tester.getCenter(find.text('STEADY, DISCIPLINED FOCUS')).dx -
              viewportCenterX)
          .abs(),
      lessThan(1.0),
    );
    expect(
      (tester.getCenter(find.text('Crafted by Shaijo George')).dx -
              viewportCenterX)
          .abs(),
      lessThan(1.0),
    );

    // Let the minimum display delay complete cleanly before test teardown.
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ClockScreen preview uses 1:59 PM (13:59) for 12h and 24h', (
    WidgetTester tester,
  ) async {
    expect(ClockScreen.defaultPreviewTime.hour, 13);
    expect(ClockScreen.defaultPreviewTime.minute, 59);

    await tester.pumpWidget(
      const MaterialApp(
        home: ClockScreen(
          key: ValueKey('preview-12h'),
          isPreview: true,
          previewPreferences: AppPreferences(
            clockFormat: ClockFormat.h12AmPm,
            showSeconds: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('1:59'), findsOneWidget);
    expect(find.textContaining('PM'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: ClockScreen(
          key: ValueKey('preview-24h'),
          isPreview: true,
          previewPreferences: AppPreferences(
            clockFormat: ClockFormat.h24,
            showSeconds: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('13:59'), findsOneWidget);
  });

  testWidgets(
    'OnboardingTour renders all 5 steps unclipped in landscape (844x390)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({'seenTutorial': false});
      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingTour), findsOneWidget);

      for (int i = 1; i <= 5; i++) {
        final counter = '${i.toString().padLeft(2, '0')} / 05';
        expect(find.text(counter), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (i < 5) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
      }

      // Step back once and verify counter updates cleanly.
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('04 / 05'), findsOneWidget);

      // Verify full description text is laid out without truncation height.
      final descFinder = find.textContaining('Customize focus and break');
      expect(descFinder, findsOneWidget);
      expect(tester.getSize(descFinder).height, greaterThanOrEqualTo(18));

      // Skip dismisses the tour cleanly.
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingTour), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'OnboardingTour renders all 5 steps unclipped in portrait (390x844)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({'seenTutorial': false});
      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingTour), findsOneWidget);

      for (int i = 1; i <= 5; i++) {
        final counter = '${i.toString().padLeft(2, '0')} / 05';
        expect(find.text(counter), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (i < 5) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
      }

      // Final button reads 'Done' and closes the tour.
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingTour), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'OnboardingTour spotlight cutout passes taps to target while dimmed backdrop advances',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'seenTutorial': false});

      await tester.pumpWidget(const MaterialApp(home: ClockScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingTour), findsOneWidget);
      expect(find.text('01 / 05'), findsOneWidget);

      // Tapping the spotlighted Clock Format button cycles format instead of advancing tour.
      expect(find.text('12H'), findsOneWidget);
      await tester.tap(find.text('12H'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('01 / 05'), findsOneWidget);
      expect(find.text('12H'), findsNothing);

      // Tapping the dimmed backdrop outside the spotlight advances to step 2.
      await tester.tapAt(const Offset(10, 200));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('02 / 05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashScreen skips landscape RotationScreen when saved orientation is portrait',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'seenTutorial': true,
        'pref_is_landscape': false,
      });

      await tester.pumpWidget(const NiyataApp());
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(RotationScreen), findsNothing);
      expect(find.byType(ClockScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _ToggleablePlusProvider implements EntitlementProvider {
  final DateTime now;
  bool isPlus = true;

  _ToggleablePlusProvider(this.now);

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async {
    return EntitlementSnapshot(
      state: isPlus ? EntitlementStateKind.plus : EntitlementStateKind.free,
      userId: userId,
      status: isPlus ? EntitlementStatus.active : EntitlementStatus.revoked,
      source: EntitlementSource.backend,
      fetchedAt: now,
    );
  }
}
