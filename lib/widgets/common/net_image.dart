import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// 🖼️ وێنەی ئینتەرنێت: لە مۆبایل CachedNetworkImage (کاشی دیسک)؛
/// لە وێب Image.network بە webHtmlElementStrategy.fallback، چونکە
/// CachedNetworkImage لە وێبدا هەندێک جار وێنە پیشان نادات (CORS/کاش)،
/// و fallback وێنەکە بە <img> پیشان دەدات ئەگەر CORS ڕێگەی نەدا.
class NetImage extends StatelessWidget {
  const NetImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit,
    this.memCacheWidth,
    this.maxWidthDiskCache,
    this.fadeInDuration = const Duration(milliseconds: 300),
    this.placeholder,
    this.errorWidget,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final int? memCacheWidth;
  final int? maxWidthDiskCache;
  final Duration fadeInDuration;
  final Widget Function(BuildContext, String)? placeholder;
  final Widget Function(BuildContext, String, Object)? errorWidget;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: memCacheWidth,
        maxWidthDiskCache: maxWidthDiskCache,
        fadeInDuration: fadeInDuration,
        placeholder: placeholder,
        errorWidget: errorWidget,
      );
    }
    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      frameBuilder: (context, child, frame, sync) {
        if (sync || frame != null || placeholder == null) {
          return AnimatedOpacity(
            opacity: frame == null && !sync ? 0 : 1,
            duration: fadeInDuration,
            child: child,
          );
        }
        return placeholder!(context, imageUrl);
      },
      errorBuilder: errorWidget == null
          ? null
          : (context, error, _) => errorWidget!(context, imageUrl, error),
    );
  }
}
