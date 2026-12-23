import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/feedback_models.dart';
import 'package:niyata/services/feedback_attachment_picker.dart';
import 'package:niyata/services/feedback_service.dart';
import 'package:niyata/services/image_metadata_stripper.dart';

Uint8List _buildPngWithTextChunk() {
  final pngSig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  List<int> chunk(String type, List<int> data) {
    final len = data.length;
    return [
      (len >> 24) & 0xFF,
      (len >> 16) & 0xFF,
      (len >> 8) & 0xFF,
      len & 0xFF,
      ...type.codeUnits,
      ...data,
      0x00, 0x00, 0x00, 0x00, // dummy CRC for structural test
    ];
  }

  return Uint8List.fromList([
    ...pngSig,
    ...chunk('IHDR', List<int>.filled(13, 1)),
    ...chunk('tEXt', 'Software\x00SecretCamera'.codeUnits),
    ...chunk('eXIf', [0x45, 0x78, 0x69, 0x66]),
    ...chunk('IDAT', [0x01, 0x02, 0x03]),
    ...chunk('IEND', const []),
  ]);
}

Uint8List _buildJpegWithExif() {
  return Uint8List.fromList([
    0xFF, 0xD8, // SOI
    0xFF, 0xE0, 0x00, 0x06, 0x4A, 0x46, 0x49, 0x46, // APP0 JFIF (keep)
    0xFF, 0xE1, 0x00, 0x06, 0x45, 0x78, 0x69, 0x66, // APP1 EXIF (strip)
    0xFF, 0xFE, 0x00, 0x04, 0x41, 0x42, // COM (strip)
    0xFF, 0xDA, 0x00, 0x04, 0x11, 0x22, 0xFF, 0xD9, // SOS + EOI
  ]);
}

class _FakeFeedbackTransport implements FeedbackTransport {
  FeedbackSubmissionPayload? lastPayload;
  FeedbackSubmissionResult? nextResult;
  Object? nextError;

  @override
  Future<FeedbackSubmissionResult> submit(
    FeedbackSubmissionPayload payload,
  ) async {
    lastPayload = payload;
    if (nextError != null) {
      throw nextError!;
    }
    return nextResult ??
        FeedbackSubmissionResult(
          submissionId: 'fb-001',
          feedbackType: payload.type,
          status: 'new',
        );
  }
}

