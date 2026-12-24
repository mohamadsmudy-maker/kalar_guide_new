import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../services/local_favorites.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'package:kalar_guide_new/config/app_colors.dart';

import '../l10n/tr.dart';
import '../models/gallery/gallery_category_registry.dart';
import '../models/gallery/gallery_image.dart';
import '../services/gallery/image_export.dart';
import '../utils/gallery_helpers.dart';
import 'feedback/app_snack_bar.dart';

/// 🖼️ بینەری وێنەی تەواو — بۆ گەلەری و هەموو شوێنەکان
class FullScreenImageViewer extends StatefulWidget {
  final String imageUrl;
  final String imageTitle;

  /// زانیاری ئارەزوومەندانە بۆ پانێڵی خوارەوە
  final String? category;
  final IconData? categoryIcon;
  final int? views;
  final DateTime? date;

  /// چەند وێنەیەک (ئەلبوم/گەلەری): بە ڕاکێشان دەگۆڕدرێن. null = تەنها [imageUrl]
  final List<GalleryImage>? images;
  final int initialIndex;

  /// کاتێک وێنەیەکی تر دەبینرێت (بۆ ژمارەی بینین)
  final void Function(GalleryImage)? onImageShown;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    required this.imageTitle,
    this.category,
    this.categoryIcon,
    this.views,
    this.date,
    this.images,
    this.initialIndex = 0,
    this.onImageShown,
  });

  /// بینەر بۆ لیستێک وێنەی گەلەری، لە [index] ـەوە دەست پێدەکات
  factory FullScreenImageViewer.gallery(List<GalleryImage> images, int index,
      {void Function(GalleryImage)? onImageShown}) {
    final i = images[index];
    final cat = GalleryCategoryRegistry.byId(i.categoryId);
    return FullScreenImageViewer(
      imageUrl: i.imageUrl,
      imageTitle: i.title,
      category: cat.label,
      categoryIcon: cat.icon,
      views: i.views,
      date: i.createdAt,
      images: images,
      initialIndex: index,
      onImageShown: onImageShown,
    );
  }

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  bool _showControls = true;
  late int _index = widget.initialIndex;
  late final PageController _pages =
      PageController(initialPage: widget.initialIndex);
  bool _saving = false;
  bool _sharing = false;

  List<GalleryImage>? get _list =>
      (widget.images?.isNotEmpty ?? false) ? widget.images : null;
  GalleryImage? get _cur => _list?[_index];
  String get _url => _cur?.imageUrl ?? widget.imageUrl;
  String get _title => _cur?.title ?? widget.imageTitle;
  String? get _category => _cur != null
      ? GalleryCategoryRegistry.byId(_cur!.categoryId).label
      : widget.category;
  IconData? get _categoryIcon => _cur != null
      ? GalleryCategoryRegistry.byId(_cur!.categoryId).icon
      : widget.categoryIcon;
  int? get _views => _cur != null
      ? (_index == widget.initialIndex
          ? widget.views ?? _cur!.views
          : _cur!.views + 1)
      : widget.views;
  DateTime? get _date => _cur?.createdAt ?? widget.date;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _onPage(int i) {
    setState(() => _index = i);
    final img = _list?[i];
    if (img != null) widget.onImageShown?.call(img);
  }

  Future<void> _save() async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() => _saving = true);
    final m = ScaffoldMessenger.of(context);
    try {
      final ok = await ImageExport.save(_url);
      m.showSnackBar(AppSnackBar(
        content:
            Text(tr(ok ? 'وێنەکە پاشەکەوت کرا' : 'ڕێگەی پاشەکەوتکردن نەدرا')),
        kind: ok ? AppMessageKind.success : AppMessageKind.warning,
      ));
    } catch (_) {
      m.showSnackBar(AppSnackBar(
          kind: AppMessageKind.error,
          content: Text(tr('نەتوانرا وێنەکە دابگیرێت')),));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    HapticFeedback.selectionClick();
    setState(() => _sharing = true);
    try {
      await ImageExport.share(_url, _title);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(
            kind: AppMessageKind.error,
            content: Text(tr('نەتوانرا وێنەکە هاوبەش بکرێت')),));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Widget _busyOr(bool busy, IconData icon, String tip, VoidCallback onTap) =>
      IconButton(
        tooltip: tr(tip),
        onPressed: busy ? null : onTap,
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.2, color: Colors.white))
            : Icon(icon, color: Colors.white),
      );

  @override
  void initState() {
    super.initState();
    // 🔆 خۆکارانە دوگمەکان بشارەوە دوای ٣ چرکە
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  bool get _hasInfo =>
      _category != null || _views != null || _date != null || _list != null;

  String _digits(String s) => AppLang.isRtl ? toLocalDigits(s) : s;

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _buildInfo() {
    final d = _date?.toLocal();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.black.withValues(alpha: 0.75), Colors.transparent],
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (_list != null && _list!.length > 1)
            _pill(Icons.collections_rounded,
                _digits('${_index + 1} / ${_list!.length}')),
          if (_category != null)
            _pill(_categoryIcon ?? Icons.photo_library_rounded, tr(_category!)),
          if (_views != null)
            _pill(Icons.visibility_rounded,
                trf('{0} بینین', [_digits('$_views')])),
          if (d != null)
            _pill(
                Icons.calendar_today_rounded,
                _digits(
                    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 🖼️ وێنە بە PhotoView (zoom + pan)
          Center(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _showControls = !_showControls);
              },
              child: PhotoViewGallery.builder(
                itemCount: _list?.length ?? 1,
                pageController: _pages,
                onPageChanged: _onPage,
                builder: (context, index) {
                  final url = _list?[index].imageUrl ?? widget.imageUrl;
                  return PhotoViewGalleryPageOptions(
                    imageProvider: kIsWeb
                        ? NetworkImage(url,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.prefer)
                        : CachedNetworkImageProvider(url),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 3,
                    heroAttributes: PhotoViewHeroAttributes(
                      tag: 'gallery_$url',
                    ),
                  );
                },
                backgroundDecoration: const BoxDecoration(
                  color: Colors.black,
                ),
                loadingBuilder: (context, event) => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                scrollPhysics: const BouncingScrollPhysics(),
              ),
            ),
          ),

          // 🔙 دوگمەی گەڕانەوە + ناونیشان
          AnimatedOpacity(
            opacity: _showControls ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.6),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(context),
                          tooltip: tr('گەڕانەوە'),
                        ),
                        Expanded(
                          child: Text(
                            tr(_title),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: LocalFavorites.changes,
                          builder: (context, _, __) {
                            final fav = LocalFavorites.contains(
                                LocalFavorites.gallery, _url);
                            return IconButton(
                              tooltip: tr('دڵخواز'),
                              icon: Icon(
                                fav
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: fav
                                    ? const Color(0xFFFF4D67)
                                    : Colors.white,
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                LocalFavorites.toggle(LocalFavorites.gallery, {
                                  'key': _url,
                                  'title': _title,
                                  'category': _category,
                                });
                              },
                            );
                          },
                        ),
                        _busyOr(
                            _saving, Icons.download_rounded, 'داگرتن', _save),
                        _busyOr(_sharing, Icons.share_rounded, 'هاوبەشکردن',
                            _share),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (_hasInfo) _buildInfo(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
