import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/feedback_models.dart';
import 'measurement_service.dart';
import 'supabase_service.dart';

/// Resolves the accurate OS platform label for feedback diagnostics.
String currentFeedbackPlatform() {
  if (kIsWeb) return 'web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.windows:
      return 'windows';
    case TargetPlatform.iOS:
      return 'ios';
    case TargetPlatform.macOS:
      return 'macos';
    case TargetPlatform.linux:
      return 'linux';
    case TargetPlatform.fuchsia:
      return 'android';
  }
}

/// Transport interface for submitting feedback to the backend.
abstract class FeedbackTransport {
  Future<FeedbackSubmissionResult> submit(FeedbackSubmissionPayload payload);
}

/// Default transport invoking the `feedback-submit` Supabase Edge Function.
class SupabaseFeedbackTransport implements FeedbackTransport {
  static const Duration _timeout = Duration(seconds: 20);

  final SupabaseClient? Function() _clientProvider;

  SupabaseFeedbackTransport({SupabaseClient? Function()? clientProvider})
    : _clientProvider = clientProvider ?? (() => SupabaseService.client);

  @override
  Future<FeedbackSubmissionResult> submit(
    FeedbackSubmissionPayload payload,
  ) async {
    final client = _clientProvider();
    if (client == null) {
      throw const FeedbackSubmissionException(
        'Feedback service is unavailable in offline mode. Please check your connection and try again.',
        isRetryable: true,
      );
    }

    try {
      final response = await client.functions
          .invoke('feedback-submit', body: payload.toJson())
          .timeout(_timeout);

      if (response.status < 200 || response.status >= 300) {
        throw _mapStatusError(response.status, response.data);
      }

      final data = response.data;
      if (data is Map<String, dynamic>) {
        return FeedbackSubmissionResult.fromJson(data);
      }
      if (data is Map) {
        return FeedbackSubmissionResult.fromJson(
          Map<String, dynamic>.from(data),
        );
      }

      throw const FeedbackSubmissionException(
        'Unexpected response from the feedback server. Please try again.',
        isRetryable: true,
      );
    } on FeedbackSubmissionException {
      rethrow;
    } on FunctionException catch (e) {
      throw _mapStatusError(e.status, e.details);
    } on TimeoutException {
      throw const FeedbackSubmissionException(
        'The request timed out. Please check your internet connection and try again.',
        isRetryable: true,
      );
    } on SocketException {
      throw const FeedbackSubmissionException(
        'No internet connection. Your message has been kept so you can retry.',
        isRetryable: true,
      );
    } catch (e) {
      debugPrint('Feedback submission failed: $e');
      throw const FeedbackSubmissionException(
        'Could not send feedback right now. Please try again.',
        isRetryable: true,
      );
    }
  }

  FeedbackSubmissionException _mapStatusError(int status, dynamic details) {
    String? serverMessage;
    if (details is Map && details['error'] is String) {
      final candidate = (details['error'] as String).trim();
      if (candidate.isNotEmpty) {
        serverMessage = candidate;
      }
    }

    if (status == 429) {
      return FeedbackSubmissionException(
        serverMessage ??
            'Too many submissions right now. Please wait a moment and try again.',
        statusCode: status,
        isRetryable: true,
        isRateLimited: true,
      );
    }

    if (status >= 400 && status < 500) {
      return FeedbackSubmissionException(
        serverMessage ?? 'Please check your input and try again.',
        statusCode: status,
        isRetryable: false,
        isValidationError: true,
      );
    }

    return FeedbackSubmissionException(
      serverMessage ??
          'The feedback server is temporarily unavailable. Please try again.',
      statusCode: status,
      isRetryable: true,
    );
  }
}

/// Privacy-respecting feedback submission service.
///
/// Sends only the user-entered feedback fields plus minimal diagnostic context
/// (`appVersion` and `platform`). Never attaches user IDs, account emails, or
/// analytics installation IDs.
class FeedbackService {
  final FeedbackTransport _transport;
  final String _appVersion;
  final String Function() _platformProvider;

  FeedbackService({
    FeedbackTransport? transport,
    String appVersion = MeasurementService.defaultAppVersion,
    String Function()? platformProvider,
  }) : _transport = transport ?? SupabaseFeedbackTransport(),
       _appVersion = appVersion,
       _platformProvider = platformProvider ?? currentFeedbackPlatform;

  Future<FeedbackSubmissionResult> submit({
    required FeedbackType type,
    String? subject,
    required String message,
    String? stepsToReproduce,
    String? expectedBehavior,
    String? contactEmail,
    FeedbackAttachment? attachment,
  }) {
    final payload = FeedbackSubmissionPayload(
      type: type,
      subject: subject,
      message: message,
      stepsToReproduce: stepsToReproduce,
      expectedBehavior: expectedBehavior,
      contactEmail: contactEmail,
      appVersion: _appVersion,
      platform: _platformProvider(),
      attachment: attachment,
    );
    return _transport.submit(payload);
  }
}
