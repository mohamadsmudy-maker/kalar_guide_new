// lib/screens/lost_found/lost_found_screen.dart
//
// 🔎 ونبوو و دۆزراوە. هاوڵاتیان دەیبینن و پەیوەندی دەکەن؛ تەنها ئەدمین و
// بەڕێوەبەری بەشەکە (ژمارەکەی لە ناوەندی کۆنترۆڵ دادەنرێت) بڵاو دەکەنەوە.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/tr.dart';
import '../../services/app_control.dart';
import '../../services/lost_found_service.dart';
import '../../widgets/common/optimized_network_image.dart';
import 'lost_item_editor.dart';

const _blue = Color(0xFF1E88E5);
const _orange = Color(0xFFD9822B);
const _green = Color(0xFF0F9D7A);

class LostFoundScreen extends StatefulWidget {
  const LostFoundScreen({super.key, this.loader, this.canManage});

  /// بۆ تاقیکردنەوە
  final Future<List<LostItem>> Function()? loader;
  final Future<bool> Function()? canManage;

  @override
  State<LostFoundScreen> createState() => _LostFoundScreenState();
}

class _LostFoundScreenState extends State<LostFoundScreen> {
  List<LostItem>? _items;
  bool _error = false;
  bool _manager = false;
  String _kind = 'lost';
  String? _category;

  @override
  void initState() {
    super.initState();
    _load();
    (widget.canManage ?? LostFoundService.canManage)().then((v) {
      if (mounted) setState(() => _manager = v);
    });
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final items = await (widget.loader ?? LostFoundService.list)();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('⚠️ lost & found: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  static String _digitsOnly(String p) => p.replaceAll(RegExp(r'[^\d+]'), '');

  Future<void> _call(String phone) async {
    final p = _digitsOnly(phone);
    if (p.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: p));
  }

  Future<void> _whatsapp(String phone) async {
    var p = phone.replaceAll(RegExp(r'\D'), '');
    if (p.isEmpty) return;
    if (p.startsWith('0')) p = '964${p.substring(1)}';
    await launchUrl(Uri.parse('https://wa.me/$p'), mode: LaunchMode.externalApplication);
  }

  Future<void> _openEditor([LostItem? item]) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => LostItemEditor(
        item: item,
        initialKind: _kind,
        defaultPhone: AppControl.state.value.lostFoundPhone,
      ),
    ));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final sectionPhone = AppControl.state.value.lostFoundPhone;
    final all = _items;
    final items = all
        ?.where((i) => i.kind == _kind && (_category == null || i.category == _category))
        .toList();

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          centerTitle: true,
          title: Text(tr('ونبوو و دۆزراوە'),
              style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
        ),
        floatingActionButton: _manager
            ? FloatingActionButton.extended(
                key: const ValueKey('lost-add'),
                backgroundColor: _blue,
                foregroundColor: Colors.white,
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: Text(tr('زیادکردن')),
              )
            : null,
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              if (sectionPhone.isNotEmpty) _contactCard(sectionPhone),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'lost', icon: const Icon(Icons.search_rounded), label: Text(tr('ونبوو'))),
                  ButtonSegment(value: 'found', icon: const Icon(Icons.inventory_2_rounded), label: Text(tr('دۆزراوە'))),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip(null, tr('هەموو')),
                    for (final e in lostCategories.entries) _chip(e.key, tr(e.value)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (_error)
                Center(
                  child: TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(tr('دووبارە هەوڵبدەرەوە')),
                  ),
                )
              else if (items == null)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator(color: _blue)),
                )
              else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    tr(_kind == 'lost' ? 'ئێستا هیچ شتێکی ونبوو تۆمار نەکراوە' : 'ئێستا هیچ شتێکی دۆزراوە تۆمار نەکراوە'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              else
                for (final i in items) ...[_card(i, sectionPhone), const SizedBox(height: 10)],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String? key, String label) {
    final selected = _category == key;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _category = key),
      ),
    );
  }

  Widget _contactCard(String phone) {
    return Container(
      key: const ValueKey('lost-contact'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF0D47A1), Color(0xFF1E88E5)]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('شتێکت ونکردووە یان دۆزیوەتەوە؟'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 4),
        Text(tr('پەیوەندی بە بەشی ونبوو و دۆزراوەوە بکە بۆ تۆمارکردنی.'),
            style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _blue),
              onPressed: () => _call(phone),
              icon: const Icon(Icons.call_rounded),
              label: Text(phone, textDirection: TextDirection.ltr),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
            tooltip: 'WhatsApp',
            onPressed: () => _whatsapp(phone),
            icon: const Icon(Icons.chat_rounded, color: Colors.white),
          ),
        ]),
      ]),
    );
  }

  Widget _card(LostItem i, String sectionPhone) {
    final phone = i.contactPhone.isNotEmpty ? i.contactPhone : sectionPhone;
    final color = i.kind == 'lost' ? _orange : _green;
    final date = i.itemDate ?? i.createdAt;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('lost-${i.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: _manager ? () => _openEditor(i) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 76,
                height: 76,
                child: i.imageUrl.isNotEmpty
                    ? OptimizedNetworkImage(imageUrl: i.imageUrl, width: 76, height: 76, fit: BoxFit.cover)
                    : Container(
                        color: color.withValues(alpha: 0.12),
                        child: Icon(i.kind == 'lost' ? Icons.search_rounded : Icons.inventory_2_rounded,
                            color: color, size: 32),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  _badge(tr(lostCategories[i.category] ?? 'شتی تر'), color),
                  if (i.resolved) _badge(tr('✅ گەڕێندرایەوە'), _green),
                ]),
                const SizedBox(height: 4),
                Text(i.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                if (i.description.isNotEmpty)
                  Text(i.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, height: 1.5, color: Colors.grey.shade700)),
                const SizedBox(height: 4),
                Text(
                  [
                    if (i.place.isNotEmpty) '📍 ${i.place}',
                    if (date != null) '📅 ${AppLang.localDigits('${date.year}/${date.month}/${date.day}')}',
                  ].join('   '),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                if (phone.isNotEmpty && !i.resolved)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => _call(phone),
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: Text(tr('پەیوەندی')),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}
