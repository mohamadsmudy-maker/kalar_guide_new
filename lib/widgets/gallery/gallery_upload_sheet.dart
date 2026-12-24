import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../models/gallery/gallery_album.dart';
import '../../models/gallery/gallery_category.dart';
import '../../models/gallery/gallery_category_registry.dart';
import '../../l10n/tr.dart';
import '../../utils/gallery_helpers.dart';
import '../feedback/app_sheet.dart';

class GalleryUploadResult {
  final String title;
  final String categoryId;

  /// null = بێ ئەلبوم
  final String? albumId;
  const GalleryUploadResult({required this.title, required this.categoryId, this.albumId});
}

/// 📤 شیت بۆ هەڵبژاردنی ناونیشان + جۆر
class GalleryUploadSheet extends StatefulWidget {
  final bool isDark;
  final List<GalleryAlbum> albums;
  final String? initialAlbumId;

  /// ژمارەی وێنە هەڵبژێردراوەکان (زیاتر لە ١ = هەمان ناونیشان بۆ هەمووان)
  final int count;
  const GalleryUploadSheet({
    super.key,
    required this.isDark,
    this.albums = const [],
    this.initialAlbumId,
    this.count = 1,
  });

  @override
  State<GalleryUploadSheet> createState() => _GalleryUploadSheetState();
}

class _GalleryUploadSheetState extends State<GalleryUploadSheet> {
  final _controller = TextEditingController();
  late GalleryCategory _selected;
  String? _albumId;

  @override
  void initState() {
    super.initState();
    _selected = GalleryCategoryRegistry.all.last; // general
    _albumId = widget.initialAlbumId;
    final a = _album;
    if (a != null) {
      _selected = GalleryCategoryRegistry.byId(a.categoryId);
      _controller.text = a.title;
    }
  }

  GalleryAlbum? get _album {
    for (final a in widget.albums) {
      if (a.id == _albumId) return a;
    }
    return null;
  }

  Widget _albumChip(String? id, String label) {
    final selected = _albumId == id;
    return ChoiceChip(
      selected: selected,
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
      avatar: Icon(id == null ? Icons.photo_rounded : Icons.folder_rounded,
          size: 16, color: selected ? Colors.white : AppColors.primary),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(color: selected ? Colors.white : null),
      showCheckmark: false,
      onSelected: (_) => setState(() {
        _albumId = id;
        final a = _album;
        if (a != null) {
          _selected = GalleryCategoryRegistry.byId(a.categoryId);
          if (_controller.text.trim().isEmpty) _controller.text = a.title;
        }
      }),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppLang.direction,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20, 0, 20,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(
                title: widget.count > 1
                    ? trf('{0} وێنە هەڵبژێردران', [toLocalDigits('${widget.count}')])
                    : tr('زانیارییەکانی وێنە'),
                icon: Icons.add_photo_alternate_rounded,
                inset: 0,
              ),
              const SizedBox(height: 16),
              if (widget.albums.isNotEmpty) ...[
                Text(tr('ئەلبوم'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _albumChip(null, tr('بێ ئەلبوم')),
                      for (final a in widget.albums) ...[
                        const SizedBox(width: 8),
                        _albumChip(a.id, a.title),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // ناونیشان
              TextField(
                controller: _controller,
                maxLength: 120,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: tr('ناونیشان'),
                  hintText: tr('بۆ نموونە: چیاى گۆیژە'),
                  filled: true,
                  fillColor: widget.isDark
                      ? AppColors.darkBorder
                      : AppColors.backgroundGrey,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // جۆر
              Text(tr('جۆر'),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: GalleryCategoryRegistry.all.map((c) {
                  final selected = _selected.id == c.id;
                  return GestureDetector(
                    onTap: () => setState(() => _selected = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? c.color
                            : (widget.isDark
                            ? AppColors.darkCard
                            : AppColors.surface),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? c.color
                              : (widget.isDark
                              ? AppColors.darkBorder
                              : Colors.grey.shade300),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(c.icon,
                              size: 16,
                              color: selected ? Colors.white : c.color),
                          const SizedBox(width: 6),
                          Text(
                            tr(c.label),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? Colors.white
                                  : (widget.isDark
                                  ? Colors.white70
                                  : AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final title = _controller.text.trim();
                    if (title.isEmpty) return;
                    Navigator.pop(
                      context,
                      GalleryUploadResult(
                        title: title,
                        categoryId: _selected.id,
                        albumId: _albumId,
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tr('پاشەکەوتکردن')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}