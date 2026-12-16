import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../widgets/full_screen_image_viewer.dart';

import '../../config/app_colors.dart';
import '../../models/gallery/gallery_album.dart';
import '../../models/gallery/gallery_category_registry.dart';
import '../../models/gallery/gallery_image.dart';
import '../../services/gallery/gallery_service.dart';
import '../../utils/gallery_helpers.dart';
import '../../widgets/gallery/gallery_admin_options_sheet.dart';
import '../../widgets/gallery/gallery_album_card.dart';
import '../../widgets/gallery/gallery_album_edit_sheet.dart';
import '../../widgets/gallery/gallery_category_chips.dart';
import '../../widgets/gallery/gallery_empty_state.dart';
import '../../widgets/gallery/gallery_error_state.dart';
import '../../widgets/gallery/gallery_image_card.dart';
import '../../widgets/gallery/gallery_shimmer_grid.dart';
import '../../widgets/gallery/gallery_upload_sheet.dart';
import '../../l10n/tr.dart';

class AdminGallery extends StatefulWidget {
  const AdminGallery({super.key});

  @override
  State<AdminGallery> createState() => _AdminGalleryState();
}

class _AdminGalleryState extends State<AdminGallery> {
  final _service = GalleryService();
  final _picker = ImagePicker();
  final _search = TextEditingController();

  List<GalleryImage> _all = [];
  List<GalleryAlbum> _albums = [];

