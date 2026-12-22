import 'package:flutter/material.dart';
import '../../models/gallery/gallery_image.dart';
import '../../l10n/tr.dart';
import '../feedback/app_sheet.dart';

enum AdminAction { editTitle, editCategory, moveToAlbum, setCover, delete }

class GalleryAdminOptionsSheet extends StatelessWidget {
  final GalleryImage image;
  final bool isDark;

  /// وێنەکە لە ناو ئەلبومێکدایە → «کردن بە بەرگ» پیشان دەدرێت
  final bool inAlbum;
  const GalleryAdminOptionsSheet({
    super.key,
    required this.image,
    required this.isDark,
    this.inAlbum = false,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppLang.direction,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(title: tr(image.title), icon: Icons.photo_rounded),
            const SizedBox(height: 16),
            SheetTile(title: tr('دەستکاری ناونیشان'), icon: Icons.edit_rounded, onTap: () =>
                  Navigator.pop(context, AdminAction.editTitle)),
            SheetTile(title: tr('گۆڕینی جۆر'), icon: Icons.category_rounded, onTap: () =>
                  Navigator.pop(context, AdminAction.editCategory)),
            SheetTile(title: tr(image.albumId == null ? 'خستنە ناو ئەلبوم' : 'گۆڕینی ئەلبوم'), icon: Icons.drive_file_move_rounded, onTap: () => Navigator.pop(context, AdminAction.moveToAlbum)),
            if (inAlbum)
              SheetTile(title: tr('کردن بە بەرگی ئەلبوم'), icon: Icons.wallpaper_rounded, onTap: () => Navigator.pop(context, AdminAction.setCover)),
            SheetTile(title: tr('سڕینەوە'), icon: Icons.delete_rounded, danger: true, onTap: () => Navigator.pop(context, AdminAction.delete)),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}