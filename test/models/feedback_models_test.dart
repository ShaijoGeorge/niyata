import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/feedback_models.dart';

void main() {
  group('FeedbackType', () {
    test('maps to and from API values', () {
      expect(FeedbackType.general.apiValue, 'general');
      expect(FeedbackType.issue.apiValue, 'issue');
      expect(FeedbackType.idea.apiValue, 'idea');

      expect(FeedbackType.fromApiValue('general'), FeedbackType.general);
      expect(FeedbackType.fromApiValue(' ISSUE '), FeedbackType.issue);
      expect(FeedbackType.fromApiValue('Idea'), FeedbackType.idea);
      expect(FeedbackType.fromApiValue('unknown'), isNull);
      expect(FeedbackType.fromApiValue(null), isNull);
    });

    test('distinguishes subject requirement per category', () {
      expect(FeedbackType.general.isSubjectRequired, isFalse);
      expect(FeedbackType.issue.isSubjectRequired, isTrue);
      expect(FeedbackType.idea.isSubjectRequired, isTrue);
    });
  });

  group('isValidFeedbackEmail', () {
    test('accepts empty or valid emails and rejects malformed ones', () {
      expect(isValidFeedbackEmail(''), isTrue);
      expect(isValidFeedbackEmail('   '), isTrue);
      expect(isValidFeedbackEmail('user@example.com'), isTrue);
      expect(isValidFeedbackEmail('first.last+tag@sub.domain.co'), isTrue);

      expect(isValidFeedbackEmail('not-an-email'), isFalse);
      expect(isValidFeedbackEmail('user@localhost'), isFalse);
      expect(isValidFeedbackEmail('user @example.com'), isFalse);
      expect(isValidFeedbackEmail('${'a' * 250}@b.com'), isFalse);
    });
  });

  group('FeedbackSubmissionPayload', () {
    test('serializes general feedback omitting blank optional fields', () {
      const payload = FeedbackSubmissionPayload(
        type: FeedbackType.general,
        subject: '   ',
        message: '  Clean and focused clock!  ',
        stepsToReproduce: 'should be ignored',
        expectedBehavior: 'should be ignored',
        contactEmail: '',
        appVersion: '2.0.0',
        platform: 'windows',
      );

      expect(payload.toJson(), {
        'feedback_type': 'general',
        'message': 'Clean and focused clock!',
        'app_version': '2.0.0',
        'platform': 'windows',
      });
    });

    test('serializes issue report with optional details and attachment', () {
      final attachment = FeedbackAttachment(
        bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        mimeType: 'image/png',
        displayName: 'bug.png',
      );
      final payload = FeedbackSubmissionPayload(
        type: FeedbackType.issue,
        subject: 'Timer freezes on resume',
        message: 'Countdown stops after screen unlock.',
        stepsToReproduce: '1. Start timer\n2. Lock screen',
        expectedBehavior: 'Timer continues counting.',
        contactEmail: 'qa@example.com',
        appVersion: '2.0.0',
        platform: 'android',
        attachment: attachment,
      );

      final json = payload.toJson();
      expect(json['feedback_type'], 'issue');
      expect(json['subject'], 'Timer freezes on resume');
      expect(json['message'], 'Countdown stops after screen unlock.');
      expect(json['steps_to_reproduce'], '1. Start timer\n2. Lock screen');
      expect(json['expected_behavior'], 'Timer continues counting.');
      expect(json['contact_email'], 'qa@example.com');
      expect(json['app_version'], '2.0.0');
      expect(json['platform'], 'android');
      expect(json['attachment'], {
        'mime_type': 'image/png',
        'base64_data': 'iVBORw==',
      });
    });

    test('parses FeedbackSubmissionResult and rejects invalid payloads', () {
      final result = FeedbackSubmissionResult.fromJson({
        'ok': true,
        'submission_id': 'abc-123',
        'feedback_type': 'idea',
        'status': 'new',
      });
      expect(result.submissionId, 'abc-123');
      expect(result.feedbackType, FeedbackType.idea);
      expect(result.status, 'new');

      expect(
        () => FeedbackSubmissionResult.fromJson({'ok': true}),
        throwsA(isA<FeedbackSubmissionException>()),
      );
    });
  });
}
