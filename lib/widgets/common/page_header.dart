import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';

/// 🧭 سەرپەڕەی هاوبەشی هەموو پەڕەکان.
///
/// یاسای دیزاین: سەرپەڕەی ڕەنگاوڕەنگ (hero) تەنها بۆ ئەو پەڕانەیە کە لە
/// سەرپەڕەکەدا وێنە یان ژمارەی ڕاستەقینە هەیە (نرخ، شوێن، گەڕەک). هەموو
/// پەڕەکانی تر ئەم شریتە سادەیە بەکاردێنن، بۆ ئەوەی ئەپەکە یەک ڕووخسار بێت.
/// ڕەنگ و ستایلی `AppBar` ی ئاسایی لە `AppTheme.appBarTheme` دێت؛ لە شاشەکاندا
/// دووبارە دیاری مەکە.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 18,
            height: 1.25,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (sub != null && sub.isNotEmpty)
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
      ],
    );
  }
}

/// هەمان سەرپەڕە بۆ ناو `CustomScrollView`
class SliverPageBar extends StatelessWidget {
  const SliverPageBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onMenu,
    this.actions,
    this.bottom,
  });

  final String title;
  final String? subtitle;

  /// ئەگەر هەبێت دوگمەی مێنیو دەردەکەوێت (تابەکانی شاشەی سەرەکی)
  final VoidCallback? onMenu;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    final menu = onMenu;
    return SliverAppBar(
      pinned: true,
      leading: menu == null ? null : MenuButton(onTap: menu),
      title: PageTitle(title, subtitle: subtitle),
      actions: [...?actions, const SizedBox(width: 6)],
      bottom: bottom,
    );
  }
}

/// ☰ دوگمەی مێنیو — هەمان شێوە لە هەموو تابەکاندا
class MenuButton extends StatelessWidget {
  const MenuButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.menu_rounded),
      tooltip: tr('مێنیو'),
      onPressed: () {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }
}

/// بازنەی بارکردنی بچووک لە جێی ئایکۆنی سەرپەڕە
class BarSpinner extends StatelessWidget {
  const BarSpinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
}
