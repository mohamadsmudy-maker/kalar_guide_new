import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/tr.dart';

/// 💎 ناڤیگەیشنی ژێرەوە
///
///  • هەموو بەشەکان لە یەک ئاستدان و ناوەکانیان هەمیشە دیارن
///  • بەشی چالاک: پاشبنەمایەکی ڕەنگاوی نەرم لە پشت ئایکۆنەکە + ناوی تۆخ
///  • RTL/LTR، دۆخی تاریک، badge، `onReselect`، Semantics
class ProBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<ProNavItem> items;
  final Color? activeColor;
  final bool enableHaptics;

  /// بانگ دەکرێت کاتێک tab ی هەڵبژێردراو دووبارە دەگیرێت
  final ValueChanged<int>? onReselect;

  const ProBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.activeColor,
    this.enableHaptics = true,
    this.onReselect,
  }) : assert(items.length >= 2, 'ProBottomNav needs at least 2 items');

  static const double _baseBarHeight = 66;

  void _tap(int i) {
    if (enableHaptics) HapticFeedback.selectionClick();
    if (i == currentIndex) {
      onReselect?.call(i);
    } else {
      onTap(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    final active = activeColor ??
        (isDark ? const Color(0xFF8B5CF6) : const Color(0xFF1976D2));
    final barColor = isDark ? const Color(0xFF1E2233) : Colors.white;
    final inactive = isDark ? const Color(0xFF8A90A8) : const Color(0xFF5B6270);

    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    final barHeight = _baseBarHeight + (scale - 1) * 24;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: barColor,
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0x140F2A55),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.4)
                : const Color(0x140F2A55),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomPadding),
        child: SizedBox(
          height: barHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavTile(
                    item: items[i],
                    index: i,
                    total: items.length,
                    isActive: i == currentIndex,
                    activeColor: active,
                    inactiveColor: inactive,
                    barColor: barColor,
                    onTap: () => _tap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  final ProNavItem item;
  final int index;
  final int total;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;
  final Color barColor;
  final VoidCallback onTap;

  const _NavTile({
    required this.item,
    required this.index,
    required this.total,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
    required this.barColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    const dur = Duration(milliseconds: 220);
    return Semantics(
      button: true,
      selected: isActive,
      label: '${tr(item.label)}, ${index + 1}/$total',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: reduceMotion ? Duration.zero : dur,
              curve: Curves.easeOutCubic,
              width: isActive ? 60 : 44,
              height: 32,
              decoration: BoxDecoration(
                color: isActive
                    ? activeColor.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    isActive ? item.activeIcon : item.icon,
                    color: isActive ? activeColor : inactiveColor,
                    size: 24,
                  ),
                  if (item.badge > 0)
                    PositionedDirectional(
                      top: -4,
                      end: -8,
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 16, minHeight: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD32F2F),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: barColor, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            tr(item.badge > 99 ? '99+' : '${item.badge}'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr(item.label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
                      .copyWith(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w900 : FontWeight.w600,
                color: isActive ? activeColor : inactiveColor,
                height: 1.1,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 📦 مۆدێلی ئایتم
// ═══════════════════════════════════════════════════════════
class ProNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  /// ژمارەی badge (0 = شاراوە)
  final int badge;

  const ProNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badge = 0,
  });
}
