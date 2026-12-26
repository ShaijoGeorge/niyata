import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/models/feedback_models.dart';
import 'package:niyata/screens/feedback/feedback_form_screen.dart';
import 'package:niyata/screens/feedback/feedback_hub_screen.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/services/feedback_attachment_picker.dart';
import 'package:niyata/services/feedback_service.dart';

class _StubFeedbackTransport implements FeedbackTransport {
  final List<FeedbackSubmissionPayload> calls = [];
  Future<FeedbackSubmissionResult> Function(FeedbackSubmissionPayload)? handler;

  @override
  Future<FeedbackSubmissionResult> submit(
    FeedbackSubmissionPayload payload,
  ) async {
    calls.add(payload);
    if (handler != null) {
      return handler!(payload);
    }
    return FeedbackSubmissionResult(
      submissionId: '11111111-2222-4333-8444-555555555555',
      feedbackType: payload.type,
      status: 'new',
    );
  }
}

class _StubAttachmentPicker implements FeedbackAttachmentPicker {
  Future<FeedbackAttachment?> Function()? handler;

  @override
  Future<FeedbackAttachment?> pickScreenshot() async {
    if (handler != null) return handler!();
    return null;
  }
}

Uint8List _valid1x1Png() {
  return Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, // IDAT
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, // IEND
    0x42, 0x60, 0x82,
  ]);
}

