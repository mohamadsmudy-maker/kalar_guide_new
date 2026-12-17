import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../models/gallery/gallery_album.dart';
import '../../models/gallery/gallery_category_registry.dart';

class GalleryAlbumDraft {
  final String title;
  final String description;
  final String categoryId;
  const GalleryAlbumDraft(this.title, this.description, this.categoryId);
}

/// 🗂️ دروستکردن/دەستکاریکردنی ئەلبوم: ناو، وەسف، جۆر
class GalleryAlbumEditSheet extends StatefulWidget {
  final GalleryAlbum? album;
  final bool isDark;
  const GalleryAlbumEditSheet({super.key, this.album, required this.isDark});

  @override
  State<GalleryAlbumEditSheet> createState() => _GalleryAlbumEditSheetState();
}

class _GalleryAlbumEditSheetState extends State<GalleryAlbumEditSheet> {
  late final _title = TextEditingController(text: widget.album?.title ?? '');
  late final _desc = TextEditingController(text: widget.album?.description ?? '');
  late String _cat = widget.album?.categoryId ?? GalleryCategoryRegistry.defaultId;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  InputDecoration _dec(String label, String hint) => InputDecoration(
        labelText: tr(label),
        hintText: tr(hint),
        filled: true,
        fillColor: widget.isDark ? AppColors.darkBorder : AppColors.backgroundGrey,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppLang.direction,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.create_new_folder_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(tr(widget.album == null ? 'ئەلبومی نوێ' : 'دەستکاری ئەلبوم'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _title,
                  maxLength: 120,
                  autofocus: widget.album == null,
                  decoration: _dec('ناوی ئەلبوم', 'بۆ نموونە: فێستیڤاڵی نەورۆز ٢٠٢٦'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _desc,
                  maxLength: 1000,
                  minLines: 2,
                  maxLines: 4,
                  decoration: _dec('وەسف (ئارەزوومەندانە)', 'چەند ڕستەیەک دەربارەی ئەلبومەکە'),
                ),
                const SizedBox(height: 6),
                Text(tr('جۆر'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: GalleryCategoryRegistry.all.map((c) {
                    final sel = _cat == c.id;
                    return ChoiceChip(
                      selected: sel,
                      showCheckmark: false,
                      avatar: Icon(c.icon, size: 16, color: sel ? Colors.white : c.color),
                      label: Text(tr(c.label), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      selectedColor: c.color,
                      labelStyle: TextStyle(color: sel ? Colors.white : null),
                      onSelected: (_) => setState(() => _cat = c.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final t = _title.text.trim();
                      if (t.isEmpty) return;
                      Navigator.pop(context, GalleryAlbumDraft(t, _desc.text.trim(), _cat));
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(tr('پاشەکەوتکردن')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
