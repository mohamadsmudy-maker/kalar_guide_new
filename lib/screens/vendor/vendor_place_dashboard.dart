// lib/screens/vendor/vendor_place_dashboard.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../providers/news_providers.dart' show refreshNewsFeed;
import '../../utils/place_display.dart';
import '../admin/admin_news.dart';
import '../stores/store_news_screen.dart';
import '../../widgets/feedback/app_snack_bar.dart';
import '../../widgets/feedback/app_alert_dialog.dart';
import '../../widgets/feedback/app_sheet.dart';

/// کردارێکی نرخ (بۆ بەنزینخانە و نوسینگەی دراو)
class VendorPriceActions {
  const VendorPriceActions({
    required this.onPrices,
    required this.onChart,
    required this.onPdf,
    required this.pdfBusy,
  });
  final VoidCallback onPrices;
  final VoidCallback onChart;
  final VoidCallback? onPdf;
  final bool pdfBusy;
}

/// 🏪 داشبۆردی شوێنی ڤێندەر: زانیاری، ئامار، هەواڵەکان (زیادکردن، دەستکاری،
/// سڕینەوە)، دەستکاری وەسف و ناونیشان، و ئەگەر هەبێت نرخەکان.
///
/// هەموو نووسینێک لە Supabase بە RLS پارێزراوە (ڤێندەر تەنها شوێنی خۆی).
class VendorPlaceDashboard extends StatefulWidget {
  const VendorPlaceDashboard({
    super.key,
    required this.place,
    required this.kindLabel,
    required this.icon,
    required this.color,
    this.prices,
    this.onChanged,
  });

  final Map<String, dynamic> place;
  final String kindLabel;
  final IconData icon;
  final Color color;
  final VendorPriceActions? prices;
  final VoidCallback? onChanged;

  @override
  State<VendorPlaceDashboard> createState() => _VendorPlaceDashboardState();
}

class _VendorPlaceDashboardState extends State<VendorPlaceDashboard> {
  bool _loading = true;
  List<Map<String, dynamic>> _news = [];

  SupabaseClient get _db => Supabase.instance.client;
  String get _storeId => '${widget.place['id']}';

  @override
  void initState() {
    super.initState();
    _loadNews();
  }

