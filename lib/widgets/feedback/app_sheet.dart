import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';

/// دەسکی سەرەوەی پەنجەرەی خوارەوە — یەک شێوە لە هەموو ئەپدا
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key, this.onDark});

  /// بۆ پەنجەرەی هەمیشە تاریک (بانگ)
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    return Center(
      heightFactor: 1,
      child: Container(
        width: 40,
        height: 5,
        margin: const EdgeInsets.only(top: 10, bottom: 4),
        decoration: BoxDecoration(
          color: dark ? Colors.white.withValues(alpha: 0.24) : const Color(0xFFD5DAE2),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// سەرپەڕەی پەنجەرە: دەسک، ئایکۆن، ناونیشان، ژێرنووس و دوگمەی داخستن
class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color color;

  /// دوگمەیەکی زیادە پێش داخستن (بۆ نموونە «پاککردنەوە»)
  final Widget? trailing;

  /// `false` بۆ دیالۆگ (دەسکی نییە)
  final bool handle;

  /// بۆشایی لاکان؛ 0 ئەگەر پەنجەرەکە خۆی padding ی هەبێت
  final double inset;
  final bool? onDark;

  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.color = AppColors.primary,
    this.trailing,
    this.handle = true,
    this.inset = 20,
    this.onDark,
  });

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? Color.lerp(color, Colors.white, 0.45)! : color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (handle) SheetHandle(onDark: dark),
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(inset, 10, inset == 0 ? 0 : inset - 6, 12),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: dark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: accent, size: 23),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          height: 1.35,
                          color: dark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                          color: dark ? const Color(0xFFB4B7C3) : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              const SizedBox(width: 4),
              // 48px بۆ دەست، بازنە بینراوەکە بچووکترە
              IconButton(
                tooltip: tr('داخستن'),
                onPressed: () => Navigator.pop(context),
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                padding: EdgeInsets.zero,
                icon: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFEFF2F6),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: dark ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ڕیزێکی هەڵبژاردن لە پەنجەرەی خوارەوە
class SheetTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;

  /// لە جیاتی [icon] (بۆ نموونە ئاڵا)
  final Widget? leading;
  final Color color;
  final bool selected;

  /// کاری نەگەڕاوە (سڕینەوە): دەقەکەش سوور دەبێت
  final bool danger;
  final bool? onDark;
  final VoidCallback? onTap;

  const SheetTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.color = AppColors.primary,
    this.selected = false,
    this.danger = false,
    this.onDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final base = danger ? const Color(0xFFD32F3F) : color;
    final accent = dark ? Color.lerp(base, Colors.white, 0.45)! : base;
    final fg = danger ? accent : (dark ? Colors.white : AppColors.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected ? accent.withValues(alpha: dark ? 0.16 : 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          selected: selected,
          minTileHeight: 56,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          leading: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: leading ?? Icon(icon, color: accent, size: 22),
          ),
          title: Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.4, color: fg),
          ),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: dark ? const Color(0xFFB4B7C3) : AppColors.textSecondary,
                  ),
                ),
          trailing: selected ? Icon(Icons.check_circle_rounded, color: accent, size: 22) : null,
        ),
      ),
    );
  }
}
