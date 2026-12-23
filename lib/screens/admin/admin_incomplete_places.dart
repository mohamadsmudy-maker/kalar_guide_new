import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../models/opening_hours.dart';
import '../../services/admin_today_service.dart';
import '../../utils/db_errors.dart';
import '../../utils/place_display.dart';
import '../../widgets/common/app_search_field.dart';
import '../../widgets/common/filter_pill.dart';
import '../../widgets/common/page_header.dart';
import '../../widgets/feedback/app_sheet.dart';
import '../../widgets/feedback/app_snack_bar.dart';
import '../../widgets/opening_hours_widgets.dart';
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

/// 🧩 شوێنە ناتەواوەکان: ئەدمین دەبینێت چی کەمە و بە یەک کرتە پڕی دەکاتەوە.
/// تەلەفۆن و کاتی کارکردن لە پەنجەرەیەکی بچووکدا، ئەوانی تر لە فۆرمی تەواودا.
class AdminIncompletePlacesScreen extends StatefulWidget {
  const AdminIncompletePlacesScreen({super.key, this.loader, this.saver});

  /// بۆ تاقیکردنەوە
  final Future<List<Map<String, dynamic>>> Function()? loader;
  final Future<void> Function(Object id, {String? phone, OpeningHours? hours})? saver;

  @override
  State<AdminIncompletePlacesScreen> createState() =>
      _AdminIncompletePlacesScreenState();
}

class _AdminIncompletePlacesScreenState
    extends State<AdminIncompletePlacesScreen> {
  static const _kinds = {
    'phone': ('ژمارەی تەلەفۆن', Icons.phone_disabled_rounded),
    'hours': ('کاتی کارکردن', Icons.schedule_rounded),
    'image': ('وێنە', Icons.hide_image_rounded),
    'location': ('شوێن لەسەر نەخشە', Icons.location_off_rounded),
    'category': ('بەش', Icons.category_rounded),
  };

  final _search = TextEditingController();
  List<Map<String, dynamic>>? _places;
  bool _failed = false;
  String _kind = 'phone';
  Set<String> _skipped = const {};
  int _doneToday = 0;

  /// تەلەفۆن و کات لە [IncompletePlace] دێن: مزگەوت و پارک پێویستیان پێی نییە،
  /// و ئەوەی ئەدمین لای بردووە دووبارە نایەتەوە
  List<String> _missing(Map<String, dynamic> p) {
    final quick = _skipped.contains('${p['id']}') ? null : IncompletePlace.of(p);
    return [
      if (quick?.noPhone ?? false) 'phone',
      if (quick?.noHours ?? false) 'hours',
      for (final k in missingInPlace(p))
        if (k != 'phone') k,
    ];
  }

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
      final skipped = await AdminToday.skippedPlaces();
      final doneToday = await AdminToday.placesDoneToday();
      if (!mounted) return;
      setState(() {
        _skipped = skipped;
        _doneToday = doneToday;
        _places = [for (final r in rows) Map<String, dynamic>.from(r)];
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _places == null);
    }
  }

  Future<void> _edit(Map<String, dynamic> place) async {
    final quick = _kind == 'phone' || _kind == 'hours' ? IncompletePlace.of(place) : null;
    if (quick != null) return _quickEdit(quick);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => AddStoreScreen(storeToEdit: place)),
    );
    if (mounted) await _load();
  }

  Future<void> _quickEdit(IncompletePlace p) async {
    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PlaceSheet(
          place: p, focusPhone: _kind == 'phone', saver: widget.saver ?? AdminToday.savePlace),
    );
    if (result == null) return;
    if (result == _SheetResult.skipped) {
      await AdminToday.skipPlace(p.id);
    } else {
      await AdminToday.markPlaceDone();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(AppSnackBar(kind: AppMessageKind.success, content: Text(tr('پاشەکەوت کرا'))));
    }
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
    final missing = [for (final p in places) (p, _missing(p))];
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final (p, m) in missing)
        if (m.contains(_kind) && '${p['name']}'.toLowerCase().contains(query))
          p,
    ];
    final done =
        places.length - missing.where((e) => e.$2.contains(_kind)).length;
    // ئەوانەی خەڵک زۆرتر پەیوەندییان پێوە دەکات لە پێشەوە
    if (_kind == 'phone' || _kind == 'hours') {
      final rank = {for (final p in shown) p['id']: IncompletePlace.of(p)?.rank ?? 9};
      shown.sort((a, b) {
        final r = rank[a['id']]!.compareTo(rank[b['id']]!);
        return r != 0 ? r : '${a['name']}'.compareTo('${b['name']}');
      });
    }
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
                    const SizedBox(height: 8),
                    Text(
                      trf('ئامانجی ئەمڕۆ: {0} لە {1}', [_doneToday, AdminToday.placesPerDay]),
                      key: const ValueKey('places-goal'),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _doneToday >= AdminToday.placesPerDay
                              ? AppColors.toneTeal
                              : AppColors.textSecondaryOf(context)),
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

