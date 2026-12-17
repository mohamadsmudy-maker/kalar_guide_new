import 'package:flutter/material.dart';

/// 🖥️ شێوازی ماڵپەڕ لە شاشەی پان (کۆمپیوتەر/وێب). لە مۆبایلدا هیچ ناگۆڕێت.
///
/// - شاشەی سەرەکی: مێنیوی لای تەنیشت + ناوەڕۆک لە ناوەڕاست (بڕوانە main.dart)
/// - هەموو پەڕەکانی تر: لە ناوەڕاستی شاشە بە پانی [pageWidth]
class WideLayout {
  WideLayout._();

  /// لەم پانییە بەرەوژوور شێوازی ماڵپەڕ چالاک دەبێت
  static const double breakpoint = 900;

  /// پانی پەڕەکان (فۆرم، وردەکاری)
  static const double pageWidth = 880;

  /// پانی پەڕە پانەکان ([WidePage]: داشبۆردی ئەدمین، لیستەکان)
  static const double widePageWidth = 1280;

  /// پانی ناوەڕۆکی شاشەی سەرەکی (لە تەنیشت مێنیوەکە)
  static const double contentWidth = 1180;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= breakpoint;

  static Color backdrop(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF07090F)
          : const Color(0xFFE9EDF3);
}

/// ئەو شاشانەی ئەمە implement دەکەن لە کۆمپیوتەر بە پانی [WideLayout.widePageWidth]
/// دەکرێنەوە (وەک داشبۆرد)، نەک پانی فۆرم.
abstract interface class WidePage {}

/// ئەو شاشانەی ئەمە implement دەکەن لە کۆمپیوتەر بە هەموو پانی شاشەکە
/// دەکرێنەوە (نەخشەکان).
abstract interface class FullWidthPage {}

/// ناوەڕۆکێک لە ناوەڕاست بە پانی دیاریکراو؛ شاشەکان پانی ڕاستەقینەی خۆیان دەبینن
class CenteredPane extends StatelessWidget {
  const CenteredPane({super.key, required this.width, required this.child, this.shadow = true});

  final double width;
  final Widget child;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth < width ? box.maxWidth : width;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return ColoredBox(
        color: WideLayout.backdrop(context),
        child: Center(
          child: Container(
            width: w,
            height: box.maxHeight,
            decoration: shadow
                ? BoxDecoration(boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.10), blurRadius: 32),
                  ])
                : null,
            child: ClipRect(
              child: MediaQuery(
                data: mq.copyWith(size: Size(w, box.maxHeight)),
                child: child,
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// گواستنەوەی پەڕەکان: لە شاشەی پان هەر پەڕەیەک لە ناوەڕاست دادەنرێت.
/// شاشەی سەرەکی ('/main') خۆی مێنیوی تەنیشتی هەیە، بۆیە ناگۆڕدرێت.
class WidePageTransitionsBuilder extends PageTransitionsBuilder {
  const WidePageTransitionsBuilder();

  static const _base = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    var page = child;
    if (WideLayout.isWide(context) && route.settings.name != '/main') {
      final built = route is MaterialPageRoute<T> ? route.builder(context) : null;
      if (built is! FullWidthPage) {
        page = CenteredPane(
          width: built is WidePage ? WideLayout.widePageWidth : WideLayout.pageWidth,
          child: child,
        );
      }
    }
    return _base.buildTransitions(route, context, animation, secondaryAnimation, page);
  }
}
