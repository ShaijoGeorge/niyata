import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with Niyata's static banner image and motto.
///
/// Falls back to sharing text only if loading or attaching the banner fails.
class ShareService {
  const ShareService._();

  // TODO: Replace <SHARE_URL> with the live Niyata URL before release.
  static const String shareUrl = '<SHARE_URL>';
  static const String shareText =
      'Quiet the noise. Do the work that matters. $shareUrl';
  static const String bannerAssetPath = 'assets/images/share_banner.png';
  static const String bannerFileName = 'niyata_share_banner.png';

  static Rect? shareOriginFromContext(BuildContext context) {
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox &&
        renderObject.hasSize &&
        renderObject.size.width > 0 &&
        renderObject.size.height > 0) {
      return renderObject.localToGlobal(Offset.zero) & renderObject.size;
    }
    return null;
  }

  static Future<void> shareNiyata({
    Rect? sharePositionOrigin,
    Future<ShareResult> Function(ShareParams params)? shareHandler,
    Future<ByteData> Function(String key)? assetLoader,
  }) async {
    final share = shareHandler ?? SharePlus.instance.share;
    final loadAsset = assetLoader ?? rootBundle.load;

    try {
      final data = await loadAsset(bannerAssetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await share(
        ShareParams(
          text: shareText,
          files: [
            XFile.fromData(bytes, mimeType: 'image/png', name: bannerFileName),
          ],
          fileNameOverrides: const [bannerFileName],
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } catch (_) {
      await share(
        ShareParams(text: shareText, sharePositionOrigin: sharePositionOrigin),
      );
    }
  }
}
