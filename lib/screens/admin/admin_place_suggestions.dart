// lib/screens/admin/admin_place_suggestions.dart
import '../../utils/db_errors.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../services/app_settings_service.dart';
import '../stores/add_store_screen.dart';
import '../../widgets/feedback/app_snack_bar.dart';

/// 📥 پێشنیاری شوێنەکانی هاوڵاتیان — چالاک/ناچالاک، پەسەند/ڕەتکردنەوە
class AdminPlaceSuggestionsScreen extends StatefulWidget {
  const AdminPlaceSuggestionsScreen({super.key});

  @override
  State<AdminPlaceSuggestionsScreen> createState() =>
      _AdminPlaceSuggestionsScreenState();
}

class _AdminPlaceSuggestionsScreenState
    extends State<AdminPlaceSuggestionsScreen> {
  SupabaseClient get _db => Supabase.instance.client;

  bool? _enabled;
  bool _toggling = false;
  String _status = 'pending';
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<String> _categories = [];
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    AppSettingsService.isOn(AppSettingsService.placeSuggestions, refresh: true)
        .then((v) => mounted ? setState(() => _enabled = v) : null);
    _db.from('main_categories').select('name').order('name').then((res) {
      if (!mounted) return;
      setState(() {
        _categories = {for (final r in res) '${r['name'] ?? ''}'.trim()}
            .where((c) => c.isNotEmpty)
            .toList();
      });
    }).catchError((_) {});
    _load();
  }

  Future<void> _load() async {
    // نوێکردنەوەی بێدەنگ: لیستەکە لە شوێنی خۆی دەمێنێت (نایەتەوە سەرەتا).
    // شاشەی چاوەڕوانی تەنها یەکەم جار (_loading بە true دەست پێدەکات).
    try {
      final res = await _db
          .from('place_suggestions')
          .select()
          .eq('status', _status)
          .order('created_at', ascending: false)
          .limit(200);
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(res as List);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _rows = [];
        _loading = false;
      });
    }
  }

  void _snack(String msg, Color color) => ScaffoldMessenger.of(context)
      .showSnackBar(AppSnackBar(content: Text(msg), backgroundColor: color));

  Future<void> _toggle(bool on) async {
    setState(() => _toggling = true);
    final ok =
        await AppSettingsService.set(AppSettingsService.placeSuggestions, on);
    if (!mounted) return;
    setState(() {
      _toggling = false;
      if (ok) _enabled = on;
    });
    _snack(
      ok
          ? tr(on ? 'پێشنیاری شوێن چالاک کرا' : 'پێشنیاری شوێن ناچالاک کرا')
          : tr('پاشەکەوتکردن سەرکەوتوو نەبوو، دووبارە هەوڵ بدەرەوە'),
      ok ? AppColors.toneTeal : AppColors.toneRed,
    );
  }

  /// شاشەی «زیادکردنی شوێن» بە زانیارییەکانی پێشنیارەکە پڕ دەکرێتەوە؛ ئەدمین
  /// وێنە، لۆگۆ، ژێربەش و ... زیاد دەکات. کۆدی نهێنی خۆکارانە دروست دەبێت.
  Future<void> _approve(Map<String, dynamic> s) async {
    final id = (s['id'] as num).toInt();
    final dukanId = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(
        builder: (_) => AddStoreScreen(prefill: {
          'name': s['name'],
          'category': _categories.contains(s['category']) ? s['category'] : null,
          'phone': s['phone'],
          'address': s['address'],
          'description': s['note'],
          'latitude': s['latitude'],
          'longitude': s['longitude'],
          'type': 'ناحکومی',
          'source': 'suggestion',
        }),
      ),
    );
    if (dukanId is! int || !mounted) return;

    setState(() => _busy.add(id));
    try {
      expectChanged(await _db.from('place_suggestions').update({
        'status': 'approved',
        'dukan_id': dukanId,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id).select('id'));
      _snack(tr('شوێنەکە زیاد کرا'), AppColors.toneTeal);
      _load();
    } catch (_) {
      _snack(tr('هەڵەیەک ڕوویدا'), AppColors.toneRed);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _reject(Map<String, dynamic> s) async {
    final id = (s['id'] as num).toInt();
    setState(() => _busy.add(id));
    try {
      expectChanged(await _db.from('place_suggestions').update({
        'status': 'rejected',
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id).select('id'));
      _load();
    } catch (_) {
      _snack(tr('هەڵەیەک ڕوویدا'), AppColors.toneRed);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? const Color(0xFF1E293B) : Colors.white;
    final hairline =
        isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE8EDF3);

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(tr('پێشنیاری شوێنەکان')),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
                onPressed: _load, icon: const Icon(Icons.refresh_rounded))
          ],
        ),
        body: Column(
          children: [
            // ── چالاک / ناچالاک ──
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Material(
                color: card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  secondary: Icon(
                    _enabled == true
                        ? Icons.toggle_on_rounded
                        : Icons.toggle_off_rounded,
                    color: _enabled == true
                        ? AppColors.toneTeal
                        : AppColors.toneSlate,
                    size: 32,
                  ),
                  title: Text(tr('پێشنیاری هاوڵاتیان'),
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Text(tr(_enabled == true
                      ? 'چالاکە — دوگمەی «پێشنیاری شوێن» لە ئەپەکەدا دەردەکەوێت'
                      : 'ناچالاکە — هاوڵاتیان ناتوانن پێشنیار بنێرن')),
                  value: _enabled ?? false,
                  onChanged: _enabled == null || _toggling ? null : _toggle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'pending', label: Text(tr('چاوەڕوان'))),
                  ButtonSegment(
                      value: 'approved', label: Text(tr('پەسەندکراو'))),
                  ButtonSegment(value: 'rejected', label: Text(tr('ڕەتکراوە'))),
                ],
                selected: {_status},
                onSelectionChanged: (v) {
                  setState(() => _status = v.first);
                  _load();
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rows.isEmpty
                      ? Center(child: Text(tr('هیچ پێشنیارێک نییە')))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: _rows.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) =>
                                _tile(_rows[i], card, hairline),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> s, Color card, Color hairline) {
    final id = (s['id'] as num).toInt();
    final busy = _busy.contains(id);
    final lat = (s['latitude'] as num?)?.toDouble();
    final lng = (s['longitude'] as num?)?.toDouble();
    String? txt(String k) {
      final v = '${s[k] ?? ''}'.trim();
      return v.isEmpty ? null : v;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s['name']}',
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 4),
          if (txt('category') != null) Text('🏷️ ${tr(txt('category')!)}'),
          if (txt('address') != null) Text('📍 ${txt('address')}'),
          if (txt('phone') != null)
            Text('📞 ${txt('phone')}', textDirection: TextDirection.ltr),
          if (txt('note') != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(txt('note')!,
                  style: const TextStyle(color: Color(0xFF64748B))),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (lat != null && lng != null)
                TextButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(
                        'https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.map_rounded, size: 18),
                  label: Text(tr('نەخشە')),
                ),
              const Spacer(),
              if (_status == 'pending') ...[
                TextButton(
                  onPressed: busy ? null : () => _reject(s),
                  style:
                      TextButton.styleFrom(foregroundColor: AppColors.toneRed),
                  child: Text(tr('ڕەتکردنەوە')),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: busy ? null : () => _approve(s),
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(tr('پەسەندکردن')),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
