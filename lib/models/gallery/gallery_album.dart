import 'package:flutter/foundation.dart';

import 'gallery_category_registry.dart';

/// 🗂️ ئەلبومی گەلەری — فۆڵدەرێک بۆ چەند وێنەیەکی یەک بابەت (سروشت، فێستیڤاڵ...)
@immutable
class GalleryAlbum {
  final String id;
  final String title;
  final String description;
  final String categoryId;
  final String? coverUrl;
  final DateTime? createdAt;

  const GalleryAlbum({
    required this.id,
    required this.title,
    this.description = '',
    this.categoryId = GalleryCategoryRegistry.defaultId,
    this.coverUrl,
    this.createdAt,
  });

  factory GalleryAlbum.fromMap(Map<String, dynamic> m) => GalleryAlbum(
        id: m['id']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        categoryId: (m['category']?.toString().isNotEmpty ?? false)
            ? m['category'].toString()
            : GalleryCategoryRegistry.defaultId,
        coverUrl: (m['cover_url']?.toString().isNotEmpty ?? false) ? m['cover_url'].toString() : null,
        createdAt: m['created_at'] != null ? DateTime.tryParse(m['created_at'].toString()) : null,
      );
}
