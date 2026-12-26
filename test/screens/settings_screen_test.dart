import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:niyata/app/app_config.dart';
import 'package:niyata/app/app_theme.dart';
import 'package:niyata/models/app_preferences.dart';
import 'package:niyata/models/clock_appearance_profile.dart';
import 'package:niyata/models/focus_preset.dart';
import 'package:niyata/models/timer_state.dart';
import 'package:niyata/screens/plus_overview_screen.dart';
import 'package:niyata/screens/settings/about_privacy_settings_screen.dart';
import 'package:niyata/screens/settings/clock_appearance_settings_screen.dart';
import 'package:niyata/screens/settings/focus_settings_screen.dart';
import 'package:niyata/screens/settings/settings_shared.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/services/auth_service.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/measurement_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:niyata/services/preferences_service.dart';
import 'package:niyata/design_system/design_system.dart';

void main() {
  Future<void> openSection(WidgetTester tester, String sectionTitle) async {
    await tester.scrollUntilVisible(find.text(sectionTitle), 200);
    await tester.ensureVisible(find.text(sectionTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sectionTitle));
    await tester.pumpAndSettle();
  }

  tearDown(() {
    AppTheme.appFontNotifier.value = AppFont.inter;
  });

  testWidgets(
    'SettingsScreen renders live preview, font selectors, and updates durations',
    (WidgetTester tester) async {
      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Settings'), findsOneWidget);
      await openSection(tester, 'Clock Appearance');
      expect(find.text('LIVE PREVIEW'), findsOneWidget);
      expect(find.text('Clock Font'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Digital-7'), 200);
      await tester.ensureVisible(find.text('Digital-7'));
      await tester.pump();
      expect(find.text('Digital-7'), findsOneWidget);

      await tester.tap(find.text('Digital-7'));
      await tester.pump();
      expect(latestPrefs?.clockFont, ClockFont.digital7);

      await tester.scrollUntilVisible(find.text('App Font'), 200);
      await tester.ensureVisible(find.text('Space Grotesk').last);
      await tester.pump();
      expect(find.text('App Font'), findsOneWidget);

      await tester.tap(find.text('Space Grotesk').last);
      await tester.pump();
      expect(latestPrefs?.appFont, AppFont.spaceGrotesk);
      expect(AppTheme.appFontNotifier.value, AppFont.spaceGrotesk);

      await tester.scrollUntilVisible(find.text('Clock Layout'), 200);
      await tester.pump();
      expect(find.text('Clock Layout'), findsOneWidget);
      await tester.tap(find.text('Editorial'));
      await tester.pump();
      expect(latestPrefs?.clockLayout, ClockLayout.editorial);

      await tester.scrollUntilVisible(find.text('Clock Size'), 200);
      await tester.pump();
      expect(find.text('Clock Size'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);

      await tester.drag(find.byType(Slider), const Offset(80, 0));
      await tester.pump();
      expect(latestPrefs?.clockScale, greaterThan(1.0));
      expect(find.text('Reset'), findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(latestPrefs?.clockScale, 1.0);
      expect(find.text('100%'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Focus & Timer');

      await tester.scrollUntilVisible(find.text('Focus Duration'), 200);
      await tester.pump();
      expect(find.text('Focus Duration'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Focus Duration'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byIcon(NiyataIcons.add),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.focusDurationMinutes, 30);
      expect(find.text('30 min'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Break Duration'), 200);
      await tester.pump();
      expect(find.text('Break Duration'), findsOneWidget);
      expect(find.text('5 min'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Break Duration'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byIcon(NiyataIcons.remove),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.breakDurationMinutes, 4);
      expect(find.text('4 min'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsScreen opens Clock Format preview sheet and toggles switches',
    (WidgetTester tester) async {
      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Clock Format'), 200);
      await tester.pump();
      expect(find.text('12-hour'), findsOneWidget);
      await tester.tap(find.text('Clock Format'));
      await tester.pumpAndSettle();
      expect(find.byType(NiyataSheet), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(NiyataSheet),
          matching: find.text('24H'),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.clockFormat, ClockFormat.h24);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('24-hour'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Show Milliseconds'), 200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Show Milliseconds'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.showMilliseconds, isTrue);
      expect(latestPrefs?.showSeconds, isTrue);

      await tester.scrollUntilVisible(find.text('Show Seconds'), -200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Show Seconds'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.showSeconds, isFalse);
      expect(latestPrefs?.showMilliseconds, isFalse);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Focus & Timer');

      await tester.scrollUntilVisible(find.text('Completion Sound'), 200);
      await tester.pump();
      await tester.ensureVisible(find.text('Completion Sound'));
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Completion Sound'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.soundEnabled, isFalse);

      await tester.scrollUntilVisible(find.text('Completion Vibration'), 200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Completion Vibration'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.vibrationEnabled, isFalse);

      await tester.scrollUntilVisible(find.text('Timer Alerts'), 200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Timer Alerts'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.notificationsEnabled, isFalse);

      await tester.scrollUntilVisible(find.text('Ongoing Countdown'), 200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Ongoing Countdown'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.ongoingNotificationEnabled, isFalse);
      expect(latestPrefs?.vibrationEnabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SettingsScreen locks orientation to portrait', (
    WidgetTester tester,
  ) async {
    final recordedOrientations = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            recordedOrientations.add(call.arguments);
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();

    expect(recordedOrientations, isNotEmpty);
    expect(recordedOrientations.last, ['DeviceOrientation.portraitUp']);
  });

  testWidgets(
    'SettingsScreen selects DateDisplayFormat and hides card when Show Date is off',
    (WidgetTester tester) async {
      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Date Format'), 200);
      await tester.pump();
      expect(find.text('Date Format'), findsOneWidget);
      expect(find.text('ISO'), findsOneWidget);

      await tester.tap(find.text('ISO'));
      await tester.pump();
      expect(latestPrefs?.dateFormat, DateDisplayFormat.iso);

      await tester.scrollUntilVisible(find.text('Show Date'), -200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Show Date'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.showDate, isFalse);
      expect(find.text('Date Format'), findsNothing);
    },
  );

  testWidgets(
    'SettingsScreen marks Plus date formats when gating is enforced',
    (WidgetTester tester) async {
      final entitlement = PlusEntitlementService();
      addTearDown(entitlement.dispose);
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        enforceGating: true,
      );

      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            featureAccessService: gate,
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Date Format'), 200);
      await tester.pump();

      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('ISO (Plus)'), findsOneWidget);

      await tester.tap(find.text('ISO (Plus)'));
      await tester.pump();
      expect(latestPrefs, isNull);
    },
  );

  testWidgets(
    'SettingsScreen selects DateDisplayFormat and hides card when Show Date is off',
    (WidgetTester tester) async {
      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Date Format'), 200);
      await tester.pump();
      expect(find.text('Date Format'), findsOneWidget);
      expect(find.text('ISO'), findsOneWidget);

      await tester.tap(find.text('ISO'));
      await tester.pump();
      expect(latestPrefs?.dateFormat, DateDisplayFormat.iso);

      await tester.scrollUntilVisible(find.text('Show Date'), -200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Show Date'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byType(NiyataSwitch),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.showDate, isFalse);
      expect(find.text('Date Format'), findsNothing);
    },
  );

  testWidgets(
    'SettingsScreen marks Plus date formats when gating is enforced',
    (WidgetTester tester) async {
      final entitlement = PlusEntitlementService();
      addTearDown(entitlement.dispose);
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        enforceGating: true,
      );

      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            featureAccessService: gate,
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pump();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Date Format'), 200);
      await tester.pump();

      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('ISO (Plus)'), findsOneWidget);

      await tester.tap(find.text('ISO (Plus)'));
      await tester.pump();
      expect(latestPrefs, isNull);
    },
  );

  testWidgets(
    'SettingsScreen rebuilds reactively when FeatureAccessService changes',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final activeProvider = _StaticPlusProvider(now);
      final liveEntitlement = PlusEntitlementService(
        provider: activeProvider,
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final liveGate = FeatureAccessService(
        entitlementService: liveEntitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(() {
        liveGate.dispose();
        liveEntitlement.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(featureAccessService: liveGate)),
      );
      await tester.pump();
      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Date Format'), 200);
      await tester.pump();
      expect(find.text('ISO (Plus)'), findsOneWidget);
      expect(find.text('ISO'), findsNothing);

      await liveEntitlement.refresh(userId: 'user-plus');
      await tester.pump();
      expect(find.text('ISO'), findsOneWidget);
      expect(find.text('ISO (Plus)'), findsNothing);

      await liveEntitlement.clear();
      await tester.pump();
      expect(find.text('ISO (Plus)'), findsOneWidget);
    },
  );

  testWidgets(
    'SettingsScreen manages focus presets: empty state, validation, create, select, edit, delete',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'pref_selected_focus_preset_id': 'non-existent-id',
      });
      FocusPreset? selectedPreset;

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            onPresetSelected: (preset) => selectedPreset = preset,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Focus & Timer');
      await tester.scrollUntilVisible(find.text('Focus Presets'), 200);
      await tester.pump();

      // Empty state shown; stale selected ID does not crash.
      expect(
        find.text(
          'No saved presets yet. Tap New to save a focus and break pair.',
        ),
        findsOneWidget,
      );

      // Open New preset dialog and test empty-name validation.
      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Preset name cannot be empty.'), findsOneWidget);

      // Tap suggestion chip and save Deep Work (50/10).
      await tester.tap(find.text('Deep Work (50/10)'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('50m focus · 10m break'), findsOneWidget);

      // Duplicate name validation (case-insensitive).
      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'deep work');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(
        find.text('A preset with this name already exists.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Select preset: updates Focus & Break Duration steppers.
      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      expect(selectedPreset?.name, 'Deep Work');
      expect(selectedPreset?.focusMinutes, 50);
      expect(find.byIcon(NiyataIcons.checkCircleFill), findsOneWidget);
      await tester.scrollUntilVisible(find.text('50 min'), 150);
      await tester.pump();
      expect(find.text('50 min'), findsOneWidget);
      expect(find.text('10 min'), findsOneWidget);

      // Edit selected preset: updates displayed durations immediately.
      await tester.scrollUntilVisible(find.byIcon(NiyataIcons.edit), -150);
      await tester.pump();
      await tester.tap(find.byIcon(NiyataIcons.edit));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Deep Focus');
      await tester.tap(
        find
            .descendant(
              of: find.byType(NiyataDialog),
              matching: find.byIcon(NiyataIcons.add),
            )
            .first,
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Deep Focus'), findsOneWidget);
      expect(find.text('Deep Work'), findsNothing);
      expect(find.text('55 min'), findsOneWidget);

      // Delete preset with confirmation.
      await tester.tap(find.byIcon(NiyataIcons.delete));
      await tester.pumpAndSettle();
      expect(find.text('Delete preset?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Deep Focus'), findsNothing);
      expect(
        find.text(
          'No saved presets yet. Tap New to save a focus and break pair.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SettingsScreen gates Focus Presets when enforced without deleting saved presets or blocking Free duration steppers',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 4, 30);
      SharedPreferences.setMockInitialValues({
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

      final provider = _RevocablePlusProvider(now);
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

      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            featureAccessService: gate,
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Focus & Timer');
      await tester.scrollUntilVisible(find.text('Focus Presets (Plus)'), 200);
      await tester.pump();

      expect(find.text('Focus Presets (Plus)'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);
      expect(find.text('New'), findsNothing);
      expect(find.text('Deep Work'), findsOneWidget);

      // Tapping delete while locked shows the Plus prompt without deleting the preset.
      await tester.tap(find.byIcon(NiyataIcons.delete));
      await tester.pumpAndSettle();
      expect(find.text('Delete preset?'), findsNothing);
      expect(find.text('NIYATA PLUS'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      // Free Focus Duration stepper still works while presets are locked.
      await tester.scrollUntilVisible(find.text('Focus Duration'), 200);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Focus Duration'),
            matching: find.byType(NiyataListTile),
          ),
          matching: find.byIcon(NiyataIcons.add),
        ),
      );
      await tester.pump();
      expect(latestPrefs?.focusDurationMinutes, 30);

      // Granting Plus unlocks Focus Presets and preserves existing preset data.
      await entitlement.refresh(userId: 'user-plus');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Focus Presets'), -200);
      await tester.pump();
      expect(find.text('Focus Presets'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);

      // Revoking Plus re-locks without deleting saved presets.
      provider.isPlus = false;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pump();
      expect(find.text('Focus Presets (Plus)'), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);
    },
  );

  testWidgets(
    'NIYATA wordmark toggle defaults enabled, persists, and respects Plus gating',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final provider = _RevocablePlusProvider(now);
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final unGated = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: false,
      );
      addTearDown(() {
        unGated.dispose();
        entitlement.dispose();
      });

      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            featureAccessService: unGated,
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('NIYATA wordmark'), 200);
      await tester.pump();
      final wordmarkTile = find.ancestor(
        of: find.text('NIYATA wordmark'),
        matching: find.byType(NiyataListTile),
      );
      final switchFinder = find.descendant(
        of: wordmarkTile,
        matching: find.byType(NiyataSwitch),
      );
      expect(tester.widget<NiyataSwitch>(switchFinder).value, isTrue);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(latestPrefs?.showWordmark, isFalse);

      await PreferencesService().savePreferences(latestPrefs!);
      final persisted = await PreferencesService().loadPreferences();
      expect(persisted.showWordmark, isFalse);

      // Re-test with gating enforced for a non-Plus user: stays visible & locked.
      final gated = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(gated.dispose);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('gated-app'),
          home: SettingsScreen(
            key: const ValueKey('gated-settings'),
            featureAccessService: gated,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('NIYATA wordmark (Plus)'), 200);
      await tester.pump();
      final lockedTile = find.ancestor(
        of: find.text('NIYATA wordmark (Plus)'),
        matching: find.byType(NiyataListTile),
      );
      final lockedSwitch = find.descendant(
        of: lockedTile,
        matching: find.byType(NiyataSwitch),
      );
      expect(tester.widget<NiyataSwitch>(lockedSwitch).value, isTrue);
    },
  );

  testWidgets(
    'SettingsScreen manages Saved Appearance Profiles: create, apply, rename, update, manual edit, delete',
    (WidgetTester tester) async {
      AppPreferences currentPrefs = const AppPreferences(
        clockLayout: ClockLayout.editorial,
        clockFont: ClockFont.digital7,
        clockScale: 1.20,
        showDate: false,
        showSeconds: false,
        dateFormat: DateDisplayFormat.iso,
        showWordmark: false,
        focusDurationMinutes: 45,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            initialPreferences: currentPrefs,
            onPreferencesChanged: (prefs) => currentPrefs = prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Clock Appearance');
      await tester.scrollUntilVisible(
        find.text('SAVED APPEARANCE PROFILES'),
        200,
      );
      await tester.pump();
      expect(
        find.text(
          'No saved profiles yet. Tap Save to store your current clock appearance.',
        ),
        findsOneWidget,
      );

      // Open save dialog and verify empty-name validation.
      final headerRow = find.ancestor(
        of: find.text('SAVED APPEARANCE PROFILES'),
        matching: find.byType(SectionHeader),
      );
      await tester.tap(
        find.descendant(of: headerRow, matching: find.text('Save')),
      );
      await tester.pumpAndSettle();

      final dialog = find.byType(NiyataDialog);
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Save')),
      );
      await tester.pump();
      expect(find.text('Profile name cannot be empty.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Editorial');
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Save')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Editorial'), findsNWidgets(2));
      expect(find.text('ACTIVE'), findsOneWidget);

      // Rename profile preserves its appearance snapshot.
      await tester.tap(find.byTooltip('Profile actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Studio');
      await tester.tap(
        find.descendant(
          of: find.byType(NiyataDialog),
          matching: find.text('Save'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Studio'), findsOneWidget);

      // Manual appearance change clears active indicator without deleting profile.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(find.text('Show Seconds'), -200);
      await tester.pump();
      final secondsTile = find.ancestor(
        of: find.text('Show Seconds'),
        matching: find.byType(NiyataListTile),
      );
      await tester.tap(
        find.descendant(of: secondsTile, matching: find.byType(NiyataSwitch)),
      );
      await tester.pumpAndSettle();
      expect(currentPrefs.showSeconds, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Clock Appearance');
      await tester.scrollUntilVisible(find.text('Studio'), 200);
      await tester.pump();
      expect(find.text('ACTIVE'), findsNothing);

      // Apply saved profile restores its appearance coherently without touching focusMinutes.
      await tester.tap(find.text('Studio'));
      await tester.pumpAndSettle();
      expect(currentPrefs.clockLayout, ClockLayout.editorial);
      expect(currentPrefs.clockFont, ClockFont.digital7);
      expect(currentPrefs.showSeconds, isFalse);
      expect(currentPrefs.showWordmark, isFalse);
      expect(currentPrefs.focusDurationMinutes, 45);
      expect(find.text('ACTIVE'), findsOneWidget);

      // Delete profile after confirmation keeps current appearance intact.
      await tester.tap(find.byTooltip('Profile actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Studio'), findsNothing);
      expect(currentPrefs.clockLayout, ClockLayout.editorial);
    },
  );

  testWidgets(
    'SettingsScreen gates Saved Appearance Profiles when enforced and preserves profiles on expiry',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final saved = ClockAppearanceProfile.create(
        name: 'Minimal',
        appearance: const ClockAppearanceSnapshot(
          clockLayout: ClockLayout.classic,
          showDate: false,
          showSeconds: false,
        ),
        now: now,
        idGenerator: () => 'prof-1',
      );
      SharedPreferences.setMockInitialValues({
        'pref_clock_appearance_profiles_v1': jsonEncode([saved.toJson()]),
        'pref_selected_clock_appearance_profile_id': saved.id,
      });

      final provider = _RevocablePlusProvider(now)..isPlus = false;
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

      AppPreferences currentPrefs = const AppPreferences(
        clockLayout: ClockLayout.stacked,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            initialPreferences: currentPrefs,
            featureAccessService: gate,
            onPreferencesChanged: (prefs) => currentPrefs = prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openSection(tester, 'Clock Appearance');
      await tester.scrollUntilVisible(
        find.text('SAVED APPEARANCE PROFILES (PLUS)'),
        200,
      );
      await tester.pump();
      expect(find.text('SAVED APPEARANCE PROFILES (PLUS)'), findsOneWidget);
      expect(find.text('Minimal'), findsOneWidget);

      // Applying profile while locked shows the Plus prompt and does not alter appearance.
      await tester.tap(find.text('Minimal'));
      await tester.pumpAndSettle();
      expect(currentPrefs.clockLayout, ClockLayout.stacked);
      expect(find.text('NIYATA PLUS'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      // Free Clock Scale / Clock Layout controls remain usable while profiles are locked.
      await tester.scrollUntilVisible(find.text('Clock Layout'), -200);
      await tester.pump();
      await tester.tap(find.text('Compact (Plus)'));
      await tester.pumpAndSettle();
      // Selecting a locked Plus layout opens the Plus prompt without mutating layout.
      expect(find.text('Additional Clock Layouts'), findsOneWidget);
      expect(currentPrefs.clockLayout, ClockLayout.stacked);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      // Default Classic layout and App Font remain Free when gating is enforced.
      await tester.tap(find.text('Classic'));
      await tester.pump();
      expect(currentPrefs.clockLayout, ClockLayout.classic);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Display & Behavior');
      await tester.scrollUntilVisible(
        find.text('Show Milliseconds (Plus)'),
        200,
      );
      await tester.pump();
      expect(find.text('Show Milliseconds (Plus)'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSection(tester, 'Clock Appearance');

      // Granting Plus unlocks profiles and preserves saved data.
      provider.isPlus = true;
      await entitlement.refresh(userId: 'user-plus');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('SAVED APPEARANCE PROFILES'),
        200,
      );
      await tester.pump();
      expect(find.text('SAVED APPEARANCE PROFILES'), findsOneWidget);
      expect(find.text('Minimal'), findsOneWidget);

      // Unmount SettingsScreen and cancel FeatureAccessService's 72h expiry
      // timer before testWidgets verifies there are no pending timers.
      await tester.pumpWidget(const SizedBox.shrink());
      gate.dispose();
    },
  );

  testWidgets('FocusSettingsScreen surfaces preset save failures', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 22);
    final entitlement = PlusEntitlementService(
      provider: _StaticPlusProvider(now),
      cache: MemoryEntitlementCacheStore(),
      now: () => now,
    );
    await entitlement.refresh(userId: 'u1');
    final gate = FeatureAccessService(entitlementService: entitlement);
    final failingPrefs = PreferencesService(
      prefsProvider: () async => throw Exception('Disk full'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FocusSettingsScreen(
          initialPreferences: const AppPreferences(),
          onPreferencesChanged: (_) {},
          featureAccessService: gate,
          preferencesService: failingPrefs,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Failed Preset');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();

    expect(find.text('Could not save preset'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Failed Preset'), findsNothing);

    gate.dispose();
    entitlement.dispose();
  });

  testWidgets('ClockAppearanceSettingsScreen surfaces profile save failures', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 22);
    final entitlement = PlusEntitlementService(
      provider: _StaticPlusProvider(now),
      cache: MemoryEntitlementCacheStore(),
      now: () => now,
    );
    await entitlement.refresh(userId: 'u1');
    final gate = FeatureAccessService(entitlementService: entitlement);
    final failingPrefs = PreferencesService(
      prefsProvider: () async => throw Exception('Disk full'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ClockAppearanceSettingsScreen(
          initialPreferences: const AppPreferences(),
          onPreferencesChanged: (_) {},
          featureAccessService: gate,
          preferencesService: failingPrefs,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Save'), 200);
    await tester.ensureVisible(find.text('Save').first);
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Failed Profile');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();

    expect(find.text('Could not save profile'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Failed Profile'), findsNothing);

    gate.dispose();
    entitlement.dispose();
  });

  testWidgets(
    'FocusSettingsScreen renders max-length preset name cleanly on narrow scaled viewport',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;

      final now = DateTime.utc(2026, 12, 22);
      final longName = 'A' * FocusPreset.maxNameLength;
      SharedPreferences.setMockInitialValues({
        'pref_focus_presets_v1': jsonEncode([
          FocusPreset.create(
            name: longName,
            focusMinutes: 50,
            breakMinutes: 10,
            now: now,
            idGenerator: () => 'preset-long',
          ).toJson(),
        ]),
      });

      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      await entitlement.refresh(userId: 'u1');
      final gate = FeatureAccessService(entitlementService: entitlement);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.6),
          ),
          child: MaterialApp(
            home: FocusSettingsScreen(
              initialPreferences: const AppPreferences(),
              onPreferencesChanged: (_) {},
              featureAccessService: gate,
              preferencesService: PreferencesService(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(longName), findsOneWidget);
      expect(tester.takeException(), isNull);

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'ClockAppearanceSettingsScreen enforces max-length profile name in save dialog',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 22);
      final longName = 'B' * ClockAppearanceProfile.maxNameLength;
      SharedPreferences.setMockInitialValues({});

      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      await entitlement.refresh(userId: 'u1');
      final gate = FeatureAccessService(entitlementService: entitlement);

      await tester.pumpWidget(
        MaterialApp(
          home: ClockAppearanceSettingsScreen(
            initialPreferences: const AppPreferences(),
            onPreferencesChanged: (_) {},
            featureAccessService: gate,
            preferencesService: PreferencesService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('SAVED APPEARANCE PROFILES'),
        300,
      );
      await tester.pumpAndSettle();

      final headerRow = find.ancestor(
        of: find.text('SAVED APPEARANCE PROFILES'),
        matching: find.byType(SectionHeader),
      );
      await tester.tap(
        find.descendant(of: headerRow, matching: find.text('Save')),
      );
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.maxLength, ClockAppearanceProfile.maxNameLength);

      await tester.enterText(find.byType(TextField), '${longName}EXTRA');
      await tester.tap(
        find.descendant(
          of: find.byType(NiyataDialog),
          matching: find.text('Save'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text(longName), 200);
      await tester.pumpAndSettle();

      expect(find.text(longName), findsOneWidget);
      expect(find.text('${longName}EXTRA'), findsNothing);
      expect(tester.takeException(), isNull);

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'ClockAppearanceSettingsScreen renders max-length profile name cleanly on narrow scaled viewport',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;

      final now = DateTime.utc(2026, 12, 22);
      final longName = 'B' * ClockAppearanceProfile.maxNameLength;
      SharedPreferences.setMockInitialValues({
        'pref_clock_appearance_profiles_v1': jsonEncode([
          ClockAppearanceProfile.create(
            name: longName,
            appearance: const ClockAppearanceSnapshot(),
            now: now,
            idGenerator: () => 'prof-long',
          ).toJson(),
        ]),
      });

      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      await entitlement.refresh(userId: 'u1');
      final gate = FeatureAccessService(entitlementService: entitlement);

      await tester.pumpWidget(
        MaterialApp(
          home: ClockAppearanceSettingsScreen(
            initialPreferences: const AppPreferences(),
            onPreferencesChanged: (_) {},
            featureAccessService: gate,
            preferencesService: PreferencesService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text(longName), 300);
      await tester.pumpAndSettle();

      expect(find.text(longName), findsOneWidget);
      expect(tester.takeException(), isNull);

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'AboutPrivacySettingsScreen reverts analytics switch and surfaces error on save failure',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 22);
      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(entitlementService: entitlement);
      final failingPrefs = PreferencesService(
        prefsProvider: () async => throw Exception('Disk full'),
      );
      final measurement = MeasurementService(preferencesService: failingPrefs);

      var callbackCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: AboutPrivacySettingsScreen(
            measurementService: measurement,
            featureAccessService: gate,
            initialAnalyticsOptedOut: false,
            onAnalyticsOptOutChanged: (_) => callbackCalled = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<NiyataSwitch>(find.byType(NiyataSwitch)).value,
        isTrue,
      );

      await tester.tap(find.byType(NiyataSwitch));
      await tester.pumpAndSettle();

      expect(find.text('Could not update preference'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(callbackCalled, isFalse);
      expect(
        tester.widget<NiyataSwitch>(find.byType(NiyataSwitch)).value,
        isTrue,
      );

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'SettingsScreen reverts ordinary preference and surfaces error on save failure',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 22);
      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(entitlementService: entitlement);
      final failingPrefs = PreferencesService(
        prefsProvider: () async => throw Exception('Disk full'),
      );

      AppPreferences? latestPrefs;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            initialPreferences: const AppPreferences(keepScreenAwake: true),
            onPreferencesChanged: (prefs) => latestPrefs = prefs,
            featureAccessService: gate,
            preferencesService: failingPrefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<NiyataSwitch>(find.byType(NiyataSwitch)).value,
        isTrue,
      );

      await tester.tap(find.byType(NiyataSwitch));
      await tester.pumpAndSettle();

      expect(find.text('Could not save setting'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<NiyataSwitch>(find.byType(NiyataSwitch)).value,
        isTrue,
      );
      expect(latestPrefs?.keepScreenAwake, isTrue);

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'Sub-screens and AppTheme.appFontNotifier revert when savePreferences fails',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 22);
      final entitlement = PlusEntitlementService(
        provider: _StaticPlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(entitlementService: entitlement);
      final failingPrefs = PreferencesService(
        prefsProvider: () async => throw Exception('Disk full'),
      );
      AppTheme.appFontNotifier.value = AppFont.inter;

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            initialPreferences: const AppPreferences(appFont: AppFont.inter),
            featureAccessService: gate,
            preferencesService: failingPrefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clock Appearance'));
      await tester.pumpAndSettle();

      final appFontChip = find.descendant(
        of: find.ancestor(
          of: find.text('App Font'),
          matching: find.byType(SettingsChipSelectorCard<AppFont>),
        ),
        matching: find.text('Space Grotesk'),
      );
      await tester.ensureVisible(appFontChip);
      await tester.tap(appFontChip);
      await tester.pumpAndSettle();

      expect(find.text('Could not save setting'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(AppTheme.appFontNotifier.value, AppFont.inter);

      gate.dispose();
      entitlement.dispose();
    },
  );

  testWidgets(
    'showClockFormatSheet passes shared authService to PlusOverviewScreen',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 22);
      final entitlement = PlusEntitlementService(
        provider: _FreePlusProvider(now),
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        enforceGating: true,
      );
      final sharedAuth = AuthService(config: const AppConfig());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showClockFormatSheet(
                  context: context,
                  initialPreferences: const AppPreferences(),
                  onPreferencesChanged: (_) {},
                  featureAccessService: gate,
                  authService: sharedAuth,
                ),
                child: const Text('Open Format'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Format'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('MS'));
      await tester.pumpAndSettle();

      final viewPlusFinder = find.text('View NIYATA Plus');
      expect(viewPlusFinder, findsOneWidget);
      await tester.tap(viewPlusFinder);
      await tester.pumpAndSettle();

      final plusScreen = tester.widget<PlusOverviewScreen>(
        find.byType(PlusOverviewScreen),
      );
      expect(identical(plusScreen.authService, sharedAuth), isTrue);

      sharedAuth.dispose();
      gate.dispose();
      entitlement.dispose();
    },
  );
}

class _FreePlusProvider implements EntitlementProvider {
  final DateTime now;
  _FreePlusProvider(this.now);

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async {
    return EntitlementSnapshot.free(userId: userId, fetchedAt: now);
  }
}

class _RevocablePlusProvider implements EntitlementProvider {
  final DateTime now;
  bool isPlus = true;

  _RevocablePlusProvider(this.now);

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async {
    if (!isPlus) {
      return EntitlementSnapshot(
        state: EntitlementStateKind.free,
        userId: userId,
        status: EntitlementStatus.revoked,
        source: EntitlementSource.backend,
        fetchedAt: now,
      );
    }
    return EntitlementSnapshot(
      state: EntitlementStateKind.plus,
      userId: userId,
      status: EntitlementStatus.active,
      source: EntitlementSource.backend,
      fetchedAt: now,
    );
  }
}

class _StaticPlusProvider implements EntitlementProvider {
  final DateTime now;
  _StaticPlusProvider(this.now);

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async {
    return EntitlementSnapshot(
      state: EntitlementStateKind.plus,
      userId: userId,
      status: EntitlementStatus.active,
      source: EntitlementSource.backend,
      fetchedAt: now,
    );
  }
}
