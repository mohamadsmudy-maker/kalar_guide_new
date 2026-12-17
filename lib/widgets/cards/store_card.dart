import '../../models/opening_hours.dart';
import '../opening_hours_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/settings_provider.dart';
import '../common/auto_translate.dart';
import '../common/optimized_network_image.dart';
import '../../l10n/tr.dart';
import '../../utils/place_display.dart';

/// 🏪 کارتی شوێن — ULTRA PRO MAX v2
///
///  • چاکسازی: ripple ی InkWell پێشتر لەپشت باکگراوندی Container ەوە ون دەبوو
///    (decoration ی بەرز ڕووی داپۆشیبوو) — ئێستا Material خۆی ڕەنگ دەگرێت
///  • تیرەکە بە پێی ئاراستەی زمان (RTL/LTR)، نیشانەی پشتڕاستکراو بە PositionedDirectional
///  • دووری: خوار ١ کم = مەتر، ژمارەی ناوخۆیی، یەکەی بە زمان
///  • چیپەکان بە Wrap (لەگەڵ فۆنتی گەورە ناشکێن)
///  • Semantics بۆ screen reader، haptic لەسەر tap
///  • ئارەزوومەندانە: دوگمەی دڵخواز (`onFavoriteTap` + `isFavorite`)
class StoreCard extends StatelessWidget {
  final Map<String, dynamic> store;

  /// دووری بە کیلۆمەتر
  final double? distance;
  final VoidCallback? onTap;

  /// ئەگەر null بێت دوگمەی دڵخواز پیشان نادرێت
  final VoidCallback? onFavoriteTap;
  final bool isFavorite;

  const StoreCard({
    super.key,
    required this.store,
    this.distance,
    this.onTap,
    this.onFavoriteTap,
    this.isFavorite = false,
  });

  static const Color _verifiedColor = Color(0xFF3B82F6);

  static const Map<String, Map<String, String>> _tr = {
    'store': {'ku': 'شوێن', 'ar': 'موقع', 'en': 'Place'},
    'km': {'ku': 'کم', 'ar': 'كم', 'en': 'km'},
    'm': {'ku': 'م', 'ar': 'م', 'en': 'm'},
    'verified': {'ku': 'پشتڕاستکراوە', 'ar': 'موثق', 'en': 'Verified'},
    'fav_add': {'ku': 'زیادکردن بۆ دڵخواز', 'ar': 'إضافة للمفضلة', 'en': 'Add to favorites'},
    'fav_remove': {'ku': 'لابردن لە دڵخواز', 'ar': 'إزالة من المفضلة', 'en': 'Remove from favorites'},
  };

