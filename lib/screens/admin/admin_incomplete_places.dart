// lib/screens/admin/admin_incomplete_places.dart
import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../models/opening_hours.dart';
import '../../services/admin_today_service.dart';
import '../../utils/db_errors.dart';
import '../../utils/place_display.dart';
import '../../widgets/feedback/app_sheet.dart';
import '../../widgets/feedback/app_snack_bar.dart';
import '../../widgets/opening_hours_widgets.dart';

/// 📇 ئەو شوێنانەی تەلەفۆن یان کاتی کارکردنیان نییە — یەک بە یەک و بە خێرایی
class AdminIncompletePlacesScreen extends StatefulWidget {
  const AdminIncompletePlacesScreen({super.key, this.loader, this.saver});

  // بۆ تاقیکردنەوە
  final Future<List<IncompletePlace>> Function()? loader;
  final Future<void> Function(Object id, {String? phone, OpeningHours? hours})? saver;

  @override
  State<AdminIncompletePlacesScreen> createState() => _AdminIncompletePlacesScreenState();
}

class _AdminIncompletePlacesScreenState extends State<AdminIncompletePlacesScreen> {
  List<IncompletePlace>? _places;
  bool _error = false;
  bool _phones = true;
  String _query = '';
  int _doneToday = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await (widget.loader ?? AdminToday.loadPlaces)();
      final done = await AdminToday.placesDoneToday();
      if (!mounted) return;
      setState(() {
        _places = list;
        _doneToday = done;
        _error = false;
      });
    } catch (e) {
      debugPrint('⚠️ incomplete places: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _edit(IncompletePlace p) async {
    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PlaceSheet(place: p, focusPhone: _phones, saver: widget.saver ?? AdminToday.savePlace),
    );
    if (result == null || !mounted) return;
    if (result == _SheetResult.skipped) {
      await AdminToday.skipPlace(p.id);
      if (mounted) setState(() => _places!.removeWhere((e) => e.id == p.id));
      return;
    }
    await AdminToday.markPlaceDone();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppSnackBar(kind: AppMessageKind.success, content: Text(tr('پاشەکەوت کرا'))));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final all = _places;
    final phones = all?.where((p) => p.noPhone).length ?? 0;
    final hours = all?.where((p) => p.noHours).length ?? 0;
    final q = _query.trim();
    final list = [
      for (final p in all ?? const <IncompletePlace>[])
        if ((_phones ? p.noPhone : p.noHours) && (q.isEmpty || p.name.contains(q) || tr(p.name).contains(q))) p,
    ];

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        appBar: AppBar(title: Text(tr('زانیاری شوێنەکان'))),
        body: _error && all == null
            ? _Message(
                icon: Icons.cloud_off_rounded,
                text: tr('زانیارییەکان نەهاتن. ئینتەرنێتەکەت بپشکنە'),
                action: FilledButton(onPressed: _load, child: Text(tr('دووبارە هەوڵ بدەرەوە'))),
              )
            : all == null
                ? const Center(child: CircularProgressIndicator())
                : Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Text(
                        trf('ئامانجی ئەمڕۆ: {0} لە {1}', [_doneToday, AdminToday.placesPerDay]),
                        key: const ValueKey('places-goal'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _doneToday >= AdminToday.placesPerDay
                              ? (dark ? const Color(0xFF4ADE9F) : AppColors.green)
                              : (dark ? const Color(0xFFB4B7C3) : AppColors.textSecondary),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(value: true, label: Text(trf('{0} بێ تەلەفۆن', [phones]))),
                            ButtonSegment(value: false, label: Text(trf('{0} بێ کاتی کارکردن', [hours]))),
                          ],
                          selected: {_phones},
                          onSelectionChanged: (v) => setState(() => _phones = v.first),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: tr('گەڕان بە ناوی شوێن...'),
                          prefixIcon: const Icon(Icons.search_rounded),
                        ),
                      ),
                    ),
                    Expanded(
                      child: list.isEmpty
                          ? _Message(
                              icon: q.isEmpty ? Icons.check_circle_rounded : Icons.search_off_rounded,
                              text: tr(q.isEmpty ? 'هەموو شوێنەکان تەواون' : 'هیچ ئەنجامێک نەدۆزرایەوە'),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.builder(
                                padding: const EdgeInsets.only(bottom: 24),
                                itemCount: list.length,
                                itemBuilder: (_, i) {
                                  final p = list[i];
                                  return SheetTile(
                                    key: ValueKey('place-${p.id}'),
                                    title: tr(p.name),
                                    subtitle: tr(p.kind),
                                    icon: PlaceDisplay.icon('${p.name} ${p.kind}'),
                                    onTap: () => _edit(p),
                                  );
                                },
                              ),
                            ),
                    ),
                  ]),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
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
