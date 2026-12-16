import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../services/app_settings_service.dart';
import '../../services/link_preview_service.dart';
import '../../services/youtube_service.dart';
import '../../utils/db_errors.dart';
import '../../widgets/common/optimized_network_image.dart';

const _red = Color(0xFFDC3545);
const _green = Color(0xFF0F9D7A);
const _ytRed = Color(0xFFFF0033);

void _snack(BuildContext context, String text, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), backgroundColor: color),
  );
}

Future<void> _launch(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  final ok = uri != null && uri.hasScheme && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) _snack(context, tr('نەتوانرا لینکەکە بکرێتەوە'), _red);
}

/// 🎬 شاشەی بەڕێوەبردنی ڤیدیۆکان
class AdminVideosScreen extends StatefulWidget {
  const AdminVideosScreen({super.key});

  @override
  State<AdminVideosScreen> createState() => _AdminVideosScreenState();
}

class _AdminVideosScreenState extends State<AdminVideosScreen> {
  bool _isLoading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _videosList = [];
  String _channelUrl = '';
  String _query = '';
  String? _category; // null = هەموو
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchVideos();
    AppSettingsService.getString(AppSettingsService.youtubeChannel, refresh: true).then((v) {
      if (mounted) setState(() => _channelUrl = v);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchVideos() async {
    if (!mounted) return;
    setState(() {
      _isLoading = _isLoading || _error != null;
      _error = null;
    });
    try {
      final res = await Supabase.instance.client.from('videos').select().order('id', ascending: false);
      if (mounted) {
        setState(() {
          _videosList = List<Map<String, dynamic>>.from(res as List);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Fetch videos error: $e');
      if (mounted) {
        setState(() {
          _error = '$e';
          _isLoading = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    return _videosList.where((v) {
      if (_category != null && (v['category'] ?? 'general') != _category) return false;
      if (q.isEmpty) return true;
      return '${v['title'] ?? ''} ${v['description'] ?? ''} ${v['video_url'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _deleteVideo(Map<String, dynamic> vid) async {
    if (_busy) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(tr('سڕینەوەی ڤیدیۆ')),
          content: Text(tr('ئایا دڵنیایت لە سڕینەوەی ئەم ڤیدیۆیە؟')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('نەخێر'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _red, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('سڕینەوە')),
            ),
          ],
        ),
      ),
    );
    if (confirm != true) return;
    if (mounted) setState(() => _busy = true);
    try {
      expectChanged(await Supabase.instance.client.from('videos').delete().eq('id', vid['id']).select('id'));
      await _fetchVideos();
      if (mounted) _snack(context, tr('ڤیدیۆکە سڕایەوە'), _green);
    } catch (e) {
      debugPrint('❌ Delete video error: $e');
      if (mounted) _snack(context, friendlyDbError(e), _red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> vid, bool on) async {
    final old = vid['is_active'];
    setState(() => vid['is_active'] = on);
    try {
      expectChanged(await Supabase.instance.client
          .from('videos')
          .update({'is_active': on, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', vid['id'])
          .select('id'));
      if (mounted) {
        _snack(context, on ? tr('ڤیدیۆکە بۆ هەمووان دەردەکەوێت') : tr('ڤیدیۆکە شاردرایەوە'), _green);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => vid['is_active'] = old);
      _snack(context, friendlyDbError(e), _red);
    }
  }

  Future<void> _openEditor({Map<String, dynamic>? videoToEdit}) async {
    final saved = await VideoEditorSheet.show(context, video: videoToEdit);
    if (saved != true || !mounted) return;
    _snack(context, tr('✅ پاشەکەوتکرا'), _green);
    await _fetchVideos();
  }

  Future<void> _editChannel() async {
    final ctrl = TextEditingController(text: _channelUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(tr('کەناڵی یوتیووب')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('لینکی کەناڵەکە دابنێ تا بەکارهێنەران لە بەشی ڤیدیۆ سەبسکرایبی بکەن'),
                style: const TextStyle(fontSize: 12.5, height: 1.6),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: 'https://www.youtube.com/@...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('پاشگەزبوونەوە'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(tr('پاشەکەوت'))),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (result == null || !mounted) return;
    final uri = Uri.tryParse(result);
    if (result.isNotEmpty && (uri == null || !uri.host.contains('youtube.com'))) {
      _snack(context, tr('لینکی کەناڵی یوتیووب دروست نییە'), const Color(0xFFD9822B));
      return;
    }
    final ok = await AppSettingsService.setString(AppSettingsService.youtubeChannel, result);
    if (!mounted) return;
    if (ok) setState(() => _channelUrl = result);
    _snack(context, ok ? tr('✅ پاشەکەوتکرا') : tr('پاشەکەوت نەکرا'), ok ? _green : _red);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final list = _visible;
    final usedCats = {for (final v in _videosList) '${v['category'] ?? 'general'}'};

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F0F14) : const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(
            tr('بەڕێوەبردنی ڤیدیۆکان'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white),
          ),
          backgroundColor: isDark ? const Color(0xFF1A1B2E) : AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          actions: [
            IconButton(tooltip: tr('نوێکردنەوە'), icon: const Icon(Icons.refresh_rounded), onPressed: _fetchVideos),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _fetchVideos,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      sliver: SliverList.list(children: [
                        _buildSummary(isDark),
                        const SizedBox(height: 12),
                        _buildChannelCard(isDark),
                        if (_videosList.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _buildSearch(isDark),
                          if (usedCats.length > 1) ...[
                            const SizedBox(height: 10),
                            _buildCategoryChips(usedCats, isDark),
                          ],
                        ],
                        const SizedBox(height: 14),
                      ]),
                    ),
                    if (_videosList.isEmpty || list.isEmpty)
                      SliverFillRemaining(hasScrollBody: false, child: _buildEmpty(isDark, filtered: _videosList.isNotEmpty))
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        sliver: SliverList.builder(
                          itemCount: list.length,
                          itemBuilder: (context, i) => _buildCard(list[i], isDark),
                        ),
                      ),
                  ],
                ),
              ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: _busy ? null : () => _openEditor(),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('زیادکردنی ڤیدیۆ'), style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      ),
    );
  }

  Widget _buildSummary(bool isDark) {
    final total = _videosList.length;
    final hidden = _videosList.where((v) => v['is_active'] == false).length;
    final shorts = _videosList.where((v) => YoutubeService.isShort('${v['video_url'] ?? ''}')).length;
    Widget stat(String value, String label, IconData icon, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE8EBF2)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value,
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : const Color(0xFF8A90A0))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        stat('$total', tr('هەموو'), Icons.video_library_rounded, AppColors.primary),
        const SizedBox(width: 8),
        stat('${total - hidden}', tr('دیار'), Icons.visibility_rounded, _green),
        const SizedBox(width: 8),
        stat(hidden > 0 ? '$hidden' : '$shorts', hidden > 0 ? tr('شاراوە') : 'Shorts',
            hidden > 0 ? Icons.visibility_off_rounded : Icons.smartphone_rounded, hidden > 0 ? const Color(0xFFD9822B) : _ytRed),
      ],
    );
  }

  Widget _buildChannelCard(bool isDark) {
    final has = _channelUrl.isNotEmpty;
    return Material(
      color: isDark ? AppColors.darkCard : Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _editChannel,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: has ? _ytRed.withValues(alpha: 0.25) : (isDark ? AppColors.darkBorder : const Color(0xFFE8EBF2))),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: _ytRed, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.smart_display_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('کەناڵی یوتیووب'),
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14, color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                    const SizedBox(height: 2),
                    Text(
                      has ? _channelUrl.replaceFirst(RegExp(r'^https?://(www\.)?'), '') : tr('دانەنراوە — دەستی لێبدە بۆ دانانی'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: has ? TextDirection.ltr : null,
                      style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : const Color(0xFF8A90A0)),
                    ),
                  ],
                ),
              ),
              if (has)
                IconButton(
                  tooltip: tr('کردنەوە لە یوتیووب'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 20),
                  onPressed: () => _launch(context, _channelUrl),
                ),
              Icon(has ? Icons.edit_rounded : Icons.add_link_rounded, size: 20, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearch(bool isDark) {
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _query = v),
      style: TextStyle(fontSize: 13.5, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        hintText: tr('گەڕان لە ڤیدیۆکان...'),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() {
                  _searchCtrl.clear();
                  _query = '';
                }),
              ),
        isDense: true,
        filled: true,
        fillColor: isDark ? AppColors.darkCard : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildCategoryChips(Set<String> used, bool isDark) {
    final keys = YoutubeService.categories.keys.where(used.contains).toList();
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
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: sel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF4A5060)),
          ),
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          side: BorderSide(color: sel ? AppColors.primary : (isDark ? AppColors.darkBorder : const Color(0xFFE3E6EE))),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(null, tr('هەموو')),
          for (final k in keys) chip(k, tr(YoutubeService.categoryLabel(k))),
        ],
      ),
    );
  }

  Widget _buildEmpty(bool isDark, {required bool filtered}) {
    final sub = isDark ? Colors.white54 : const Color(0xFF8A90A0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 96),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(
              _error != null ? Icons.cloud_off_rounded : (filtered ? Icons.search_off_rounded : Icons.video_library_rounded),
              size: 52,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _error != null
                ? tr('ڤیدیۆکان نەهێنران')
                : (filtered ? tr('هیچ ئەنجامێک نەدۆزرایەوە') : tr('هیچ ڤیدیۆیەک زیاد نەکراوە')),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF1A1A2E)),
          ),
          const SizedBox(height: 6),
          Text(
            _error ??
                (filtered
                    ? tr('وشەیەکی تر تاقی بکەرەوە')
                    : tr('لە یوتیووب «Share» بکە و ئەپی ڕێبەری کەلار هەڵبژێرە، یان بە دوگمەی خوارەوە لینک زیاد بکە')),
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: sub, height: 1.6),
          ),
          if (_error != null)
            TextButton.icon(
              onPressed: _fetchVideos,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(tr('دووبارە هەوڵبدەوە')),
            ),
        ],
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> vid, bool isDark) {
    final title = '${vid['title'] ?? ''}';
    final url = '${vid['video_url'] ?? ''}';
    final stored = '${vid['thumbnail_url'] ?? ''}'.trim();
    final thumb = stored.isNotEmpty ? stored : YoutubeService.thumbnail(url);
    final active = vid['is_active'] != false;
    final isShort = YoutubeService.isShort(url);
    final cat = '${vid['category'] ?? 'general'}';
    final sub = isDark ? Colors.white54 : const Color(0xFF8A90A0);

    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: _busy ? null : () => _openEditor(videoToEdit: vid),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 0, 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 112,
                      height: 63,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (thumb != null)
                            OptimizedNetworkImage(imageUrl: thumb, fit: BoxFit.cover)
                          else
                            ColoredBox(color: AppColors.primary.withValues(alpha: 0.12)),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                          if (isShort)
                            PositionedDirectional(
                              top: 4,
                              start: 4,
                              child: _badge('Shorts', _ytRed),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            height: 1.4,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _badge(tr(YoutubeService.categoryLabel(cat)), AppColors.primary),
                            if (!active) _badge(tr('شاراوە'), const Color(0xFFD9822B)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.8,
                        child: Switch(
                          value: active,
                          activeThumbColor: Colors.white,
                          activeTrackColor: _green,
                          onChanged: _busy ? null : (v) => _toggleActive(vid, v),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: tr('زیاتر'),
                        icon: Icon(Icons.more_horiz_rounded, color: sub),
                        onSelected: (a) async {
                          switch (a) {
                            case 'edit':
                              _openEditor(videoToEdit: vid);
                            case 'open':
                              _launch(context, url);
                            case 'copy':
                              await Clipboard.setData(ClipboardData(text: url));
                              if (mounted) _snack(context, tr('لینکەکە کۆپی کرا'), _green);
                            case 'delete':
                              _deleteVideo(vid);
                          }
                        },
                        itemBuilder: (_) => [
                          _menuItem('edit', Icons.edit_rounded, tr('دەستکاری')),
                          _menuItem('open', Icons.open_in_new_rounded, tr('کردنەوە لە یوتیووب')),
                          _menuItem('copy', Icons.link_rounded, tr('کۆپیکردنی لینک')),
                          _menuItem('delete', Icons.delete_outline_rounded, tr('سڕینەوە'), color: _red),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label, {Color? color}) => PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
      );
}

Widget _badge(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
    );

// ═══════════════════════════════════════════════════════════
// ➕ شیتی زیادکردن / دەستکاریکردنی ڤیدیۆ — true ئەگەر پاشەکەوت کرا
// ═══════════════════════════════════════════════════════════
class VideoEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? videoToEdit;

  /// لینکی شێرکراو لە یوتیووبەوە (زیادکردنی نوێ)
  final String? initialUrl;
  final String? initialTitle;

  const VideoEditorSheet({super.key, this.videoToEdit, this.initialUrl, this.initialTitle});

  static Future<bool?> show(BuildContext context, {Map<String, dynamic>? video, String? initialUrl, String? initialTitle}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VideoEditorSheet(videoToEdit: video, initialUrl: initialUrl, initialTitle: initialTitle),
    );
  }

  @override
  State<VideoEditorSheet> createState() => _VideoEditorSheetState();
}

