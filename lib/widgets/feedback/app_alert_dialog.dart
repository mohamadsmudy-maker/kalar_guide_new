import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import 'widget_text.dart';

enum DialogTone { danger, success, warning, info }

/// 🪟 پەنجەرەی پرسیار/زانیاری ئەپ — لە هەموو شوێنێک لە جیاتی `AlertDialog`.
///
/// ئایکۆن لە سەرەوە، ناونیشان و دەق لە ناوەڕاست، دوگمەکان بە پانیی یەکسان.
/// هەمان پارامیتەرەکانی `AlertDialog` وەردەگرێت؛ شێوەی دوگمە و دەقەکان یەکدەخات.
class AppAlertDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final DialogTone tone;

  /// ئایکۆنی سەرەوە؛ ئەگەر نەدرێت لە [title] یان [tone] ـەوە دێت
  final IconData? icon;

  const AppAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.backgroundColor,
    this.tone = DialogTone.info,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = backgroundColor ??
        theme.dialogTheme.backgroundColor ??
        theme.colorScheme.surface;
    // هەندێک شاشە (بانگ) هەمیشە تاریکن، بۆیە لە ڕەنگی پەنجەرەکەوە بڕیار دەدرێت
    final isDark = ThemeData.estimateBrightnessForColor(bg) == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;
    final sub = isDark ? const Color(0xFFC3C6D1) : AppColors.textSecondary;

    final (Color solid, Color onDark, IconData toneIcon) = switch (tone) {
      DialogTone.danger => (const Color(0xFFD32F3F), const Color(0xFFFF8A8A), Icons.delete_outline_rounded),
      DialogTone.success => (AppColors.green, const Color(0xFF4ADE9F), Icons.check_rounded),
      DialogTone.warning => (AppColors.orange, const Color(0xFFFFC65C), Icons.hourglass_top_rounded),
      DialogTone.info => (AppColors.primary, const Color(0xFF7DB8FF), Icons.help_outline_rounded),
    };
    final accent = isDark ? onDark : solid;

    final head = flattenLabel(title);
    final titleText = head.text?.data;
    final body = content;
    final buttons = _buttons(solid, isDark, fg);

    final dialog = AlertDialog(
      backgroundColor: bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      iconPadding: const EdgeInsets.only(top: 24, bottom: 14),
      icon: title == null
          ? null
          : Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icon ?? head.icon?.icon ?? toneIcon, color: accent, size: 30),
              ),
            ),
      titlePadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      title: title == null
          ? null
          : titleText != null
              ? Text(stripEdgeEmoji(titleText), textAlign: TextAlign.center)
              : title,
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(
        color: fg,
        fontSize: 18,
        fontWeight: FontWeight.w900,
        height: 1.4,
      ),
      contentPadding: EdgeInsets.fromLTRB(24, title == null ? 24 : 0, 24, 20),
      contentTextStyle: theme.textTheme.bodyMedium?.copyWith(
        color: sub,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.65,
      ),
      content: body is Text && body.data != null
          // دەقی درێژ لە شاشەی بچووکدا دەبزوێت، نەک ببڕێت
          ? SingleChildScrollView(child: Text(body.data!, textAlign: TextAlign.center))
          : body,
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: buttons.isEmpty
          ? null
          : [
              SizedBox(
                width: double.maxFinite,
                child: buttons.length > 2
                    // سێ هەڵبژاردە: سەرەکی لە سەرەوە، یەک لە ژێر یەک
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, b) in buttons.reversed.indexed) ...[
                            if (i > 0) const SizedBox(height: 8),
                            b,
                          ],
                        ],
                      )
                    : Row(
                        children: [
                          for (final (i, b) in buttons.indexed) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: b),
                          ],
                        ],
                      ),
              ),
            ],
    );

    return Directionality(
      textDirection: AppLang.direction,
      child: MediaQuery.disableAnimationsOf(context)
          ? dialog
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.94, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: dialog,
            ),
    );
  }

  /// دوگمە کۆنەکان بە یەک شێوە: کۆتا دوگمە سەرەکییە، ئەوانی تر هێمنن
  List<Widget> _buttons(Color solid, bool isDark, Color fg) {
    final list = actions ?? const <Widget>[];
    return [
      for (final (i, a) in list.indexed)
        a is ButtonStyleButton ? _restyle(a, i == list.length - 1, solid, isDark, fg) : a,
    ];
  }

  static bool _isRed(Color c) {
    final h = HSLColor.fromColor(c);
    return h.saturation > 0.4 && (h.hue < 15 || h.hue > 340);
  }

  Widget _restyle(ButtonStyleButton b, bool primary, Color solid, bool isDark, Color fg) {
    final child = b.child;
    // ڕەنگی کۆنی ناو دەقەکە لادەبرێت، دەنا لەسەر ڕەنگی نوێ نەدەخوێنرایەوە
    final label = child is Text && child.data != null
        ? Text(child.data!, textAlign: TextAlign.center, maxLines: 2)
        : child ?? const SizedBox.shrink();
    // کاری نەگەڕاوەی لاوەکی (بۆ نموونە «سڕینەوە» لە نێوان سێ دوگمەدا) سوور دەمێنێتەوە
    final own = (child is Text ? child.style?.color : null) ??
        b.style?.foregroundColor?.resolve(const {});
    final destructive = !primary && own != null && _isRed(own);
    final red = isDark ? const Color(0xFFFF8A8A) : const Color(0xFFC62838);
    return FilledButton(
      key: b.key,
      onPressed: b.onPressed,
      onLongPress: b.onLongPress,
      autofocus: b.autofocus,
      focusNode: b.focusNode,
      style: FilledButton.styleFrom(
        backgroundColor: primary
            ? solid
            : destructive
                ? red.withValues(alpha: isDark ? 0.16 : 0.09)
                : (isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFEFF2F6)),
        foregroundColor: primary
            ? Colors.white
            : destructive
                ? red
                : fg,
        elevation: 0,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Rabar',
          fontSize: 14,
          fontWeight: FontWeight.w800,
          height: 1.3,
        ),
      ),
      child: label,
    );
  }
}
