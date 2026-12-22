import 'package:flutter/material.dart';
import '../../services/app_settings_service.dart';
import '../../services/local_favorites.dart';
import '../../services/youtube_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../widgets/common/auto_translate.dart';
import '../../widgets/common/optimized_network_image.dart';
import '../../widgets/feedback/app_snack_bar.dart';

/// 🎬 شاشەی ڤیدیۆ و ڕێنماییەکان
/// وێنۆچکەی یوتیووب ئەگەر بەستەرەکە یوتیووب بێت
String? youtubeThumb(String url) => YoutubeService.thumbnail(url);

class UserVideosScreen extends StatefulWidget {
  const UserVideosScreen({super.key});

  @override
  State<UserVideosScreen> createState() => _UserVideosScreenState();
}

class _UserVideosScreenState extends State<UserVideosScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  String? _category; // null = هەموو
  String _channelUrl = '';

  @override
  void initState() {
    super.initState();
    _loadChannel();
  }

  Future<void> _loadChannel({bool refresh = false}) async {
    final v = await AppSettingsService.getString(AppSettingsService.youtubeChannel, refresh: refresh);
    if (mounted && v != _channelUrl) setState(() => _channelUrl = v);
  }

  // ڤیدیۆی شاراوە (is_active = false) تەنها لە بەشی ئەدمین دەردەکەوێت
  Future<List<Map<String, dynamic>>> _load() => Supabase.instance.client
      .from('videos')
      .select()
      .or('is_active.is.null,is_active.eq.true')
      .order('id', ascending: false);

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    _loadChannel(refresh: true);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url.trim());
    final ok = uri != null &&
        uri.hasScheme &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(kind: AppMessageKind.error, content: Text(tr('نەتوانرا ڤیدیۆکە بکرێتەوە'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkBackground
            : const Color(0xFFF7F5F8),
        appBar: AppBar(
          title: Text(
            tr("ڤیدیۆ و ڕێنماییەکان 🎬"),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }
              if (snapshot.hasError) {
                return _message(
                  icon: Icons.wifi_off_rounded,
                  color: const Color(0xFFAD5F1C),
                  title: tr('بارکردن سەرکەوتوو نەبوو'),
                  subtitle: tr('پەیوەندی ئینتەرنێت بپشکنە و دووبارە هەوڵ بدەرەوە'),
                  action: true,
                );
              }
              final videos = snapshot.data ?? [];
              if (videos.isEmpty) {
                return _message(
                  icon: Icons.video_library_rounded,
                  color: AppColors.primary,
                  title: tr('هێشتا هیچ ڤیدیۆیەک نییە'),
                  subtitle: tr('ڤیدیۆی ڕێنمایی بەم زووانە لێرە دادەنرێن'),
                );
              }
              final cats = YoutubeService.categories.keys
                  .where((k) => videos.any((v) => (v['category'] ?? 'general') == k))
                  .toList();
              final shown = _category == null
                  ? videos
                  : videos.where((v) => (v['category'] ?? 'general') == _category).toList();
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (_channelUrl.isNotEmpty) _channelCard(),
                  if (cats.length > 1) _chips(cats),
                  for (final v in shown) _card(v),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    bool action = false,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 80),
      children: [
        Center(
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 52, color: color),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.6),
        ),
        if (action) ...[
          const SizedBox(height: 20),
          Center(
            child: FilledButton.icon(
              onPressed: _refresh,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(tr('دووبارە هەوڵدانەوە')),
            ),
          ),
        ],
      ],
    );
  }

  Widget _channelCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(_channelUrl),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF0033),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.smart_display_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('کەناڵی یوتیووبی ڕێبەری کەلار'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(tr('سەبسکرایب بکە تا ڤیدیۆ نوێکان لەدەست نەدەیت'),
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.grey.shade600)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _open(_channelUrl),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF0033),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(tr('سەبسکرایب'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chips(List<String> cats) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget chip(String? key, String label) {
      final sel = _category == key;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: sel,
          showCheckmark: false,
          onSelected: (_) => setState(() => _category = key),
          selectedColor: AppColors.primary,
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: sel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF4A5060)),
          ),
          side: BorderSide(color: sel ? AppColors.primary : (isDark ? AppColors.darkBorder : const Color(0xFFE3E6EE))),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            chip(null, tr('هەموو')),
            for (final k in cats) chip(k, tr(YoutubeService.categoryLabel(k))),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> vid) {
    final url = '${vid['video_url'] ?? ''}';
    final stored = '${vid['thumbnail_url'] ?? ''}'.trim();
    final thumb = stored.isNotEmpty ? stored : youtubeThumb(url);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final title = '${vid['title'] ?? ''}';
    final desc = '${vid['description'] ?? ''}';
    final placeholder = Container(
      color: AppColors.primary.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: Icon(Icons.movie_rounded,
          size: 48, color: AppColors.primary.withValues(alpha: 0.5)),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        shadowColor: Colors.black12,
        child: InkWell(
          onTap: url.isEmpty ? null : () => _open(url),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (thumb != null)
                      OptimizedNetworkImage(
                        imageUrl: thumb,
                        fit: BoxFit.cover,
                        fallback: placeholder,
                      )
                    else
                      placeholder,
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x66000000)],
                        ),
                      ),
                    ),
                    if (YoutubeService.isShort(url))
                      PositionedDirectional(
                        top: 10,
                        start: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF0033),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('Shorts',
                              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    // ❤️ دڵخواز
                    PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: ValueListenableBuilder<int>(
                        valueListenable: LocalFavorites.changes,
                        builder: (context, _, __) {
                          final fav = LocalFavorites.contains(LocalFavorites.videos, url);
                          return Material(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: tr('دڵخواز'),
                              onPressed: url.isEmpty
                                  ? null
                                  : () => LocalFavorites.toggle(LocalFavorites.videos, {
                                        'key': url,
                                        'title': title,
                                        'description': desc,
                                        'thumb': thumb,
                                      }),
                              icon: Icon(
                                fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: fav ? const Color(0xFFFF4D67) : Colors.white,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 12),
                          ],
                        ),
                        child: const Icon(Icons.play_arrow_rounded,
                            size: 36, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AutoTranslate(
                      text: title,
                      lang: AppLang.code,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    if (desc.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      AutoTranslate(
                        text: desc,
                        lang: AppLang.code,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade600,
                            height: 1.5),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