  Future<void> _loadNews() async {
    // نوێکردنەوەی بێدەنگ: لیستەکە لە شوێنی خۆی دەمێنێت (نایەتەوە سەرەتا).
    // شاشەی چاوەڕوانی تەنها یەکەم جار (_loading بە true دەست پێدەکات).
    try {
      final res = await _db
          .from('news')
          .select('id, title, description, images, views, likes, created_at, news_type, store_id')
          .eq('store_id', _storeId)
          .order('created_at', ascending: false)
          .limit(50);
      if (!mounted) return;
      setState(() {
        _news = List<Map<String, dynamic>>.from(res as List);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _sum(String key) => _news.fold<int>(0, (s, n) => s + ((n[key] as num?)?.toInt() ?? 0));

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.toneRed : AppColors.toneTeal,
    ));
  }

  Future<void> _addOrEditNews([Map<String, dynamic>? news]) async {
    HapticFeedback.selectionClick();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddNewsScreen(newsToEdit: news, forcedStoreId: _storeId),
      ),
    );
    if (mounted) _loadNews();
  }

  Future<void> _deleteNews(Map<String, dynamic> news) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AppAlertDialog(
        tone: DialogTone.danger,
        title: Text(tr('سڕینەوەی هەواڵ')),
        content: Text(trf('دڵنیایت لە سڕینەوەی «{0}»؟', ['${news['title'] ?? ''}'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('نەخێر'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.toneRed),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('سڕینەوە')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final res = await _db.from('news').delete().eq('id', news['id']).select('id');
      if (!mounted) return;
      if ((res as List).isEmpty) {
        _toast(tr('ڕێگەت پێنەدراوە'), error: true);
      } else {
        _toast(tr('سڕایەوە'));
        refreshNewsFeed(context);
        _loadNews();
      }
    } catch (e) {
      if (mounted) _toast(tr('هەڵەیەک ڕوویدا'), error: true);
    }
  }

  Future<void> _editInfo() async {
    HapticFeedback.selectionClick();
    final desc = TextEditingController(text: '${widget.place['description'] ?? ''}');
    final addr = TextEditingController(text: '${widget.place['address'] ?? ''}');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Directionality(
        textDirection: AppLang.direction,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: tr('دەستکاری زانیاری شوێن'),
                icon: Icons.edit_location_alt_rounded,
                inset: 0,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: addr,
                decoration: InputDecoration(
                  labelText: tr('ناونیشان'),
                  prefixIcon: const Icon(Icons.location_on_rounded),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: desc,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: tr('وەسف و وردەکاری'),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(c, true),
                icon: const Icon(Icons.check_rounded),
                label: Text(tr('پاشەکەوتکردن'), style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      final res = await _db
          .from('dukan')
          .update({'address': addr.text.trim(), 'description': desc.text.trim()})
          .eq('id', widget.place['id'])
          .select('id');
      if (!mounted) return;
      if ((res as List).isEmpty) {
        _toast(tr('ڕێگەت پێنەدراوە — پەیوەندی بە ئەدمینەوە بکە'), error: true);
        return;
      }
      widget.place['address'] = addr.text.trim();
      widget.place['description'] = desc.text.trim();
      setState(() {});
      widget.onChanged?.call();
      _toast(tr('پاشەکەوت کرا'));
    } catch (e) {
      if (mounted) _toast(tr('هەڵەیەک ڕوویدا'), error: true);
    }
  }

  void _openPage() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoreNewsScreen(store: widget.place)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = widget.place;
    final color = widget.color;
    final card = isDark ? AppColors.darkCard : Colors.white;
    final text = isDark ? Colors.white : AppColors.textPrimary;
    final sub = isDark ? Colors.white54 : AppColors.textSecondary;
    final image = '${p['logo'] ?? ''}'.startsWith('http') ? '${p['logo']}' : '${p['image'] ?? ''}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ─── سەرپەڕە ───
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(color, Colors.black, 0.25)!, color],
            ),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: image.startsWith('http')
                    ? Image.network(image,
                        fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(widget.icon, color: color, size: 30))
                    : Icon(widget.icon, color: color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(p['name']?.toString() ?? ''),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.kindLabel} • ${tr(PlaceDisplay.address(p['address']))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ─── ئامار ───
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
          child: Row(
            children: [
              _stat(Icons.article_rounded, _loading ? '…' : PlaceDisplay.digits(_news.length), tr('هەواڵ'), color, text,
                  sub),
              _stat(Icons.visibility_rounded, _loading ? '…' : PlaceDisplay.digits(_sum('views')), tr('بینین'),
                  AppColors.toneIndigo, text, sub),
              _stat(Icons.thumb_up_rounded, _loading ? '…' : PlaceDisplay.digits(_sum('likes')), tr('بەدڵبوون'),
                  AppColors.toneRose, text, sub),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ─── کردارەکان ───
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () => _addOrEditNews(),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('بڵاوکردنەوەی هەواڵ یان ئاگاداری'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _action(Icons.edit_note_rounded, tr('دەستکاری زانیاری'), AppColors.toneTeal, _editInfo)),
            const SizedBox(width: 10),
            Expanded(child: _action(Icons.storefront_rounded, tr('لاپەڕەکەم'), AppColors.toneSlate, _openPage)),
          ],
        ),
        if (widget.prices != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _action(Icons.price_change_rounded, tr('نرخ و مێژوو'), color, widget.prices!.onPrices)),
              const SizedBox(width: 10),
              Expanded(
                  child: _action(Icons.show_chart_rounded, tr('چارت'), AppColors.toneIndigo, widget.prices!.onChart)),
              const SizedBox(width: 10),
              Expanded(
                child: _action(Icons.picture_as_pdf_rounded, 'PDF', AppColors.toneRed, widget.prices!.onPdf,
                    busy: widget.prices!.pdfBusy),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),

        // ─── هەواڵەکانم ───
        Row(children: [
          Text(tr('هەواڵەکانم'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: text)),
          const SizedBox(width: 8),
          if (!_loading && _news.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(PlaceDisplay.digits(_news.length),
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900, fontSize: 12)),
            ),
          const Spacer(),
          if (!_loading && _news.isNotEmpty)
            TextButton(onPressed: _openPage, child: Text(tr('بینینی لاپەڕەکە'))),
        ]),
        const SizedBox(height: 6),
        if (_loading)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (_news.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              Icon(Icons.newspaper_rounded, size: 40, color: AppColors.primary.withValues(alpha: 0.5)),
              const SizedBox(height: 8),
              Text(
                tr('هێشتا هیچ هەواڵێکت بڵاو نەکردۆتەوە'),
                textAlign: TextAlign.center,
                style: TextStyle(color: sub, fontWeight: FontWeight.w700),
              ),
            ]),
          )
        else
          for (final n in _news) _newsTile(n, card, text, sub),
      ],
    );
  }

  Widget _stat(IconData icon, String value, String label, Color c, Color text, Color sub) => Expanded(
        child: Column(
          children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: text)),
            Text(label, style: TextStyle(fontSize: 12, color: sub, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _action(IconData icon, String label, Color color, VoidCallback? onTap, {bool busy = false}) => Material(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              children: [
                busy
                    ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: color))
                    : Icon(icon, color: color, size: 22),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
              ],
            ),
          ),
        ),
      );

  static String _firstImage(dynamic raw) {
    if (raw is List) return raw.isEmpty ? '' : '${raw.first}'.trim();
    if (raw is String) {
      final s = raw.replaceAll(RegExp(r'^\[|\]$'), '').replaceAll('"', '').replaceAll("'", '').trim();
      return s.split(',').first.trim();
    }
    return '';
  }

  static (IconData, Color) _typeStyle(String t) => switch (t) {
        'ئاگاداری' => (Icons.campaign_rounded, AppColors.toneAmber),
        'هۆشداری' => (Icons.warning_amber_rounded, AppColors.toneRed),
        'ڕووداو' => (Icons.event_rounded, AppColors.toneIndigo),
        'خزمەتگوزاری' => (Icons.volunteer_activism_rounded, AppColors.toneTeal),
        _ => (Icons.newspaper_rounded, AppColors.toneBlue),
      };

  /// کارتی هەواڵ: وێنە، جۆر، ناونیشان، ئامار، و ⋮ بۆ دەستکاری/سڕینەوە
  Widget _newsTile(Map<String, dynamic> n, Color card, Color text, Color sub) {
    final when = DateTime.tryParse('${n['created_at'] ?? ''}')?.toLocal();
    final date = when == null
        ? ''
        : PlaceDisplay.digits(
            '${when.year}/${when.month.toString().padLeft(2, '0')}/${when.day.toString().padLeft(2, '0')}');
    final type = '${n['news_type'] ?? 'هەواڵ'}';
    final (icon, color) = _typeStyle(type);
    final img = _firstImage(n['images'] ?? n['img']);
    Widget meta(IconData i, String v) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 14, color: sub),
          const SizedBox(width: 3),
          Text(v, style: TextStyle(fontSize: 12, color: sub, fontWeight: FontWeight.w600)),
        ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _addOrEditNews(n),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 2, 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: img.startsWith('http')
                        ? Image.network(img,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                ColoredBox(color: color.withValues(alpha: 0.12), child: Icon(icon, color: color)))
                        : ColoredBox(color: color.withValues(alpha: 0.12), child: Icon(icon, color: color, size: 30)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon, size: 12, color: color),
                          const SizedBox(width: 4),
                          Text(tr(type), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        tr((n['title']?.toString() ?? '').isEmpty ? '—' : n['title'].toString()),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w900, color: text, fontSize: 14, height: 1.35),
                      ),
                      const SizedBox(height: 5),
                      Wrap(spacing: 12, children: [
                        if (date.isNotEmpty) meta(Icons.schedule_rounded, date),
                        meta(Icons.visibility_rounded, PlaceDisplay.digits((n['views'] as num?)?.toInt() ?? 0)),
                        meta(Icons.thumb_up_rounded, PlaceDisplay.digits((n['likes'] as num?)?.toInt() ?? 0)),
                      ]),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  key: ValueKey('my-news-menu-${n['id']}'),
                  tooltip: tr('دەستکاری'),
                  icon: Icon(Icons.more_vert_rounded, color: sub),
                  onSelected: (v) => v == 'edit' ? _addOrEditNews(n) : _deleteNews(n),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(children: [
                        const Icon(Icons.edit_rounded, size: 20),
                        const SizedBox(width: 10),
                        Text(tr('دەستکاری')),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.toneRed),
                        const SizedBox(width: 10),
                        Text(tr('سڕینەوە'), style: const TextStyle(color: AppColors.toneRed)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