  /// ئەلبومی کراوە (null = هەموو وێنەکان)
  String? _albumFilter;
  Map<String, int> _counts = {};
  String? _selectedCategory;
  bool _loading = true;
  bool _uploading = false;
  int _progress = 0;
  int _total = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // نوێکردنەوەی بێدەنگ: لیستەکە لە شوێنی خۆی دەمێنێت؛ چاوەڕوانی تەنها یەکەم جار یان دوای هەڵە
    setState(() {
      _loading = _loading || _error != null;
      _error = null;
    });
    try {
      final res = await Future.wait([
        _service.fetchAll(),
        _service.countByCategory(),
        _service.fetchAlbums(),
      ]);
      if (!mounted) return;
      setState(() {
        _all = res[0] as List<GalleryImage>;
        _counts = res[1] as Map<String, int>;
        _albums = res[2] as List<GalleryAlbum>;
        if (_albumFilter != null && !_albums.any((a) => a.id == _albumFilter)) _albumFilter = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'هەڵە لە هێنانی داتا';
      });
    }
  }

  List<GalleryImage> get _filtered {
    final q = _search.text.trim().toLowerCase();
    return _all.where((img) {
      if (_albumFilter != null && img.albumId != _albumFilter) return false;
      final cat =
          _selectedCategory == null || img.categoryId == _selectedCategory;
      final matchTitle = q.isEmpty || img.title.toLowerCase().contains(q);
      return cat && matchTitle;
    }).toList();
  }

  GalleryAlbum? get _openAlbum {
    for (final a in _albums) {
      if (a.id == _albumFilter) return a;
    }
    return null;
  }

  int _albumCount(String id) => _all.where((i) => i.albumId == id).length;

  String? _albumCover(GalleryAlbum a) {
    if (a.coverUrl != null) return a.coverUrl;
    for (final i in _all) {
      if (i.albumId == a.id) return i.imageUrl;
    }
    return null;
  }

  /// 📤 یەک یان چەند وێنە بەیەکەوە (بۆ ئەلبومێک یان سەربەخۆ)
  Future<void> _upload() async {
    final List<XFile> picked;
    try {
      picked = await _picker.pickMultiImage(imageQuality: 85, limit: 30);
    } catch (e) {
      _snack(tr('نەتوانرا وێنە هەڵبژێردرێت'), error: true);
      return;
    }
    if (picked.isEmpty) return;

    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showModalBottomSheet<GalleryUploadResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) => GalleryUploadSheet(
        isDark: isDark,
        albums: _albums,
        initialAlbumId: _albumFilter,
        count: picked.length,
      ),
    );
    if (result == null) return;

    setState(() {
      _uploading = true;
      _progress = 0;
      _total = picked.length;
    });
    var failed = 0;
    Object? lastError;
    for (final f in picked) {
      try {
        await _service.upload(
          file: f,
          title: result.title,
          categoryId: result.categoryId,
          albumId: result.albumId,
        );
      } catch (e) {
        failed++;
        lastError = e;
      }
      if (mounted) setState(() => _progress++);
    }
    if (mounted) setState(() => _uploading = false);
    if (failed == 0) {
      _snack(picked.length == 1
          ? tr('وێنە زیادکرا')
          : trf('{0} وێنە زیادکران', [toLocalDigits('${picked.length}')]));
    } else {
      _snack(
          '${trf('{0} وێنە ئەپلۆد نەکران', [toLocalDigits('$failed')])}\n${GalleryService.uploadErrorText(lastError!)}',
          error: true);
    }
    await _load();
  }

  // ── ئەلبومەکان ───────────────────────────────────────────
  Future<GalleryAlbumDraft?> _albumSheet([GalleryAlbum? a]) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<GalleryAlbumDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) => GalleryAlbumEditSheet(album: a, isDark: isDark),
    );
  }

  Future<void> _createAlbum() async {
    final d = await _albumSheet();
    if (d == null) return;
    try {
      final a = await _service.createAlbum(title: d.title, description: d.description, categoryId: d.categoryId);
      _snack(tr('ئەلبوم دروستکرا'));
      setState(() => _albumFilter = a.id);
      await _load();
    } catch (e) {
      _snack('${tr('هەڵە لە دروستکردنی ئەلبوم')}\n$e', error: true);
    }
  }

  Future<void> _editAlbum(GalleryAlbum a) async {
    final d = await _albumSheet(a);
    if (d == null) return;
    try {
      await _service.updateAlbum(a.id, title: d.title, description: d.description, categoryId: d.categoryId);
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە دەستکاریکردن'), error: true);
    }
  }

  Future<void> _deleteAlbum(GalleryAlbum a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AlertDialog(
          title: Text(tr('سڕینەوەی ئەلبوم')),
          content: Text(trf('ئەلبومی "{0}" دەسڕدرێتەوە. وێنەکانی لە گەلەری دەمێننەوە.', [a.title])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('نەخێر'))),
            ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.red, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('بەڵێ'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _service.deleteAlbum(a.id);
      setState(() => _albumFilter = null);
      _snack(tr('سڕایەوە'));
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە سڕینەوە'), error: true);
    }
  }

  Future<void> _moveToAlbum(GalleryImage img) async {
    // '' = دەرکردن لە ئەلبوم، '+' = ئەلبومی نوێ
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.create_new_folder_rounded, color: AppColors.primary),
                  title: Text(tr('ئەلبومی نوێ'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  onTap: () => Navigator.pop(ctx, '+'),
                ),
                if (img.albumId != null)
                  ListTile(
                    leading: const Icon(Icons.folder_off_rounded, color: AppColors.red),
                    title: Text(tr('دەرکردن لە ئەلبوم'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.pop(ctx, ''),
                  ),
                for (final a in _albums)
                  ListTile(
                    leading: Icon(Icons.folder_rounded, color: GalleryCategoryRegistry.byId(a.categoryId).color),
                    title: Text(a.title),
                    trailing: img.albumId == a.id ? const Icon(Icons.check_rounded) : null,
                    onTap: () => Navigator.pop(ctx, a.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (choice == null || choice == img.albumId) return;
    try {
      var target = choice;
      if (choice == '+') {
        final d = await _albumSheet();
        if (d == null) return;
        target = (await _service.createAlbum(title: d.title, description: d.description, categoryId: d.categoryId)).id;
      }
      await _service.setAlbum(img.id, target.isEmpty ? null : target);
      _snack(tr('گۆڕدرا'));
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە گۆڕین'), error: true);
    }
  }

  Future<void> _setCover(GalleryImage img) async {
    final a = _openAlbum;
    if (a == null) return;
    try {
      await _service.updateAlbum(a.id, coverUrl: img.imageUrl);
      _snack(tr('بەرگی ئەلبوم گۆڕدرا'));
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە گۆڕین'), error: true);
    }
  }

  Future<void> _onLongPress(GalleryImage img) async {
    HapticFeedback.mediumImpact();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final action = await showModalBottomSheet<AdminAction>(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) => GalleryAdminOptionsSheet(image: img, isDark: isDark, inAlbum: _albumFilter != null),
    );
    if (action == null) return;
    switch (action) {
      case AdminAction.editTitle:
        await _editTitle(img);
        break;
      case AdminAction.editCategory:
        await _editCategory(img);
        break;
      case AdminAction.moveToAlbum:
        await _moveToAlbum(img);
        break;
      case AdminAction.setCover:
        await _setCover(img);
        break;
      case AdminAction.delete:
        await _delete(img);
        break;
    }
  }

  Future<void> _editTitle(GalleryImage img) async {
    final c = TextEditingController(text: img.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AlertDialog(
          title: Text(tr('دەستکاری ناونیشان')),
          content: TextField(
            controller: c,
            autofocus: true,
            maxLength: 120,
            decoration: InputDecoration(hintText: tr('ناونیشان')),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(tr('پاشگەزبوونەوە'))),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, c.text.trim()),
                child: Text(tr('پاشەکەوتکردن'))),
          ],
        ),
      ),
    );
    c.dispose();
    if (title == null || title.isEmpty) return;
    try {
      await _service.updateTitle(img.id, title);
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە دەستکاریکردن'), error: true);
    }
  }

  Future<void> _editCategory(GalleryImage img) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: GalleryCategoryRegistry.all
                .map((c) => ListTile(
                      leading: Icon(c.icon, color: c.color),
                      title: Text(tr(c.label)),
                      trailing: img.categoryId == c.id
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(ctx, c.id),
                    ))
                .toList(),
          ),
        ),
      ),
    );
    if (selected == null || selected == img.categoryId) return;
    try {
      await _service.updateCategory(img.id, selected);
      await _load();
    } catch (_) {
      _snack(tr('هەڵە لە گۆڕین'), error: true);
    }
  }

  Future<void> _delete(GalleryImage img) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AlertDialog(
          title: Text(tr('سڕینەوە')),
          content: Text(trf('ئایا دڵنیایت لە سڕینەوەی "{0}"؟', [img.title])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('نەخێر'))),
            ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('بەڵێ'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _service.delete(img);
      setState(() => _all.removeWhere((e) => e.id == img.id));
      _snack(tr('سڕایەوە'));
    } catch (_) {
      _snack(tr('هەڵە لە سڕینەوە'), error: true);
    }
  }

  void _snack(String m, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content:
            Text(tr(m), style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: error ? AppColors.red : AppColors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final items = _filtered;

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: Text(tr('بەڕێوەبردنی گەلەری'),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          centerTitle: true,
          backgroundColor: isDark ? AppColors.darkCard : AppColors.primary,
          foregroundColor: Colors.white,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('گەڕان بەپێی ناونیشان...'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? AppColors.darkCard : AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            GalleryCategoryChips(
              isDark: isDark,
              selectedId: _selectedCategory,
              counts: _counts,
              onSelected: (id) => setState(() => _selectedCategory = id),
            ),
            _buildAlbums(isDark),
            if (_uploading)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: _total > 0 ? _progress / _total : null,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(toLocalDigits('$_progress / $_total'),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Expanded(child: _buildBody(isDark, items)),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _uploading ? null : _upload,
          backgroundColor: AppColors.primary,
          icon: const Icon(Icons.add_photo_alternate_rounded,
              color: Colors.white),
          label: Text(
            tr(_uploading ? 'چاوەڕوان بە...' : (_albumFilter != null ? 'وێنە بۆ ئەلبوم' : 'وێنەی نوێ')),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark, List<GalleryImage> items) {
    if (_loading) return GalleryShimmerGrid(isDark: isDark, count: 4);
    if (_error != null) {
      return GalleryErrorState(
        isDark: isDark,
        message: _error!,
        onRetry: _load,
      );
    }
    if (items.isEmpty) {
      return GalleryEmptyState(
        isDark: isDark,
        message: _search.text.isNotEmpty
            ? tr('هیچ ئەنجامێک نەدۆزرایەوە')
            : tr(_albumFilter != null ? 'ئەم ئەلبومە هێشتا وێنەی تێدا نییە' : 'گەلەری بەتاڵە'),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: GridView.builder(
        // ignore: deprecated_member_use — scrollCacheExtent needs a newer Flutter
        cacheExtent: 800,
        padding: const EdgeInsets.all(12).copyWith(bottom: 100),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => GalleryImageCard(
          image: items[i],
          isDark: isDark,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenImageViewer.gallery(items, i),
            ),
          ),
          onLongPress: () => _onLongPress(items[i]),
        ),
      ),
    );
  }

  /// 🗂️ ڕیزی ئەلبومەکان + دوگمەی ئەلبومی نوێ؛ ئەلبومی کراوە → شریتی کردارەکان
  Widget _buildAlbums(bool isDark) {
    final open = _openAlbum;
    if (open != null) {
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: tr('هەموو وێنەکان'),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() => _albumFilter = null),
            ),
            const Icon(Icons.folder_open_rounded, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${open.title} • ${trf('{0} وێنە', [toLocalDigits('${_albumCount(open.id)}')])}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
            ),
            IconButton(
              tooltip: tr('دەستکاری ئەلبوم'),
              icon: const Icon(Icons.edit_rounded, color: AppColors.primary),
              onPressed: () => _editAlbum(open),
            ),
            IconButton(
              tooltip: tr('سڕینەوەی ئەلبوم'),
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
              onPressed: () => _deleteAlbum(open),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        itemCount: _albums.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Semantics(
              button: true,
              label: tr('ئەلبومی نوێ'),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _createAlbum,
                child: Container(
                  width: 96,
                  margin: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.create_new_folder_rounded, color: AppColors.primary, size: 30),
                      const SizedBox(height: 6),
                      Text(tr('ئەلبومی نوێ'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: AppColors.primary)),
                    ],
                  ),
                ),
              ),
            );
          }
          final a = _albums[i - 1];
          return SizedBox(
            width: 120,
            child: GalleryAlbumCard(
              album: a,
              coverUrl: _albumCover(a),
              count: _albumCount(a.id),
              isDark: isDark,
              onTap: () => setState(() => _albumFilter = a.id),
              onLongPress: () => _editAlbum(a),
            ),
          );
        },
      ),
    );
  }
}
