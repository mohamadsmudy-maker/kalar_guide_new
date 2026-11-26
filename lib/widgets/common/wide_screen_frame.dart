import 'package:flutter/material.dart';

/// 🖥️ لە شاشەی پان (کۆمپیوتەر/وێب) ئەپەکە لە ناوەڕاست بە پانی مۆبایل/تابلێت
/// نیشان دەدرێت، نەک کشاو بە هەموو شاشەکە. لە مۆبایلدا هیچ ناگۆڕێت.
class WideScreenFrame extends StatelessWidget {
  const WideScreenFrame({super.key, required this.child});

  final Widget child;

  /// لەم پانییە بەرەوژوور چوارچێوە دەردەکەوێت
  static const double breakpoint = 760;

  /// پانی ئەپ لە ناو چوارچێوەکەدا
  static const double frameWidth = 600;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width < breakpoint) return child;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: isDark ? const Color(0xFF07090F) : const Color(0xFFE6EBF2),
      child: Center(
        child: Container(
          width: frameWidth,
          height: mq.size.height,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
                blurRadius: 40,
              ),
            ],
          ),
          child: ClipRect(
            // شاشەکان پانی ڕاستەقینەی چوارچێوەکە ببینن
            child: MediaQuery(
              data: mq.copyWith(size: Size(frameWidth, mq.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