enum _SheetResult { saved, skipped }

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({required this.place, required this.focusPhone, required this.saver});
  final IncompletePlace place;
  final bool focusPhone;
  final Future<void> Function(Object id, {String? phone, OpeningHours? hours}) saver;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  final _phone = TextEditingController();
  OpeningHours? _hours;
  String? _phoneError;
  String? _saveError;
  bool _saving = false;

  /// لە لیستی تەلەفۆندا داخراوە، بۆ ئەوەی دوگمەی پاشەکەوتکردن لەبەر چاو بێت
  late bool _showHours = !widget.focusPhone;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _phone.text.trim();
    final phone = raw.isEmpty ? null : normalizePhone(raw);
    if (raw.isNotEmpty && phone == null) {
      setState(() => _phoneError = tr('ژمارەکە دروست نییە'));
      return;
    }
    setState(() {
      _saving = true;
      _phoneError = _saveError = null;
    });
    try {
      await widget.saver(widget.place.id, phone: phone, hours: _hours);
      if (mounted) Navigator.pop(context, _SheetResult.saved);
    } catch (e) {
      debugPrint('❌ save place info: $e');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = friendlyDbError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.place;
    final canSave = !_saving && (_phone.text.trim().isNotEmpty || _hours != null);
    return Directionality(
      textDirection: AppLang.direction,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: tr(p.name),
              subtitle: tr(p.kind),
              icon: PlaceDisplay.icon('${p.name} ${p.kind}'),
              inset: 0,
            ),
            if (p.noPhone) ...[
              TextField(
                key: const ValueKey('place-phone'),
                controller: _phone,
                autofocus: widget.focusPhone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                onChanged: (_) => setState(() => _phoneError = null),
                decoration: InputDecoration(
                  labelText: tr('ژمارەی تەلەفۆن'),
                  hintText: '07XX XXX XXXX',
                  hintTextDirection: TextDirection.ltr,
                  prefixIcon: const Icon(Icons.phone_rounded),
                  errorText: _phoneError,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (p.noHours) ...[
              if (_showHours)
                OpeningHoursEditor(onChanged: (h) => setState(() => _hours = h))
              else
                OutlinedButton.icon(
                  key: const ValueKey('place-hours'),
                  onPressed: () => setState(() => _showHours = true),
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(tr('کاتی کارکردنیش زیاد بکە')),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                ),
              const SizedBox(height: 16),
            ],
            if (_saveError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_saveError!, style: TextStyle(color: Theme.of(context).colorScheme.error, height: 1.6)),
              ),
            FilledButton(
              key: const ValueKey('place-save'),
              onPressed: canSave ? _save : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _saving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : Text(tr('پاشەکەوتکردن'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('place-skip'),
              onPressed: _saving ? null : () => Navigator.pop(context, _SheetResult.skipped),
              child: Text(tr('ئەم زانیارییە پێویست نییە، لە لیستەکە لایبە')),
            ),
          ],
        ),
      ),
    );
  }
}
