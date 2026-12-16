import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../models/gallery/gallery_album.dart';
import '../../models/gallery/gallery_category_registry.dart';
import '../../utils/gallery_helpers.dart';
import '../common/net_image.dart';

/// 🗂️ کارتی ئەلبوم: وێنەی بەرگ + دوو پەڕەی پشتەوە (شێوەی فۆڵدەر)، ناو و ژمارە
class GalleryAlbumCard extends StatelessWidget {
  final GalleryAlbum album;
  final String? coverUrl;
  final int count;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const GalleryAlbumCard({
    super.key,
    required this.album,
    required this.coverUrl,
    required this.count,
    required this.isDark,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cat = GalleryCategoryRegistry.byId(album.categoryId);
    final layer = isDark ? const Color(0xFF2E3442) : const Color(0xFFDDE3EE);
    return Semantics(
      button: true,
      label: trf('ئەلبومی {0}، {1} وێنە', [album.title, toLocalDigits('$count')]),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          children: [
            // 📚 پەڕەکانی پشتەوە
            Positioned.fill(
              top: 0,
              bottom: 14,
              left: 14,
              right: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: layer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            Positioned.fill(
              top: 6,
              bottom: 8,
              left: 7,
              right: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: layer,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            Positioned.fill(
              top: 12,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (coverUrl != null)
                        NetImage(
                          imageUrl: coverUrl!,
                          fit: BoxFit.cover,
                          memCacheWidth: 600,
                          placeholder: (_, __) => ColoredBox(color: layer),
                          errorWidget: (_, __, ___) => _empty(cat.color),
                        )
                      else
                        _empty(cat.color),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xC0000000)],
                            stops: [0.45, 1],
                          ),
                        ),
                      ),
                      // 🔢 ژمارەی وێنە
                      PositionedDirectional(
                        top: 10,
                        start: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.photo_library_rounded, color: Colors.white, size: 12),
                              const SizedBox(width: 4),
                              Text(
                                toLocalDigits('$count'),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        start: 12,
                        end: 12,
                        bottom: 10,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.folder_rounded, color: cat.color.withValues(alpha: 0.95), size: 15),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    tr(cat.label),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.85),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              tr(album.title),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.25,
                                fontWeight: FontWeight.w900,
                                shadows: [Shadow(blurRadius: 6, color: Colors.black54)],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(Color c) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [c, Color.lerp(c, AppColors.primary, 0.5)!]),
        ),
        child: const Icon(Icons.photo_library_rounded, color: Colors.white70, size: 40),
      );
}
