import 'package:flutter/material.dart';

import '../../l10n/tr.dart';
import 'widget_text.dart';

enum AppMessageKind { success, error, warning, info }

/// 💬 پەیامی کورتی ئەپ — لە هەموو شوێنێک لە جیاتی `SnackBar`.
///
/// کارتێکی تۆخ + ئایکۆنێکی ڕەنگاوڕەنگ. جۆرەکەی لە [kind] دێت؛ ئەگەر نەدرابوو لە
/// [backgroundColor] (سەوز/سوور/پرتەقاڵی) یان ئیمۆجی سەرەتای دەقەکەوە دەزانرێت.
class AppSnackBar extends SnackBar {
  AppSnackBar({
    super.key,
    required Widget content,
    Color? backgroundColor,
    AppMessageKind? kind,
    SnackBarAction? action,
    super.duration,
  }) : super(
          content: AppMessageCard(
            kind: kind ?? inferKind(content, backgroundColor),
            action: action,
            child: content,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          clipBehavior: Clip.none,
          behavior: SnackBarBehavior.floating,
        );

  static AppMessageKind inferKind(Widget content, Color? color) {
    if (color != null) {
      final hsl = HSLColor.fromColor(color);
      if (hsl.saturation > 0.25) {
        final h = hsl.hue;
        if (h < 16 || h > 335) return AppMessageKind.error;
        if (h < 65) return AppMessageKind.warning;
        if (h < 185) return AppMessageKind.success;
        return AppMessageKind.info;
      }
    }
    final s = (flattenLabel(content).text?.data ?? '').trimLeft();
    if (s.startsWith('✅') || s.startsWith('🎉')) return AppMessageKind.success;
    if (s.startsWith('❌')) return AppMessageKind.error;
    if (s.startsWith('⚠')) return AppMessageKind.warning;
    return AppMessageKind.info;
  }
}

/// ڕووی پەیامەکە (لە [AppSnackBar] ـدا بەکاردێت)
class AppMessageCard extends StatelessWidget {
  final AppMessageKind kind;
  final Widget child;
  final SnackBarAction? action;

  const AppMessageCard({
    super.key,
    required this.kind,
    required this.child,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color accent, IconData fallbackIcon) = switch (kind) {
      AppMessageKind.success => (const Color(0xFF4ADE9F), Icons.check_rounded),
      AppMessageKind.error => (const Color(0xFFFF8A8A), Icons.priority_high_rounded),
      AppMessageKind.warning => (const Color(0xFFFFC65C), Icons.warning_amber_rounded),
      AppMessageKind.info => (const Color(0xFF7DB8FF), Icons.info_outline_rounded),
    };
    final label = flattenLabel(child);
    const style = TextStyle(
      fontFamily: 'Rabar',
      color: Colors.white,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.5,
    );

    return Directionality(
      textDirection: AppLang.direction,
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2C2C38) : const Color(0xFF172033),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.06)),
              boxShadow: const [
                BoxShadow(color: Color(0x40101828), blurRadius: 24, offset: Offset(0, 10)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(label.icon?.icon ?? fallbackIcon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: label.text != null
                        ? Text(
                            stripEdgeEmoji(label.text!.data!),
                            style: style,
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                          )
                        : DefaultTextStyle.merge(style: style, child: child),
                  ),
                  if (action != null) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context)
                            .hideCurrentSnackBar(reason: SnackBarClosedReason.action);
                        action!.onPressed();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        backgroundColor: accent.withValues(alpha: 0.14),
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        textStyle: style.copyWith(fontSize: 13, fontWeight: FontWeight.w900),
                      ),
                      child: Text(action!.label),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