void main() {
  testWidgets(
    'Settings -> Help & Support -> Feedback opens Feedback Hub with 3 categories',
    (WidgetTester tester) async {
      final transport = _StubFeedbackTransport();
      final service = FeedbackService(
        transport: transport,
        appVersion: '2.0.0',
        platformProvider: () => 'windows',
      );

      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(feedbackService: service)),
      );
      await tester.pump();

      await tester.scrollUntilVisible(find.text('Feedback'), 200);
      await tester.ensureVisible(find.text('Feedback'));
      await tester.pumpAndSettle();

      expect(find.text('HELP & SUPPORT'), findsOneWidget);
      await tester.tap(find.text('Feedback'));
      await tester.pumpAndSettle();

      expect(find.byType(FeedbackHubScreen), findsOneWidget);
      expect(find.text('Report an Issue'), findsOneWidget);
      expect(find.text('General Feedback'), findsOneWidget);
      expect(find.text('Share an Idea'), findsOneWidget);
    },
  );

  testWidgets(
    'Feedback Hub navigates to each category form with constrained desktop layout',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = FeedbackService(
        transport: _StubFeedbackTransport(),
        appVersion: '2.0.0',
        platformProvider: () => 'windows',
      );

      await tester.pumpWidget(
        MaterialApp(home: FeedbackHubScreen(feedbackService: service)),
      );
      await tester.pumpAndSettle();

      for (final type in FeedbackType.values) {
        await tester.tap(find.text(type.title));
        await tester.pumpAndSettle();
        expect(find.byType(FeedbackFormScreen), findsOneWidget);
        expect(find.text(type.formIntroduction), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'Validates empty fields, invalid email, prevents duplicate submit, and handles failure + retry',
    (WidgetTester tester) async {
      final transport = _StubFeedbackTransport();
      final service = FeedbackService(
        transport: transport,
        appVersion: '2.0.0',
        platformProvider: () => 'android',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackFormScreen(
            type: FeedbackType.idea,
            feedbackService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Empty submit shows validation errors
      await tester.tap(find.text('Submit Feedback'));
      await tester.pump();
      expect(find.text('Please enter a title for your idea.'), findsOneWidget);
      expect(find.text('Please describe your idea.'), findsOneWidget);
      expect(transport.calls, isEmpty);

      // Fill required fields + invalid email
      await tester.enterText(find.byType(TextField).at(0), 'Ambient chime');
      await tester.enterText(
        find.byType(TextField).at(1),
        'Add a soft bell option for focus end.',
      );
      await tester.enterText(find.byType(TextField).at(2), 'bad-email');
      await tester.tap(find.text('Submit Feedback'));
      await tester.pump();
      expect(
        find.text('Please enter a valid email address or leave this blank.'),
        findsOneWidget,
      );
      expect(transport.calls, isEmpty);

      // Fix email and simulate slow network failure
      await tester.enterText(find.byType(TextField).at(2), 'user@example.com');
      final completer = Completer<FeedbackSubmissionResult>();
      transport.handler = (_) => completer.future;

      await tester.tap(find.text('Submit Feedback'));
      await tester.pump();

      // Duplicate tap while in progress must be ignored
      await tester.tap(find.text('Sending...'));
      await tester.pump();
      expect(transport.calls.length, 1);

      completer.completeError(
        const FeedbackSubmissionException(
          'No internet connection. Your message has been kept so you can retry.',
          isRetryable: true,
        ),
      );
      await tester.pumpAndSettle();

      // Error shown and user input preserved
      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(find.text('Ambient chime'), findsOneWidget);
      expect(
        find.text('Add a soft bell option for focus end.'),
        findsOneWidget,
      );

      // Retry succeeds and clears form
      transport.handler = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(transport.calls.length, 2);
      expect(find.text('Thank you'), findsOneWidget);
      expect(find.text('REF 11111111'), findsOneWidget);
    },
  );

  testWidgets(
    'Server-side validation failure preserves input and does not show success',
    (WidgetTester tester) async {
      final transport = _StubFeedbackTransport()
        ..handler = (_) async {
          throw const FeedbackSubmissionException(
            'Message exceeds maximum length.',
            statusCode: 400,
            isRetryable: false,
            isValidationError: true,
          );
        };
      final service = FeedbackService(
        transport: transport,
        appVersion: '2.0.0',
        platformProvider: () => 'windows',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackFormScreen(
            type: FeedbackType.general,
            feedbackService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(1), 'Helpful timer');
      await tester.tap(find.text('Submit Feedback'));
      await tester.pumpAndSettle();

      expect(find.text('Message exceeds maximum length.'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.text('Helpful timer'), findsOneWidget);
      expect(find.text('Thank you'), findsNothing);
    },
  );

  testWidgets(
    'Issue report supports optional screenshot select, cancel, error, and remove',
    (WidgetTester tester) async {
      final transport = _StubFeedbackTransport();
      final picker = _StubAttachmentPicker();
      final service = FeedbackService(
        transport: transport,
        appVersion: '2.0.0',
        platformProvider: () => 'android',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackFormScreen(
            type: FeedbackType.issue,
            feedbackService: service,
            attachmentPicker: picker,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Cancel selection leaves no error and no attachment
      picker.handler = () async => null;
      await tester.scrollUntilVisible(
        find.text('Attach Screenshot (optional)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Attach Screenshot (optional)'));
      await tester.pumpAndSettle();
      expect(find.text('Attach Screenshot (optional)'), findsOneWidget);

      // 2. Picker error shows message gracefully
      picker.handler = () async => throw const FeedbackAttachmentException(
        'Screenshot is larger than 2 MB.',
      );
      await tester.tap(find.text('Attach Screenshot (optional)'));
      await tester.pumpAndSettle();
      expect(find.text('Screenshot is larger than 2 MB.'), findsOneWidget);

      // 3. Valid screenshot shows preview + Remove button
      picker.handler = () async => FeedbackAttachment(
        bytes: _valid1x1Png(),
        mimeType: 'image/png',
        displayName: 'glitch.png',
      );
      await tester.tap(find.text('Attach Screenshot (optional)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('glitch.png'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);

      // 4. Remove clears attachment
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.textContaining('glitch.png'), findsNothing);
      expect(find.text('Attach Screenshot (optional)'), findsOneWidget);

      // 5. Issue submits cleanly without attachment
      await tester.scrollUntilVisible(
        find.byType(TextField).at(0),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField).at(0), 'Clock alignment');
      await tester.enterText(
        find.byType(TextField).at(1),
        'Seconds slightly clipped on small window.',
      );
      await tester.tap(find.text('Submit Feedback'));
      await tester.pumpAndSettle();

      expect(transport.calls.length, 1);
      expect(transport.calls.first.attachment, isNull);
      expect(find.text('Thank you'), findsOneWidget);
    },
  );
}
