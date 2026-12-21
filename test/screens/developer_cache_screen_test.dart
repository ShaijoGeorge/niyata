import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/screens/settings/about_privacy_settings_screen.dart';
import 'package:niyata/screens/settings/developer_cache_screen.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/measurement_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'DeveloperCacheScreen is accessible via 5 taps on version footer in AboutPrivacySettingsScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'pref_clock_format': 'h24'});
      final entitlement = PlusEntitlementService(
        cache: MemoryEntitlementCacheStore(),
      );
      final gate = FeatureAccessService(entitlementService: entitlement);
      addTearDown(() {
        gate.dispose();
        entitlement.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: AboutPrivacySettingsScreen(
            measurementService: MeasurementService(),
            featureAccessService: gate,
            initialAnalyticsOptedOut: false,
            onAnalyticsOptOutChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final versionFinder = find.text('Niyata v2.0.0');
      expect(versionFinder, findsOneWidget);

      for (int i = 0; i < 4; i++) {
        await tester.tap(versionFinder);
        await tester.pump();
        expect(find.byType(DeveloperCacheScreen), findsNothing);
      }

      await tester.tap(versionFinder);
      await tester.pumpAndSettle();
      expect(find.byType(DeveloperCacheScreen), findsOneWidget);
    },
  );

  testWidgets(
    'DeveloperCacheScreen lists keys, redacts sensitive keys, and clears targeted cache',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'entitlement_cache_v1_user1': '{"status":"active"}',
        'pref_clock_format': 'h24',
        'supabase.auth.token': 'secret-token-value',
      });

      await tester.pumpWidget(const MaterialApp(home: DeveloperCacheScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('3 keys ·'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('entitlement_cache_v1_user1'),
        200,
      );
      expect(find.text('entitlement_cache_v1_user1'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('pref_clock_format'), 200);
      expect(find.text('pref_clock_format'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('[REDACTED]'), 200);
      expect(find.text('[REDACTED]'), findsOneWidget);
      expect(find.text('secret-token-value'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Clear Entitlement Cache'),
        -200,
      );
      await tester.tap(find.text('Clear Entitlement Cache'));
      await tester.pumpAndSettle();
      expect(find.text('Clear entitlement cache?'), findsOneWidget);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.textContaining('2 keys ·'), -200);
      expect(find.textContaining('2 keys ·'), findsOneWidget);
      expect(find.text('entitlement_cache_v1_user1'), findsNothing);
      await tester.scrollUntilVisible(find.text('pref_clock_format'), 200);
      expect(find.text('pref_clock_format'), findsOneWidget);
    },
  );
}
