import 'dart:convert';
import 'dart:typed_data';

/// Validation and size limits shared across feedback models, UI, and backend.
abstract final class FeedbackLimits {
  static const int maxSubjectLength = 120;
  static const int maxMessageLength = 4000;
  static const int maxDetailsLength = 2000;
  static const int maxEmailLength = 254;
  static const int maxAttachmentBytes = 2 * 1024 * 1024; // 2 MB
}

/// Distinct feedback categories supported by Niyata.
enum FeedbackType {
  general,
  issue,
  idea;

  String get apiValue => name;

  static FeedbackType? fromApiValue(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final type in FeedbackType.values) {
      if (type.apiValue == normalized) return type;
    }
    return null;
  }

  String get title {
    switch (this) {
      case FeedbackType.general:
        return 'General Feedback';
      case FeedbackType.issue:
        return 'Report an Issue';
      case FeedbackType.idea:
        return 'Share an Idea';
    }
  }

  String get hubBadge {
    switch (this) {
      case FeedbackType.general:
        return 'THOUGHTS';
      case FeedbackType.issue:
        return 'BUG REPORT';
      case FeedbackType.idea:
        return 'FEATURE';
    }
  }

  String get hubDescription {
    switch (this) {
      case FeedbackType.general:
        return 'Share your thoughts, experience, or opinions about Niyata.';
      case FeedbackType.issue:
        return 'Let us know when something is not working as expected.';
      case FeedbackType.idea:
        return 'Suggest a feature or improvement that could make Niyata better.';
    }
  }

  String get formIntroduction {
    switch (this) {
      case FeedbackType.general:
        return 'We would love to hear what you think about Niyata.';
      case FeedbackType.issue:
        return 'Describe the problem you encountered.';
      case FeedbackType.idea:
        return 'Have an idea that could improve Niyata? Tell us about it.';
    }
  }

  bool get isSubjectRequired => this != FeedbackType.general;

  String get subjectLabel {
    switch (this) {
      case FeedbackType.general:
        return 'Subject';
      case FeedbackType.issue:
        return 'Issue summary';
      case FeedbackType.idea:
        return 'Idea title';
    }
  }

  String get subjectHint {
    switch (this) {
      case FeedbackType.general:
        return 'Optional topic or summary';
      case FeedbackType.issue:
        return 'Brief summary of the problem';
      case FeedbackType.idea:
        return 'Short title for your suggestion';
    }
  }

  String get messageLabel {
    switch (this) {
      case FeedbackType.general:
        return 'Feedback message';
      case FeedbackType.issue:
        return 'What happened?';
      case FeedbackType.idea:
        return 'Idea description';
    }
  }

  String get messageHint {
    switch (this) {
      case FeedbackType.general:
        return 'Share your experience using Niyata...';
      case FeedbackType.issue:
        return 'Describe what went wrong...';
      case FeedbackType.idea:
        return 'Describe your idea and how it could improve Niyata...';
    }
  }
}

final RegExp _feedbackEmailRegex = RegExp(
  r'^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]{2,}$',
);

/// Validates an optional contact email address.
bool isValidFeedbackEmail(String email) {
  final trimmed = email.trim();
  if (trimmed.isEmpty) return true;
  return trimmed.length <= FeedbackLimits.maxEmailLength &&
      _feedbackEmailRegex.hasMatch(trimmed);
}

/// Optional screenshot attachment for issue reports.
class FeedbackAttachment {
  final Uint8List bytes;
  final String mimeType;
  final String displayName;

  const FeedbackAttachment({
    required this.bytes,
    required this.mimeType,
    required this.displayName,
  });

  int get sizeBytes => bytes.length;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Map<String, dynamic> toJson() {
    return {'mime_type': mimeType, 'base64_data': base64Encode(bytes)};
  }
}

/// Structured feedback payload sent to the `feedback-submit` Edge Function.
class FeedbackSubmissionPayload {
  final FeedbackType type;
  final String? subject;
  final String message;
  final String? stepsToReproduce;
  final String? expectedBehavior;
  final String? contactEmail;
  final String appVersion;
  final String platform;
  final FeedbackAttachment? attachment;

  const FeedbackSubmissionPayload({
    required this.type,
    this.subject,
    required this.message,
    this.stepsToReproduce,
    this.expectedBehavior,
    this.contactEmail,
    required this.appVersion,
    required this.platform,
    this.attachment,
  });

  static String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  Map<String, dynamic> toJson() {
    final cleanSubject = _trimOrNull(subject);
    final cleanSteps = type == FeedbackType.issue
        ? _trimOrNull(stepsToReproduce)
        : null;
    final cleanExpected = type == FeedbackType.issue
        ? _trimOrNull(expectedBehavior)
        : null;
    final cleanEmail = _trimOrNull(contactEmail);

    return {
      'feedback_type': type.apiValue,
      'subject': ?cleanSubject,
      'message': message.trim(),
      'steps_to_reproduce': ?cleanSteps,
      'expected_behavior': ?cleanExpected,
      'contact_email': ?cleanEmail,
      'app_version': appVersion.trim(),
      'platform': platform.trim().toLowerCase(),
      if (type == FeedbackType.issue && attachment != null)
        'attachment': attachment!.toJson(),
    };
  }
}

/// Confirmed submission response returned by the backend.
class FeedbackSubmissionResult {
  final String submissionId;
  final FeedbackType feedbackType;
  final String status;

  const FeedbackSubmissionResult({
    required this.submissionId,
    required this.feedbackType,
    required this.status,
  });

  factory FeedbackSubmissionResult.fromJson(Map<String, dynamic> json) {
    final id = json['submission_id'];
    final type = FeedbackType.fromApiValue(json['feedback_type'] as String?);
    final status = json['status'];
    if (id is! String || id.isEmpty || type == null || status is! String) {
      throw const FeedbackSubmissionException(
        'Unexpected response from the feedback server. Please try again.',
        isRetryable: true,
      );
    }
    return FeedbackSubmissionResult(
      submissionId: id,
      feedbackType: type,
      status: status,
    );
  }
}

/// Typed exception surfaced to the UI on submission failure.
class FeedbackSubmissionException implements Exception {
  final String message;
  final int? statusCode;
  final bool isRetryable;
  final bool isValidationError;
  final bool isRateLimited;

  const FeedbackSubmissionException(
    this.message, {
    this.statusCode,
    this.isRetryable = true,
    this.isValidationError = false,
    this.isRateLimited = false,
  });

  @override
  String toString() => message;
}
