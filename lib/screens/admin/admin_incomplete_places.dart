import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../widgets/common/app_search_field.dart';
import '../../widgets/common/filter_pill.dart';
import '../../widgets/common/page_header.dart';
import '../stores/add_store_screen.dart';

/// چی لە شوێنێک کەمە: 'phone' | 'image' | 'location' | 'category'
List<String> missingInPlace(Map<String, dynamic> p) {
  bool empty(String k) => (p[k] ?? '').toString().trim().isEmpty;
  final images = p['images'];
  double? number(String k) => double.tryParse('${p[k]}');
  final lat = number('latitude'), lng = number('longitude');
  return [
    if (empty('phone')) 'phone',
    if (empty('image') &&
        empty('logo') &&
        !(images is List && images.isNotEmpty))
      'image',
    if (lat == null || lng == null || (lat == 0 && lng == 0)) 'location',
    if (empty('category')) 'category',
  ];
}

/// 🧩 شوێنە ناتەواوەکان: ئەدمین دەبینێت چی کەمە و بە یەک کرتە پڕی دەکاتەوە
class AdminIncompletePlacesScreen extends StatefulWidget {
  const AdminIncompletePlacesScreen({super.key, this.loader});

  /// بۆ تاقیکردنەوە
  final Future<List<Map<String, dynamic>>> Function()? loader;

  @override
  State<AdminIncompletePlacesScreen> createState() =>
      _AdminIncompletePlacesScreenState();
}

class _AdminIncompletePlacesScreenState
    extends State<AdminIncompletePlacesScreen> {
  static const _kinds = {
    'phone': ('ژمارەی تەلەفۆن', Icons.phone_disabled_rounded),
    'image': ('وێنە', Icons.hide_image_rounded),
    'location': ('شوێن لەسەر نەخشە', Icons.location_off_rounded),
    'category': ('بەش', Icons.category_rounded),
  };

  final _search = TextEditingController();
  List<Map<String, dynamic>>? _places;
  bool _failed = false;
  String _kind = 'phone';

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
    try {
      final rows = await (widget.loader?.call() ??
          Supabase.instance.client.from('dukan').select().order('name'));
      if (!mounted) return;
      setState(() {
        _places = [for (final r in rows) Map<String, dynamic>.from(r)];
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _places == null);
    }
  }

  Future<void> _edit(Map<String, dynamic> place) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => AddStoreScreen(storeToEdit: place)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final places = _places;
    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        appBar: AppBar(
          title: PageTitle(
            tr('شوێنە ناتەواوەکان'),
            subtitle: places == null
                ? null
                : trf('{0} شوێن', [AppLang.localDigits('${places.length}')]),
          ),
        ),
        body: places == null
            ? Center(
                child: _failed
                    ? FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(tr('دووبارە هەوڵبدەرەوە')),
                      )
                    : const CircularProgressIndicator(),
              )
            : _body(places),
      ),
    );
  }

  Widget _body(List<Map<String, dynamic>> places) {
    final missing = [for (final p in places) (p, missingInPlace(p))];
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final (p, m) in missing)
        if (m.contains(_kind) && '${p['name']}'.toLowerCase().contains(query))
          p,
    ];
    final done =
        places.length - missing.where((e) => e.$2.contains(_kind)).length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 28),
        itemCount: shown.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) return _tile(shown[i - 1]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilterPillRow(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                children: [
                  for (final MapEntry(:key, value: (label, icon))
                      in _kinds.entries)
                    FilterPill(
                      label: tr(label),
                      icon: icon,
                      count: missing.where((e) => e.$2.contains(key)).length,
                      selected: _kind == key,
                      onTap: () => setState(() => _kind = key),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trf('{0} لە {1} شوێن تەواون', [
                        AppLang.localDigits('$done'),
                        AppLang.localDigits('${places.length}'),
                      ]),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondaryOf(context)),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: places.isEmpty ? 1 : done / places.length,
                        minHeight: 8,
                        color: AppColors.toneTeal,
                        backgroundColor: AppColors.borderOf(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppSearchField(
                      controller: _search,
                      hint: tr('گەڕان بەدوای شوێن...'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    tr(query.isEmpty
                        ? 'هیچ شوێنێک ئەمەی کەم نییە'
                        : 'هیچ ئەنجامێک نەدۆزرایەوە'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(Map<String, dynamic> place) {
    final sub = [place['category'], place['address']]
        .map((e) => (e ?? '').toString().trim())
        .where((e) => e.isNotEmpty)
        .map(tr)
        .join('، ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: AppColors.surfaceOf(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppColors.borderOf(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          title: Text('${place['name'] ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          subtitle: sub.isEmpty
              ? null
              : Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Icon(Icons.edit_rounded,
              size: 20, color: AppColors.primaryOf(context)),
          onTap: () => _edit(place),
        ),
      ),
    );
  }
}
