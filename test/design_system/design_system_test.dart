import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:niyata/app/app_theme.dart';
import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/design_system/showcase/design_system_showcase.dart';
import 'package:niyata/models/app_preferences.dart';

void main() {
  group('Tokens and NiyataDesignTheme', () {
    test('spacing follows 4-point scale and touch target meets 48dp', () {
      const s = NiyataSpacing.standard;
      expect(s.xxs, 4.0);
      expect(s.xs, 8.0);
      expect(s.sm, 12.0);
      expect(s.md, 16.0);
      expect(s.lg, 20.0);
      expect(s.xl, 24.0);
      expect(s.xxl, 32.0);
      expect(s.minTouchTarget, greaterThanOrEqualTo(48.0));
      expect(NiyataRadii.concentric(20, 8), 12.0);
    });

    test('theme registers all ThemeExtensions and disables ripples', () {
      final theme = NiyataDesignTheme.buildThemeData(
        appFont: AppFont.spaceGrotesk,
      );

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(theme.splashFactory, NoSplash.splashFactory);
      expect(theme.highlightColor, Colors.transparent);
      expect(theme.extension<NiyataColors>(), isNotNull);
      expect(theme.extension<NiyataTypography>()?.fontFamily, 'SpaceGrotesk');
      expect(theme.extension<NiyataSpacing>(), isNotNull);
      expect(theme.extension<NiyataRadii>(), isNotNull);
      expect(theme.extension<NiyataMotion>(), isNotNull);
      expect(AppTheme.appFontNotifier.value, AppFont.inter);
    });

    test('light theme provides E-Ink token parity', () {
      final light = NiyataDesignTheme.buildThemeData(
        brightness: Brightness.light,
      );
      final colors = light.extension<NiyataColors>()!;
      expect(colors.bgCanvas, const Color(0xFFF7F7F5));
      expect(colors.inkPrimary, const Color(0xFF0D0D0D));
      expect(colors.accentSolid, const Color(0xFF000000));
    });
  });

  group('Core Niyata Components', () {
    testWidgets('NiyataCard and NiyataGroup render without BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: const Scaffold(
            body: Column(
              children: [
                NiyataCard(child: Text('Surface Card')),
                NiyataGroup(
                  children: [
                    NiyataListTile(title: 'Row 1', trailingValue: '25 MIN'),
                    NiyataListTile(title: 'Row 2', showChevron: true),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Surface Card'), findsOneWidget);
      expect(find.text('Row 1'), findsOneWidget);
      expect(find.text('25 MIN'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NiyataButton handles normal, disabled, and loading states', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: Scaffold(
            body: Column(
              children: [
                NiyataButton(label: 'Primary', onPressed: () => taps++),
                const NiyataButton(label: 'Disabled', onPressed: null),
                NiyataButton(
                  label: 'Loading',
                  isLoading: true,
                  onPressed: () => taps++,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Primary'));
      await tester.tap(find.text('Disabled'));
      await tester.tap(find.text('Loading'));
      await tester.pump();

      expect(taps, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('NiyataSwitch, NiyataSegmentedBar, and NiyataOtpField work', (
      WidgetTester tester,
    ) async {
      bool toggled = false;
      int selected = 0;
      final otpController = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Column(
                  children: [
                    NiyataSwitch(
                      value: toggled,
                      onChanged: (v) => setState(() => toggled = v),
                    ),
                    NiyataSegmentedBar<int>(
                      selectedValue: selected,
                      segments: const [
                        NiyataSegment(value: 0, label: 'A'),
                        NiyataSegment(value: 1, label: 'B'),
                      ],
                      onChanged: (v) => setState(() => selected = v),
                    ),
                    NiyataOtpField(controller: otpController),
                  ],
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.byType(NiyataSwitch));
      await tester.tap(find.text('B'));
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();

      expect(toggled, isTrue);
      expect(selected, 1);
      expect(otpController.text, '123456');
      otpController.dispose();
    });

    testWidgets('GoogleGIcon renders cleanly in monochrome', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: const Scaffold(body: Center(child: GoogleGIcon(size: 18))),
        ),
      );
      expect(find.byType(GoogleGIcon), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DesignSystemShowcase renders cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: DesignSystemShowcase()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('NIYATA INSTRUMENT'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
