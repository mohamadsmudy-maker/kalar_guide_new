import 'package:flutter/material.dart';

import '../../l10n/tr.dart';

/// کارتێکی تۆڕ (داشبۆردی شێوازی کۆمپیوتەر)
class WideTile {
  const WideTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;
}

/// 🖥️ تۆڕی کارت بۆ شاشەی پان: ئایکۆن لە سەرەوە، ناونیشان لە خوارەوە.
/// ژمارەی ستوونەکان بەپێی پانی بەردەست دەگۆڕێت.
class WideTileGrid extends StatelessWidget {
  const WideTileGrid({super.key, required this.tiles, this.minTileWidth = 230});

  final List<WideTile> tiles;
  final double minTileWidth;

  /// لەم پانییە بەرەوژوور تۆڕ بەکاربهێنە لە جیاتی لیست
  static bool fits(double width) => width >= 640;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = (box.maxWidth / minTileWidth).floor().clamp(2, 6);
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: tiles.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: 150,
        ),
        itemBuilder: (context, i) => _TileCard(tile: tiles[i]),
      );
    });
  }
}

class _TileCard extends StatefulWidget {
  const _TileCard({required this.tile});

  final WideTile tile;

  @override
  State<_TileCard> createState() => _TileCardState();
}

class _TileCardState extends State<_TileCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = widget.tile;
    final fg = isDark ? Colors.white : const Color(0xFF1A1A2E);
    final sub = isDark ? Colors.white60 : const Color(0xFF6B7280);
    // 🖱️ ماوس: کارتەکە کەمێک بەرز دەبێتەوە
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2230) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _hover
                ? t.color.withValues(alpha: 0.45)
                : (isDark ? Colors.white10 : const Color(0xFFE8ECF2)),
          ),
          boxShadow: [
            BoxShadow(
              color: (_hover ? t.color : Colors.black).withValues(alpha: _hover ? 0.18 : 0.04),
              blurRadius: _hover ? 22 : 10,
              offset: Offset(0, _hover ? 10 : 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: t.onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: _hover ? t.color : t.color.withValues(alpha: isDark ? 0.2 : 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(t.icon, color: _hover ? Colors.white : t.color, size: 24),
                      ),
                      const Spacer(),
                      if (t.badge > 0)
                        Container(
                          constraints: const BoxConstraints(minWidth: 24),
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            AppLang.localDigits('${t.badge}'),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        )
                      else
                        Icon(
                          AppLang.isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                          size: 18,
                          color: _hover ? t.color : sub.withValues(alpha: 0.6),
                        ),
                    ],
                  ),
                  const Spacer(),
                  Text(t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: fg)),
                  const SizedBox(height: 3),
                  Text(t.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sub)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
