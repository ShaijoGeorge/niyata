import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/services/share_service.dart';

void main() {
  test(
    'shareNiyata attaches banner PNG, text, and sharePositionOrigin',
    () async {
      ShareParams? captured;
      const origin = Rect.fromLTWH(10, 20, 300, 56);
      final fakePng = Uint8List.fromList([137, 80, 78, 71]);

      await ShareService.shareNiyata(
        sharePositionOrigin: origin,
        assetLoader: (_) async => ByteData.sublistView(fakePng),
        shareHandler: (params) async {
          captured = params;
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      expect(captured, isNotNull);
      expect(captured!.text, ShareService.shareText);
      expect(captured!.sharePositionOrigin, origin);
      expect(captured!.files, hasLength(1));
      expect(captured!.files!.single.mimeType, 'image/png');
      expect(captured!.fileNameOverrides, [ShareService.bannerFileName]);
      expect(await captured!.files!.single.readAsBytes(), fakePng);
    },
  );

  test(
    'shareNiyata falls back to text only when banner loading fails',
    () async {
      ShareParams? captured;
      const origin = Rect.fromLTWH(10, 20, 300, 56);

      await ShareService.shareNiyata(
        sharePositionOrigin: origin,
        assetLoader: (_) async => throw Exception('asset missing'),
        shareHandler: (params) async {
          captured = params;
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      expect(captured, isNotNull);
      expect(captured!.text, ShareService.shareText);
      expect(captured!.files, isNull);
      expect(captured!.sharePositionOrigin, origin);
    },
  );

  testWidgets('SettingsScreen displays Share Niyata tile in About section', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: NiyataDesignTheme.buildThemeData(brightness: Brightness.dark),
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Share Niyata'), 200);
    await tester.pumpAndSettle();

    expect(find.text('Share Niyata'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
