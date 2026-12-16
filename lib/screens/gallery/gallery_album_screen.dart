import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../models/gallery/gallery_album.dart';
import '../../models/gallery/gallery_category_registry.dart';
import '../../models/gallery/gallery_image.dart';
import '../../services/gallery/gallery_view_tracker.dart';
import '../../utils/gallery_helpers.dart';
import '../../widgets/common/net_image.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/gallery/gallery_empty_state.dart';

/// 🗂️ ناوەڕۆکی ئەلبومێک: بەرگی گەورە + تۆڕی وێنەکان؛ کردنەوە → بینەر بە ڕاکێشان
class GalleryAlbumScreen extends StatefulWidget {
  final GalleryAlbum album;
  final List<GalleryImage> images;

  /// کاتێک وێنەیەک دەبینرێت (بۆ نوێکردنەوەی ژمارەی بینین لە شاشەی پێشوو)
  final void Function(GalleryImage)? onViewed;

  const GalleryAlbumScreen(
      {super.key, required this.album, required this.images, this.onViewed});

  @override
  State<GalleryAlbumScreen> createState() => _GalleryAlbumScreenState();
}

class _GalleryAlbumScreenState extends State<GalleryAlbumScreen> {
  final _tracker = GalleryViewTracker();
  late List<GalleryImage> _images = List.of(widget.images);

  int get _views => _images.fold(0, (a, i) => a + i.views);

  void _viewed(GalleryImage img) {
    _tracker.increment(img.id);
    widget.onViewed?.call(img);
    final i = _images.indexWhere((e) => e.id == img.id);
    if (i != -1 && mounted) {
      setState(
          () => _images[i] = _images[i].copyWith(views: _images[i].views + 1));
    }
  }

  Future<void> _open(int index) async {
    HapticFeedback.selectionClick();
    final snapshot = List.of(_images);
    _viewed(snapshot[index]);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenImageViewer.gallery(snapshot, index,
            onImageShown: _viewed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cat = GalleryCategoryRegistry.byId(widget.album.categoryId);
    final cover = widget.album.coverUrl ??
        (_images.isNotEmpty ? _images.first.imageUrl : null);

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : const Color(0xFFF4F6FA),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 260,
              collapsedHeight: 60,
              backgroundColor: isDark ? const Color(0xFF1A1A22) : cat.color,
              foregroundColor: Colors.white,
              centerTitle: true,
              title: Text(tr(widget.album.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16)),
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (cover != null)
                      NetImage(
                          imageUrl: cover,
                          fit: BoxFit.cover,
                          memCacheWidth: 1000)
                    else
                      ColoredBox(color: cat.color),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x80000000),
                            Colors.transparent,
                            Color(0xD0000000)
                          ],
                          stops: [0, 0.4, 1],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: 16,
                      end: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _pill(cat.icon, tr(cat.label)),
                              _pill(
                                  Icons.photo_library_rounded,
                                  trf('{0} وێنە',
                                      [toLocalDigits('${_images.length}')])),
                              _pill(Icons.visibility_rounded,
                                  toLocalDigits('$_views')),
                            ],
                          ),
                          if (widget.album.description.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              tr(widget.album.description),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 12.5,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_images.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: GalleryEmptyState(
                    isDark: isDark,
                    message: tr('ئەم ئەلبومە هێشتا وێنەی تێدا نییە')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 28),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _tile(i, isDark),
                    childCount: _images.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(int i, bool isDark) {
    final img = _images[i];
    return Semantics(
      button: true,
      label: img.title,
      child: GestureDetector(
        onTap: () => _open(i),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: NetImage(
            imageUrl: img.imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: 400,
            placeholder: (_, __) => ColoredBox(
                color:
                    isDark ? AppColors.darkBorder : const Color(0xFFE3E8F0)),
            errorWidget: (_, __, ___) => ColoredBox(
              color: isDark ? AppColors.darkBorder : const Color(0xFFE3E8F0),
              child: const Icon(Icons.broken_image_rounded,
                  color: AppColors.textTertiary),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 13),
            const SizedBox(width: 5),
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
}
