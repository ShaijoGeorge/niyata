import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/widgets/plus_lock_prompt.dart';

void main() {
  testWidgets(
    'showPlusFeaturePrompt renders each Plus feature, supports dismiss and View Plus',
    (WidgetTester tester) async {
      for (final info in PlusFeatureInfo.all) {
        var viewedPlus = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showPlusFeaturePrompt(
                    context: context,
                    feature: info.feature,
                    onViewPlus: () => viewedPlus = true,
                  ),
                  child: const Text('Open Prompt'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Prompt'));
        await tester.pumpAndSettle();

        expect(find.text('NIYATA PLUS'), findsOneWidget);
        expect(find.text(info.title), findsOneWidget);
        expect(find.textContaining(info.lockMessage), findsOneWidget);
        expect(find.text('Not now'), findsOneWidget);
        expect(find.text('View NIYATA Plus'), findsOneWidget);

        await tester.tap(find.text('Not now'));
        await tester.pumpAndSettle();
        expect(find.text(info.title), findsNothing);
        expect(viewedPlus, isFalse);

        await tester.tap(find.text('Open Prompt'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('View NIYATA Plus'));
        await tester.pumpAndSettle();
        expect(viewedPlus, isTrue);
      }
    },
  );
}
