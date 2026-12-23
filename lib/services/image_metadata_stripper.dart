import 'dart:typed_data';

/// Strips non-essential metadata chunks (EXIF, XMP, IPTC, text comments) from
/// PNG and JPEG byte buffers before upload without re-encoding pixel data.
abstract final class ImageMetadataStripper {
  static const List<int> _pngSignature = [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ];

  static const Set<String> _pngMetadataChunks = {
    'eXIf',
    'tEXt',
    'zTXt',
    'iTXt',
  };

  /// Detects MIME type from magic bytes (`image/png`, `image/jpeg`, `image/webp`),
  /// or returns `null` if the buffer is not a supported image format.
  static String? detectMimeType(Uint8List bytes) {
    if (bytes.length >= 8 && _startsWith(bytes, _pngSignature)) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return 'image/webp';
    }
    return null;
  }

  /// Removes EXIF/text metadata chunks from PNG or JPEG bytes.
  ///
  /// Returns the original bytes untouched for WebP or if the stream is
  /// malformed/truncated so valid images are never corrupted.
  static Uint8List strip(Uint8List bytes, {required String mimeType}) {
    if (mimeType == 'image/png') {
      return _stripPng(bytes);
    }
    if (mimeType == 'image/jpeg') {
      return _stripJpeg(bytes);
    }
    return bytes;
  }

  static Uint8List _stripPng(Uint8List bytes) {
    if (bytes.length < 8 || !_startsWith(bytes, _pngSignature)) {
      return bytes;
    }

    final output = BytesBuilder(copy: false)..add(_pngSignature);
    var offset = 8;

    while (offset + 12 <= bytes.length) {
      final length =
          (bytes[offset] << 24) |
          (bytes[offset + 1] << 16) |
          (bytes[offset + 2] << 8) |
          bytes[offset + 3];
      if (length < 0 || offset + 12 + length > bytes.length) {
        return bytes;
      }

      final type = String.fromCharCodes(bytes, offset + 4, offset + 8);
      final chunkEnd = offset + 12 + length;

      if (!_pngMetadataChunks.contains(type)) {
        output.add(Uint8List.sublistView(bytes, offset, chunkEnd));
      }

      offset = chunkEnd;
      if (type == 'IEND') {
        break;
      }
    }

    if (offset != bytes.length) {
      return bytes;
    }
    return output.toBytes();
  }

  static Uint8List _stripJpeg(Uint8List bytes) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return bytes;
    }

    final output = BytesBuilder(copy: false)..add(const [0xFF, 0xD8]);
    var offset = 2;

    while (offset < bytes.length) {
      if (bytes[offset] != 0xFF) {
        return bytes;
      }

      // Skip padding 0xFF bytes.
      while (offset < bytes.length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= bytes.length) {
        return bytes;
      }

      final marker = bytes[offset];
      offset++;

      // Standalone markers without length (RST0..RST7, SOI, EOI, TEM).
      if (marker == 0xD9) {
        output.add(const [0xFF, 0xD9]);
        return output.toBytes();
      }
      if (marker == 0x00 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD8)) {
        output.add([0xFF, marker]);
        continue;
      }

      // Start of Scan: copy remaining entropy-coded image data verbatim.
      if (marker == 0xDA) {
        output.add(Uint8List.sublistView(bytes, offset - 2));
        return output.toBytes();
      }

      if (offset + 2 > bytes.length) {
        return bytes;
      }
      final segmentLength = (bytes[offset] << 8) | bytes[offset + 1];
      if (segmentLength < 2 || offset + segmentLength > bytes.length) {
        return bytes;
      }

      final segmentEnd = offset + segmentLength;
      // Strip APP1..APP15 (except APP0 JFIF & APP2 ICC profile) and COM (0xFE).
      final isMetadataApp =
          (marker >= 0xE1 && marker <= 0xEF && marker != 0xE2) ||
          marker == 0xFE;

      if (!isMetadataApp) {
        output.add([0xFF, marker]);
        output.add(Uint8List.sublistView(bytes, offset, segmentEnd));
      }

      offset = segmentEnd;
    }

    return output.toBytes();
  }

  static bool _startsWith(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }
}