  static String _digits(String s, String lang) {
    if (lang == 'en') return s;
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    for (int i = 0; i < en.length; i++) {
      s = s.replaceAll(en[i], ar[i]);
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.select<SettingsProvider, String>((s) => s.languageId);
    String t(String k) => trRow(_tr[k], lang) ?? k;

    final rawName = store['name']?.toString().trim() ?? '';
    final name = rawName.isEmpty ? t('store') : rawName;
    final address = PlaceDisplay.address(store['address']);
    // ژێربەش (وەک «پەیمانگا») ڕوونترە لە بەشە گشتییەکە
    final sub = store['sub_category']?.toString().trim() ?? '';
    final category =
        sub.isNotEmpty ? sub : (store['category']?.toString().trim() ?? '');
    final image = store['image']?.toString().trim() ?? '';
    final isVerified = store['is_verified'] == true;

    // ڕەنگی بەش (پالێتی ئارام) — هەمان ڕەنگی ئایکۆنەکە
    final accent = PlaceDisplay.colorForPlace(store);
    final hairline = isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE8EDF3);
    final cardColor = isDark ? const Color(0xFF1A1A22) : Colors.white;
    final borderColor = isDark ? Colors.white12 : Colors.grey.shade100;

    // 9999+ = شوێنی بەکارهێنەر نەزانراوە
    final distanceText = distance == null || distance! >= 9999
        ? null
        : distance! < 1
        ? '${_digits('${(distance! * 1000).round()}', lang)} ${t('m')}'
        : '${_digits(distance!.toStringAsFixed(1), lang)} ${t('km')}';

    final hours = OpeningHours.fromJson(store['opening_hours']);

    final semanticsLabel = [
      name,
      address,
      if (category.isNotEmpty) category,
      if (distanceText != null) distanceText,
      if (isVerified) t('verified'),
    ].join(', ');

    final card = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        button: onTap != null,
        label: semanticsLabel,
        excludeSemantics: true,
        onTap: onTap,
        child: Container(
          // سێبەر و دیواری دەرەوە — Material ی ناوەوە ڕەنگ و ripple دەگرێت
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 20,
                offset: const Offset(0, 8),
                spreadRadius: -4,
              ),
              BoxShadow(
                color: accent.withValues(alpha: 0.0),
                blurRadius: 30,
                offset: const Offset(0, 12),
                spreadRadius: -6,
              ),
            ],
          ),
          child: Material(
            color: cardColor,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: borderColor, width: 1.5),
            ),
            child: InkWell(
              onTap: onTap == null
                  ? null
                  : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    // 🖼️ وێنە
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: hairline, width: 1.5),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: image.isNotEmpty
                                ? OptimizedNetworkImage(
                              imageUrl: image,
                              width: 78,
                              height: 78,
                              fit: BoxFit.cover,
                              fallback: _placeholder(store),
                            )
                                : Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    PlaceDisplay.colorForPlace(store).withValues(alpha: 0.18),
                                    PlaceDisplay.colorForPlace(store).withValues(alpha: 0.06),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Icon(
                                PlaceDisplay.iconForPlace(store),
                                color: PlaceDisplay.colorForPlace(store),
                                size: 34,
                              ),
                            ),
                          ),
                        ),
                        if (isVerified)
                          PositionedDirectional(
                            bottom: -2,
                            end: -2,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _verifiedColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cardColor,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.verified_rounded,
                                color: Colors.white,
                                size: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 16),

                    // 📝 زانیاری
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AutoTranslate(
                            text: name,
                            lang: lang,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color:
                              isDark ? Colors.white : AppColors.textPrimary,
                              letterSpacing: 0.2,
                              height: 1.35,
                            ),
                            // ناوی درێژ (وەک ناوی مەڵبەند و ڕێکخراوەکان) تەواو دەردەکەوێت
                            maxLines: 3,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: AutoTranslate(
                                  text: address,
                                  lang: lang,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white60
                                        : Colors.grey.shade600,
                                  ),
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                          if (category.isNotEmpty || distanceText != null || hours != null) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (hours != null) OpenBadge(hours: hours),
                                if (category.isNotEmpty)
                                  _Chip(
                                    color: accent,
                                    child: AutoTranslate(
                                      text: category,
                                      lang: lang,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                if (distanceText != null)
                                  _Chip(
                                    color: AppColors.toneSlate,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.near_me_rounded,
                                            size: 10, color: AppColors.toneSlate),
                                        const SizedBox(width: 3),
                                        Text(
                                          tr(distanceText),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.toneSlate,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // دڵخواز + تیر
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onFavoriteTap != null) ...[
                          Tooltip(
                            message:
                            isFavorite ? t('fav_remove') : t('fav_add'),
                            child: InkResponse(
                              radius: 20,
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                onFavoriteTap!();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  transitionBuilder: (c, a) =>
                                      ScaleTransition(scale: a, child: c),
                                  child: Icon(
                                    isFavorite
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    key: ValueKey(isFavorite),
                                    size: 20,
                                    color: isFavorite
                                        ? AppColors.toneRed
                                        : (isDark
                                        ? Colors.white38
                                        : Colors.grey.shade400),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white10 : Colors.grey.shade50,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? Colors.white12
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color:
                            isDark ? Colors.white54 : Colors.grey.shade500,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // ✨ کارتەکە بە نەرمی دەردەکەوێت (ئەگەر مۆبایلەکە جووڵەی کەم نەکردبێتەوە)
    if (MediaQuery.of(context).disableAnimations) return card;
    return card.animate().fadeIn(duration: 280.ms).slideY(begin: 0.06, end: 0, duration: 320.ms, curve: Curves.easeOutCubic);
  }
}

Widget _placeholder(Map<String, dynamic> store) {
  final c = PlaceDisplay.colorForPlace(store);
  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [c.withValues(alpha: 0.18), c.withValues(alpha: 0.06)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Icon(PlaceDisplay.iconForPlace(store), color: c, size: 34),
  );
}

class _Chip extends StatelessWidget {
  final Color color;
  final Widget child;

  const _Chip({required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
  }
}