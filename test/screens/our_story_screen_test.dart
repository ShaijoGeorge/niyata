import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/screens/settings/legal_screen.dart';
import 'package:niyata/screens/settings/our_story_screen.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/services/measurement_service.dart';

void main() {
  testWidgets(
    'SettingsScreen shows About section above Account & Plus and opens OurStoryScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(brightness: Brightness.dark),
          home: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('ABOUT'), 200);
      await tester.pumpAndSettle();
      final aboutTop = tester.getTopLeft(find.text('ABOUT')).dy;

      await tester.scrollUntilVisible(find.text('ACCOUNT & PLUS'), 200);
      await tester.pumpAndSettle();
      final accountPlusTop = tester.getTopLeft(find.text('ACCOUNT & PLUS')).dy;

      expect(aboutTop, lessThan(accountPlusTop));

      await tester.ensureVisible(find.text('Our Story'));
      await tester.tap(find.text('Our Story'));
      await tester.pumpAndSettle();

      expect(find.byType(OurStoryScreen), findsOneWidget);
      expect(find.text('Zero recipes.\nAll focus.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'OurStoryScreen renders story with integrated developer sign-off',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(brightness: Brightness.dark),
          home: const OurStoryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Zero recipes.\nAll focus.'), findsOneWidget);
      expect(find.text('DEVELOPER'), findsNothing);
      expect(find.text('v1.0'), findsNothing);
      expect(find.text('v2.0'), findsNothing);
      expect(find.text('LinkedIn'), findsNothing);

      await tester.scrollUntilVisible(
        find.text("Put the distractions away. Let's cook."),
        200,
      );
      expect(
        find.text("Put the distractions away. Let's cook."),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('Quiet the noise.\nDo the work that matters.'),
        200,
      );
      expect(
        find.text('Quiet the noise.\nDo the work that matters.'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(find.text('Shaijo George'), 200);
      expect(find.text('Shaijo George'), findsOneWidget);
      expect(find.text("See what else I'm cooking"), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Website coming soon'), 200);
      expect(find.text('Website coming soon'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(LegalConstants.supportEmail),
        200,
      );
      expect(find.text(LegalConstants.supportEmail), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'OurStoryScreen renders cleanly in light theme, large text, and landscape',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(brightness: Brightness.light),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(844, 390),
              textScaler: TextScaler.linear(1.8),
            ),
            child: OurStoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text(LegalConstants.supportEmail),
        300,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SettingsScreen displays app version at bottom', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: NiyataDesignTheme.buildThemeData(brightness: Brightness.dark),
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final versionText = 'Niyata v${MeasurementService.defaultAppVersion}';
    await tester.scrollUntilVisible(find.text(versionText), 200);
    expect(find.text(versionText), findsOneWidget);
  });
}
