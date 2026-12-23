import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../models/feedback_models.dart';
import 'image_metadata_stripper.dart';

/// Exception thrown when selecting or validating a screenshot attachment fails.
class FeedbackAttachmentException implements Exception {
  final String message;

  const FeedbackAttachmentException(this.message);

  @override
  String toString() => message;
}

/// Abstraction for picking an optional screenshot image from the device.
abstract class FeedbackAttachmentPicker {
  /// Opens a platform file/photo selector and returns a validated,
  /// metadata-stripped [FeedbackAttachment], or `null` if the user cancelled.
  ///
  /// Throws [FeedbackAttachmentException] when the file is invalid, oversized,
  /// or cannot be read.
  Future<FeedbackAttachment?> pickScreenshot();
}

/// Cross-platform implementation backed by `file_selector` (Android & Windows).
class FileSelectorFeedbackAttachmentPicker implements FeedbackAttachmentPicker {
  static const XTypeGroup _imageTypeGroup = XTypeGroup(
    label: 'Screenshots',
    extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
    uniformTypeIdentifiers: <String>[
      'public.png',
      'public.jpeg',
      'org.webmproject.webp',
    ],
  );

  final Future<XFile?> Function() _openFile;

  FileSelectorFeedbackAttachmentPicker({Future<XFile?> Function()? openFile})
    : _openFile =
          openFile ??
          (() => openFileWithSelector(acceptedTypeGroups: [_imageTypeGroup]));

  static Future<XFile?> openFileWithSelector({
    required List<XTypeGroup> acceptedTypeGroups,
  }) {
    return openFile(acceptedTypeGroups: acceptedTypeGroups);
  }

  @override
  Future<FeedbackAttachment?> pickScreenshot() async {
    final XFile? file;
    try {
      file = await _openFile();
    } catch (e) {
      debugPrint('Screenshot selection failed: $e');
      throw const FeedbackAttachmentException(
        'Could not open the file picker. Please try again.',
      );
    }

    if (file == null) {
      return null;
    }

    final Uint8List rawBytes;
    try {
      rawBytes = await file.readAsBytes();
    } catch (e) {
      debugPrint('Failed to read selected screenshot: $e');
      throw const FeedbackAttachmentException(
        'Could not read the selected image. Please choose another file.',
      );
    }

    if (rawBytes.isEmpty) {
      throw const FeedbackAttachmentException(
        'The selected file is empty. Please choose a valid screenshot.',
      );
    }

    if (rawBytes.length > FeedbackLimits.maxAttachmentBytes) {
      throw const FeedbackAttachmentException(
        'Screenshot is larger than 2 MB. Please choose a smaller image.',
      );
    }

    final mimeType = ImageMetadataStripper.detectMimeType(rawBytes);
    if (mimeType == null) {
      throw const FeedbackAttachmentException(
        'Unsupported file format. Please select a PNG, JPG, or WEBP image.',
      );
    }

    final sanitized = ImageMetadataStripper.strip(rawBytes, mimeType: mimeType);

    return FeedbackAttachment(
      bytes: sanitized,
      mimeType: mimeType,
      displayName: file.name.trim().isNotEmpty
          ? file.name.trim()
          : 'screenshot',
    );
  }
}