class _VideoEditorSheetState extends State<VideoEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _descCtrl;
  late String _category;
  late bool _active;
  bool _loading = false;
  bool _fetching = false;
  String _channel = '';
  String? _fetchedId;
  String _autoTitle = '';
  String _autoDesc = '';
  Timer? _debounce;

  bool get _isEditing => widget.videoToEdit != null;

  @override
  void initState() {
    super.initState();
    final v = widget.videoToEdit;
    _titleCtrl = TextEditingController(text: '${v?['title'] ?? widget.initialTitle ?? ''}');
    _urlCtrl = TextEditingController(text: '${v?['video_url'] ?? widget.initialUrl ?? ''}');
    _descCtrl = TextEditingController(text: '${v?['description'] ?? ''}');
    _category = '${v?['category'] ?? 'general'}';
    if (!YoutubeService.categories.containsKey(_category)) _category = 'general';
    _active = v?['is_active'] != false;
    _urlCtrl.addListener(_onUrlChanged);
    if (_isEditing) {
      _fetchedId = YoutubeService.videoId(_urlCtrl.text); // بەبێ گۆڕینی ناونیشانی ئێستا
    } else if (_urlCtrl.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchMeta());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _onUrlChanged() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _fetchMeta);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    final url = RegExp(r'https?://\S+').firstMatch(text)?.group(0) ?? text;
    if (url.isEmpty) {
      if (mounted) _snack(context, tr('هیچ لینکێک لە کلیپبۆرددا نییە'), const Color(0xFFD9822B));
      return;
    }
    _urlCtrl.text = url;
    _debounce?.cancel();
    await _fetchMeta();
  }

  /// ناونیشان + کەناڵ لە یوتیووبەوە؛ تەنها خانە بەتاڵەکان (یان ئەوانەی پێشتر خۆکار پڕکرابوون) دەگۆڕێت
  Future<void> _fetchMeta() async {
    final url = _urlCtrl.text.trim();
    final id = YoutubeService.videoId(url);
    if (id == null || id == _fetchedId) return;
    _fetchedId = id;
    setState(() => _fetching = true);
    final meta = await YoutubeService.fetchMeta(url);
    if (!mounted || YoutubeService.videoId(_urlCtrl.text) != id) return;
    setState(() {
      _fetching = false;
      _channel = meta?.channel ?? '';
      final t = _titleCtrl.text.trim();
      if (meta != null && (t.isEmpty || t == _autoTitle)) {
        _titleCtrl.text = meta.title;
        _autoTitle = meta.title;
      }
    });
    // وەسف (هەڵبژاردەیی) لە پەڕەی ڤیدیۆکەوە
    final d = _descCtrl.text.trim();
    if (d.isNotEmpty && d != _autoDesc) return;
    final p = await LinkPreviewService.fromDevice(YoutubeService.canonicalUrl(url)!);
    final desc = p?.description.trim() ?? '';
    if (!mounted || desc.isEmpty || desc.startsWith('Enjoy the videos and music you love')) return;
    if (YoutubeService.videoId(_urlCtrl.text) != id) return;
    final now = _descCtrl.text.trim();
    if (now.isEmpty || now == _autoDesc) {
      _descCtrl.text = desc;
      _autoDesc = desc;
    }
  }

  Future<void> _save() async {
    final raw = _urlCtrl.text.trim();
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || raw.isEmpty) {
      _snack(context, tr('تکایە ناونیشان و لینکی ڤیدیۆ پڕبکەرەوە'), const Color(0xFFD9822B));
      return;
    }
    final id = YoutubeService.videoId(raw);
    if (id == null) {
      _snack(context, tr('ئەمە لینکی ڤیدیۆی یوتیووب نییە'), const Color(0xFFD9822B));
      return;
    }
    final url = YoutubeService.canonicalUrl(raw)!;

    setState(() => _loading = true);
    try {
      final db = Supabase.instance.client;
      // پێشتر زیادکراوە؟
      final dup = await db.from('videos').select('id, title').ilike('video_url', '%$id%').limit(1);
      final dupList = List<Map<String, dynamic>>.from(dup as List);
      if (dupList.isNotEmpty && '${dupList.first['id']}' != '${widget.videoToEdit?['id']}') {
        if (mounted) {
          _snack(context, trf('ئەم ڤیدیۆیە پێشتر زیادکراوە: {0}', ['${dupList.first['title']}']), const Color(0xFFD9822B));
        }
        return;
      }
      final now = DateTime.now().toUtc().toIso8601String();
      final data = <String, dynamic>{
        'title': title,
        'video_url': url,
        'description': _descCtrl.text.trim(),
        'thumbnail_url': YoutubeService.thumbnail(url),
        'category': _category,
        'is_active': _active,
        'updated_at': now,
      };
      final table = db.from('videos');
      if (_isEditing) {
        expectChanged(await table.update(data).eq('id', widget.videoToEdit!['id']).select('id'));
      } else {
        data['created_at'] = now;
        await table.insert(data);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('❌ Save video error: $e');
      if (mounted) _snack(context, friendlyDbError(e), _red);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final url = _urlCtrl.text.trim();
    final thumb = YoutubeService.thumbnail(url);
    final invalid = url.isNotEmpty && thumb == null;
    final fg = isDark ? Colors.white : const Color(0xFF1A1A2E);

    return Directionality(
      textDirection: AppLang.direction,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Material(
          color: isDark ? const Color(0xFF1A1A22) : Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 10, 20, MediaQuery.paddingOf(context).bottom + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: _ytRed, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.smart_display_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isEditing ? tr('دەستکاریکردنی ڤیدیۆ') : tr('زیادکردنی ڤیدیۆ'),
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: fg),
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const SizedBox(height: 12),
                _field(
                  tr('لینکی ڤیدیۆ (YouTube) *'),
                  _urlCtrl,
                  isDark,
                  hint: 'https://youtu.be/...',
                  keyboard: TextInputType.url,
                  ltr: true,
                  error: invalid ? tr('ئەمە لینکی ڤیدیۆی یوتیووب نییە') : null,
                  suffix: IconButton(
                    tooltip: tr('لکاندن'),
                    icon: const Icon(Icons.content_paste_rounded, color: AppColors.primary),
                    onPressed: _paste,
                  ),
                ),
                const SizedBox(height: 12),
                _preview(thumb, url, isDark),
                const SizedBox(height: 12),
                _field(tr('ناونیشانی ڤیدیۆ *'), _titleCtrl, isDark, maxLines: 2),
                const SizedBox(height: 12),
                _field(tr('وەسفی ڤیدیۆ'), _descCtrl, isDark, maxLines: 3),
                const SizedBox(height: 14),
                Text(tr('پۆل'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in YoutubeService.categories.entries)
                      ChoiceChip(
                        label: Text(tr(e.value)),
                        selected: _category == e.key,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _category == e.key ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF4A5060)),
                        ),
                        backgroundColor: isDark ? const Color(0xFF0F0F14) : Colors.grey.shade50,
                        side: BorderSide(
                            color: _category == e.key ? AppColors.primary : (isDark ? AppColors.darkBorder : Colors.grey.shade300)),
                        onSelected: (_) => setState(() => _category = e.key),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _active,
                  activeTrackColor: _green,
                  onChanged: (v) => setState(() => _active = v),
                  title: Text(tr('بۆ هەمووان دەربکەوێت'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg)),
                  subtitle: Text(
                    _active ? tr('لە بەشی ڤیدیۆکان دەردەکەوێت') : tr('شاراوەیە — تەنها ئەدمین دەیبینێت'),
                    style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : const Color(0xFF8A90A0)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _loading ? null : _save,
                    icon: _loading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_circle_rounded),
                    label: Text(
                      _isEditing ? tr('نوێکردنەوە') : tr('بڵاوکردنەوە'),
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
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

  Widget _preview(String? thumb, String url, bool isDark) {
    final border = isDark ? AppColors.darkBorder : const Color(0xFFE3E6EE);
    if (thumb == null) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F0F14) : const Color(0xFFF7F8FB),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_display_outlined, size: 34, color: isDark ? Colors.white30 : Colors.grey.shade400),
            const SizedBox(height: 6),
            Text(
              tr('لینکەکە دابنێ — ناونیشان و وێنە خۆکار دێن'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : const Color(0xFF8A90A0)),
            ),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OptimizedNetworkImage(imageUrl: thumb, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xAA000000)],
                  stops: [0.45, 1],
                ),
              ),
            ),
            Center(
              child: Material(
                color: _ytRed,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _launch(context, url),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 12,
              end: 12,
              bottom: 10,
              child: Row(
                children: [
                  if (_fetching)
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  else
                    const Icon(Icons.account_circle_rounded, size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _fetching ? tr('هێنانی زانیاری لە یوتیووب...') : (_channel.isNotEmpty ? _channel : 'YouTube'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (YoutubeService.isShort(url)) _badge('Shorts', Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl,
    bool isDark, {
    int maxLines = 1,
    String? hint,
    TextInputType? keyboard,
    bool ltr = false,
    String? error,
    Widget? suffix,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      minLines: 1,
      keyboardType: keyboard,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(fontSize: 13.5, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        suffixIcon: suffix,
        alignLabelWithHint: true,
        labelStyle: TextStyle(fontSize: 12.5, color: isDark ? Colors.white54 : Colors.grey.shade700),
        hintStyle: TextStyle(fontSize: 12, color: isDark ? Colors.white30 : Colors.grey.shade600),
        filled: true,
        fillColor: isDark ? const Color(0xFF0F0F14) : Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey.shade300),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    );
  }
}