void main() {
  group('ImageMetadataStripper', () {
    test('detects PNG, JPEG, and WEBP magic bytes', () {
      expect(
        ImageMetadataStripper.detectMimeType(_buildPngWithTextChunk()),
        'image/png',
      );
      expect(
        ImageMetadataStripper.detectMimeType(_buildJpegWithExif()),
        'image/jpeg',
      );
      expect(
        ImageMetadataStripper.detectMimeType(
          Uint8List.fromList([
            0x52,
            0x49,
            0x46,
            0x46,
            0x10,
            0x00,
            0x00,
            0x00,
            0x57,
            0x45,
            0x42,
            0x50,
          ]),
        ),
        'image/webp',
      );
      expect(
        ImageMetadataStripper.detectMimeType(Uint8List.fromList([1, 2, 3, 4])),
        isNull,
      );
    });

    test('strips PNG tEXt and eXIf chunks while preserving pixel chunks', () {
      final raw = _buildPngWithTextChunk();
      final stripped = ImageMetadataStripper.strip(raw, mimeType: 'image/png');
      final asText = String.fromCharCodes(stripped);
      expect(asText.contains('IHDR'), isTrue);
      expect(asText.contains('IDAT'), isTrue);
      expect(asText.contains('IEND'), isTrue);
      expect(asText.contains('tEXt'), isFalse);
      expect(asText.contains('eXIf'), isFalse);
      expect(asText.contains('SecretCamera'), isFalse);
    });

    test('strips JPEG APP1 EXIF and COM segments while keeping APP0/SOS', () {
      final raw = _buildJpegWithExif();
      final stripped = ImageMetadataStripper.strip(raw, mimeType: 'image/jpeg');
      expect(stripped.length, lessThan(raw.length));
      // Contains JFIF (APP0) and not Exif
      final asText = String.fromCharCodes(stripped);
      expect(asText.contains('JFIF'), isTrue);
      expect(asText.contains('Exif'), isFalse);
    });
  });

  group('FileSelectorFeedbackAttachmentPicker', () {
    test('returns null when user cancels selection', () async {
      final picker = FileSelectorFeedbackAttachmentPicker(
        openFile: () async => null,
      );
      expect(await picker.pickScreenshot(), isNull);
    });

    test('throws on file-picker platform error', () async {
      final picker = FileSelectorFeedbackAttachmentPicker(
        openFile: () async => throw StateError('dialog failed'),
      );
      expect(
        picker.pickScreenshot(),
        throwsA(isA<FeedbackAttachmentException>()),
      );
    });

    test('rejects files larger than 2 MB', () async {
      final oversized = Uint8List(FeedbackLimits.maxAttachmentBytes + 1);
      final picker = FileSelectorFeedbackAttachmentPicker(
        openFile: () async => XFile.fromData(oversized, name: 'huge.png'),
      );
      expect(
        picker.pickScreenshot(),
        throwsA(
          isA<FeedbackAttachmentException>().having(
            (e) => e.message,
            'message',
            contains('2 MB'),
          ),
        ),
      );
    });

    test('rejects unsupported file formats', () async {
      final picker = FileSelectorFeedbackAttachmentPicker(
        openFile: () async => XFile.fromData(
          Uint8List.fromList('not an image'.codeUnits),
          name: 'notes.txt',
        ),
      );
      expect(
        picker.pickScreenshot(),
        throwsA(
          isA<FeedbackAttachmentException>().having(
            (e) => e.message,
            'message',
            contains('PNG, JPG, or WEBP'),
          ),
        ),
      );
    });

    test('returns validated and metadata-stripped attachment', () async {
      final png = _buildPngWithTextChunk();
      final picker = FileSelectorFeedbackAttachmentPicker(
        openFile: () async =>
            XFile.fromData(png, name: 'screen.png', path: 'screen.png'),
      );
      final attachment = await picker.pickScreenshot();
      expect(attachment, isNotNull);
      expect(attachment!.mimeType, 'image/png');
      expect(attachment.displayName, 'screen.png');
      expect(
        String.fromCharCodes(attachment.bytes).contains('SecretCamera'),
        isFalse,
      );
    });
  });

  group('FeedbackService', () {
    test(
      'submits minimal diagnostic metadata without user identifiers',
      () async {
        final transport = _FakeFeedbackTransport();
        final service = FeedbackService(
          transport: transport,
          appVersion: '2.0.0',
          platformProvider: () => 'windows',
        );

        final result = await service.submit(
          type: FeedbackType.idea,
          subject: 'Custom chimes',
          message: 'Allow choosing softer completion tones.',
        );

        expect(result.submissionId, 'fb-001');
        expect(result.feedbackType, FeedbackType.idea);
        final json = transport.lastPayload!.toJson();
        expect(json['app_version'], '2.0.0');
        expect(json['platform'], 'windows');
        expect(json.containsKey('user_id'), isFalse);
        expect(json.containsKey('installation_id'), isFalse);
        expect(json.containsKey('contact_email'), isFalse);
      },
    );

    test('propagates typed errors from transport', () async {
      final transport = _FakeFeedbackTransport()
        ..nextError = const FeedbackSubmissionException(
          'Rate limit exceeded',
          statusCode: 429,
          isRetryable: true,
          isRateLimited: true,
        );
      final service = FeedbackService(
        transport: transport,
        appVersion: '2.0.0',
        platformProvider: () => 'android',
      );

      expect(
        service.submit(type: FeedbackType.general, message: 'Great app!'),
        throwsA(
          isA<FeedbackSubmissionException>()
              .having((e) => e.isRateLimited, 'isRateLimited', isTrue)
              .having((e) => e.isRetryable, 'isRetryable', isTrue),
        ),
      );
    });

    test(
      'SupabaseFeedbackTransport returns offline error when client is null',
      () async {
        final transport = SupabaseFeedbackTransport(clientProvider: () => null);
        expect(
          transport.submit(
            const FeedbackSubmissionPayload(
              type: FeedbackType.general,
              message: 'Hello',
              appVersion: '2.0.0',
              platform: 'android',
            ),
          ),
          throwsA(
            isA<FeedbackSubmissionException>().having(
              (e) => e.isRetryable,
              'isRetryable',
              isTrue,
            ),
          ),
        );
      },
    );

    test(
      'SupabaseFeedbackTransport handles TimeoutException and SocketException',
      () async {
        final timeoutTransport = SupabaseFeedbackTransport(
          clientProvider: () => throw TimeoutException('timed out'),
        );
        expect(
          timeoutTransport.submit(
            const FeedbackSubmissionPayload(
              type: FeedbackType.general,
              message: 'Hello',
              appVersion: '2.0.0',
              platform: 'android',
            ),
          ),
          throwsA(isA<TimeoutException>()),
        );

        final socketTransport = SupabaseFeedbackTransport(
          clientProvider: () => throw const SocketException('offline'),
        );
        expect(
          socketTransport.submit(
            const FeedbackSubmissionPayload(
              type: FeedbackType.general,
              message: 'Hello',
              appVersion: '2.0.0',
              platform: 'android',
            ),
          ),
          throwsA(isA<SocketException>()),
        );
      },
    );
  });
}
