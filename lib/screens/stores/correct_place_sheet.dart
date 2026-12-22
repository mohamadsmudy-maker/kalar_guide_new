import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../services/auth_service.dart';
import '../../services/place_correction_service.dart';
import '../../services/prayer/kalar_prayer_times.dart';

/// ✏️ «زانیارییەک هەڵەیە؟» — ژمارە، ناونیشان یان ناوی دروست بۆ ئەدمین دەنێردرێت
class CorrectPlaceSheet extends StatefulWidget {
  const CorrectPlaceSheet({super.key, required this.place, this.sender});

  final Map<String, dynamic> place;

  /// بۆ تاقیکردنەوە
  final Future<String> Function(Map<String, String> changed, String? note)?
      sender;

  static Future<void> show(BuildContext context, Map<String, dynamic> place) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => CorrectPlaceSheet(place: place),
    );
  }

  @override
  State<CorrectPlaceSheet> createState() => _CorrectPlaceSheetState();
}

class _CorrectPlaceSheetState extends State<CorrectPlaceSheet> {
  late final _fields = {
    for (final f in PlaceCorrectionService.fields)
      f: TextEditingController(text: (widget.place[f] ?? '').toString().trim()),
  };
  final _note = TextEditingController();
  bool _closed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final changed = PlaceCorrectionService.changes(
        widget.place, {for (final e in _fields.entries) e.key: e.value.text});
    final note = [
      if (_closed) PlaceCorrectionService.closedNote,
      if (_note.text.trim().isNotEmpty) _note.text.trim(),
    ].join(' — ');
    if (changed.isEmpty && note.isEmpty) {
      setState(() => _error = tr('هیچ شتێکت نەگۆڕیوە'));
      return;
    }
    final digits = KalarPrayerTimes.toLatinDigits(changed['phone'] ?? '')
        .replaceAll(RegExp(r'\D'), '');
    if (changed.containsKey('phone') &&
        (digits.length < 3 || digits.length > 15)) {
      setState(() => _error = tr('ژمارەی مۆبایل دروست نییە'));
      return;
    }
    if (changed.containsKey('phone')) {
      changed['phone'] = KalarPrayerTimes.toLatinDigits(changed['phone']!);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result =
        await (widget.sender?.call(changed, note.isEmpty ? null : note) ??
            PlaceCorrectionService.send(widget.place, changed,
                note: note.isEmpty ? null : note));
    if (!mounted) return;
    if (result != 'ok') {
      setState(() {
        _busy = false;
        _error = tr(switch (result) {
          'login' => 'سەرەتا بچۆ ژوورەوە.',
          'refused' => 'ئێستا ناتوانرێت پێشنیار بنێردرێت، دواتر هەوڵ بدەرەوە',
          _ => 'ئینتەرنێتەکەت بپشکنە و دووبارە هەوڵبدەوە',
        });
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
      content: Text(tr('سوپاس! دوای پشکنینی ئەدمین زانیارییەکە نوێ دەبێتەوە.')),
      backgroundColor: AppColors.toneTeal,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = AuthSessionManager.isLoggedIn || widget.sender != null;
    return Directionality(
      textDirection: AppLang.direction,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('ڕاستکردنەوەی زانیاری'),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
              tr('ئەوەی هەڵەیە یان کەمە لێرە ڕاستی بکەرەوە.'),
              style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: AppColors.textSecondaryOf(context)),
            ),
            const SizedBox(height: 14),
            if (!loggedIn) ...[
              Text(tr('بۆ ناردنی ڕاستکردنەوە سەرەتا بچۆ ژوورەوە'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/auth')
                    .then((_) => mounted ? setState(() {}) : null),
                icon: const Icon(Icons.login_rounded),
                label: Text(tr('چوونەژوورەوە')),
              ),
            ] else ...[
              _field('phone', tr('ژمارەی تەلەفۆن'), Icons.phone_rounded,
                  keyboard: TextInputType.phone, max: 30),
              const SizedBox(height: 12),
              _field('address', tr('ناونیشان'), Icons.place_rounded, max: 200),
              const SizedBox(height: 12),
              _field('name', tr('ناوی شوێن'), Icons.storefront_rounded,
                  max: 120),
              const SizedBox(height: 4),
              SwitchListTile(
                key: const ValueKey('place-closed'),
                contentPadding: EdgeInsets.zero,
                title: Text(tr('ئەم شوێنە داخراوە یان نەماوە')),
                value: _closed,
                onChanged: (v) => setState(() => _closed = v),
              ),
              TextField(
                controller: _note,
                maxLength: 400,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: tr('تێبینی (ئارەزوومەندانە)'),
                  prefixIcon: const Icon(Icons.notes_rounded),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(_error!,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.error)),
                ),
              FilledButton.icon(
                key: const ValueKey('correct-send'),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded),
                label: Text(tr('ناردنی ڕاستکردنەوە')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field(String key, String label, IconData icon,
      {TextInputType? keyboard, required int max}) {
    return TextField(
      key: ValueKey('correct-$key'),
      controller: _fields[key],
      keyboardType: keyboard,
      maxLength: max,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
    );
  }
}
