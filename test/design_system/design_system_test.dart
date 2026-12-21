import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:niyata/app/app_theme.dart';
import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/design_system/showcase/design_system_showcase.dart';
import 'package:niyata/models/app_preferences.dart';

void main() {
  group('Tokens and NiyataDesignTheme', () {
    test('spacing follows 4-point scale and touch target meets 48dp', () {
      expect(NiyataSpacing.xxs, 4.0);
      expect(NiyataSpacing.xs, 8.0);
      expect(NiyataSpacing.sm, 12.0);
      expect(NiyataSpacing.md, 16.0);
      expect(NiyataSpacing.lg, 20.0);
      expect(NiyataSpacing.xl, 24.0);
      expect(NiyataSpacing.xxl, 32.0);
      expect(NiyataSpacing.xxxl, 40.0);
      expect(NiyataSpacing.huge, 48.0);
      expect(NiyataSpacing.minTouchTarget, greaterThanOrEqualTo(48.0));
    });

    test(
      'theme builds dark defaults with requested AppFont and stays isolated from AppTheme',
      () {
        final originalBackground = AppTheme.background;
        final theme = NiyataDesignTheme.buildThemeData(
          appFont: AppFont.spaceGrotesk,
        );

        expect(theme.brightness, Brightness.dark);
        expect(theme.scaffoldBackgroundColor, NiyataColors.background);
        expect(theme.textTheme.displayLarge?.fontFamily, 'SpaceGrotesk');
        expect(theme.textTheme.bodyLarge?.fontFamily, 'SpaceGrotesk');
        expect(AppTheme.background, originalBackground);
        expect(AppTheme.appFontNotifier.value, AppFont.inter);
      },
    );
  });

  group('GlassSurface and GlassCard', () {
    testWidgets('renders with and without BackdropFilter and custom radius', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: const Scaffold(
            body: Column(
              children: [
                GlassSurface(
                  enableBlur: false,
                  borderRadius: NiyataRadii.small,
                  child: Text('No Blur'),
                ),
                GlassCard(
                  variant: GlassCardVariant.elevated,
                  enableBlur: true,
                  child: Text('With Blur'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('No Blur'), findsOneWidget);
      expect(find.text('With Blur'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Buttons', () {
    testWidgets('GlassButton handles normal, disabled, and loading states', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: Scaffold(
            body: Column(
              children: [
                GlassButton(label: 'Primary', onPressed: () => taps++),
                GlassButton(
                  label: 'Disabled',
                  variant: GlassButtonVariant.secondary,
                  onPressed: null,
                ),
                GlassButton(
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
      await tester.pump();
      expect(taps, 1);

      await tester.tap(find.text('Disabled'));
      await tester.tap(find.text('Loading'));
      await tester.pump();
      expect(taps, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('GlassIconButton triggers callback and enforces 48dp size', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: Scaffold(
            body: GlassIconButton(
              icon: Icons.tune,
              tooltip: 'Tune',
              onPressed: () => taps++,
            ),
          ),
        ),
      );

      final size = tester.getSize(find.byType(GlassIconButton));
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));

      await tester.tap(find.byIcon(Icons.tune));
      expect(taps, 1);
    });
  });

  group('GlassNavigationBar', () {
    testWidgets('updates selection and exposes accessibility semantics', (
      WidgetTester tester,
    ) async {
      int selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: NiyataDesignTheme.buildThemeData(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                bottomNavigationBar: GlassNavigationBar(
                  selectedIndex: selected,
                  onSelected: (i) => setState(() => selected = i),
                  items: const [
                    GlassNavItem(
                      icon: Icons.access_time,
                      label: 'Clock',
                      semanticLabel: 'Clock destination',
                    ),
                    GlassNavItem(
                      icon: Icons.timer,
                      label: 'Focus',
                      semanticLabel: 'Focus destination',
                    ),
                    GlassNavItem(
                      icon: Icons.person,
                      label: 'Account',
                      semanticLabel: 'Account destination',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      expect(find.bySemanticsLabel('Clock destination'), findsOneWidget);
      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });
  });

  group('Controls', () {
    testWidgets(
      'GlassSwitch, GlassSlider, and GlassTextField respond to input',
      (WidgetTester tester) async {
        bool switched = false;
        double sliderVal = 0.2;
        String? errorText;

        await tester.pumpWidget(
          MaterialApp(
            theme: NiyataDesignTheme.buildThemeData(),
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Column(
                    children: [
                      GlassSwitch(
                        value: switched,
                        onChanged: (v) => setState(() => switched = v),
                      ),
                      GlassSlider(
                        value: sliderVal,
                        onChanged: (v) => setState(() => sliderVal = v),
                      ),
                      GlassTextField(
                        labelText: 'Name',
                        errorText: errorText,
                        onChanged: (v) => setState(
                          () => errorText = v.isEmpty ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.byType(Switch));
        await tester.pump();
        expect(switched, isTrue);

        await tester.drag(find.byType(Slider), const Offset(100, 0));
        await tester.pump();
        expect(sliderVal, greaterThan(0.2));

        await tester.enterText(find.byType(TextField), 'Focus');
        await tester.pump();
        expect(find.text('Required'), findsNothing);

        await tester.enterText(find.byType(TextField), '');
        await tester.pump();
        expect(find.text('Required'), findsOneWidget);
      },
    );
  });

  group('Dialogs and Bottom Sheets', () {
    testWidgets(
      'showGlassDialog and showGlassBottomSheet present and dismiss',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: NiyataDesignTheme.buildThemeData(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    GlassButton(
                      label: 'Dialog',
                      onPressed: () => showGlassDialog<void>(
                        context: context,
                        builder: (ctx) => GlassDialog(
                          title: 'Confirm Action',
                          description: 'Proceed with test?',
                          actions: [
                            GlassButton(
                              label: 'Close Dialog',
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GlassButton(
                      label: 'Sheet',
                      onPressed: () => showGlassBottomSheet<void>(
                        context: context,
                        builder: (ctx) => GlassBottomSheet(
                          title: 'Options Sheet',
                          child: GlassButton(
                            label: 'Close Sheet',
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Dialog'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Action'), findsOneWidget);
        await tester.tap(find.text('Close Dialog'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Action'), findsNothing);

        await tester.tap(find.text('Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Options Sheet'), findsOneWidget);
        await tester.tap(find.text('Close Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Options Sheet'), findsNothing);
      },
    );
  });

  group('Design System Showcase', () {
    testWidgets('NiyataDesignSystemApp renders and supports navigation', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const NiyataDesignSystemApp());
      await tester.pumpAndSettle();

      expect(find.text('NIYATA Design System'), findsOneWidget);
      expect(find.text('Quiet Luxury, Digital Precision'), findsOneWidget);

      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Active Destination: Focus'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Active Destination: Focus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
