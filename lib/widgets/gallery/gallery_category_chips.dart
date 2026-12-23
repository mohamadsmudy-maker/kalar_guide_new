import 'package:flutter/material.dart';
import '../../models/gallery/gallery_category_registry.dart';
import '../../l10n/tr.dart';
import '../common/filter_pill.dart';

class GalleryCategoryChips extends StatelessWidget {
  final String? selectedId;
  final Map<String, int> counts;
  final ValueChanged<String?> onSelected;

  /// بۆ بەکارهێنەر: بەشی بێ وێنە پیشان مەدە
  final bool hideEmpty;

  const GalleryCategoryChips({
    super.key,
    required this.selectedId,
    required this.counts,
    required this.onSelected,
    this.hideEmpty = false,
  });

  @override
  Widget build(BuildContext context) {
    final cats = [
      for (final c in GalleryCategoryRegistry.all)
        if (!hideEmpty || (counts[c.id] ?? 0) > 0 || selectedId == c.id) c,
    ];
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    return FilterPillRow(
      children: [
        FilterPill(
          label: tr('هەموو'),
          icon: Icons.apps_rounded,
          count: total,
          selected: selectedId == null,
          onTap: () => onSelected(null),
        ),
        for (final c in cats)
          FilterPill(
            label: tr(c.label),
            icon: c.icon,
            color: c.color,
            count: counts[c.id] ?? 0,
            selected: selectedId == c.id,
            onTap: () => onSelected(c.id),
          ),
      ],
    );
  }
}
