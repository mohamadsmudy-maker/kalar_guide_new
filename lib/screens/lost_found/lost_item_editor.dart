// lib/screens/lost_found/lost_item_editor.dart
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/tr.dart';
import '../../services/image_service.dart';
import '../../services/lost_found_service.dart';
import '../../widgets/feedback/app_snack_bar.dart';
import '../../widgets/feedback/app_alert_dialog.dart';

/// ✏️ زیادکردن/دەستکاریکردنی بابەتێکی ونبوو (تەنها بەڕێوەبەری بەشەکە)
class LostItemEditor extends StatefulWidget {
  const LostItemEditor({super.key, this.item, this.initialKind = 'lost', this.defaultPhone = '', this.saver});

  final LostItem? item;
  final String initialKind;
  final String defaultPhone;

  /// بۆ تاقیکردنەوە
  final Future<void> Function(LostItem item)? saver;

  @override
  State<LostItemEditor> createState() => _LostItemEditorState();
}

class _LostItemEditorState extends State<LostItemEditor> {
  final _form = GlobalKey<FormState>();
  late String _kind = widget.item?.kind ?? widget.initialKind;
  late String _category = widget.item?.category ?? 'other';
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _desc = TextEditingController(text: widget.item?.description ?? '');
  late final _place = TextEditingController(text: widget.item?.place ?? '');
  late final _phone = TextEditingController(text: widget.item?.contactPhone ?? widget.defaultPhone);
  late String _image = widget.item?.imageUrl ?? '';
  late DateTime? _date = widget.item?.itemDate ?? DateTime.now();
  late bool _resolved = widget.item?.resolved ?? false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _place, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(kind: AppMessageKind.error, content: Text(tr(m))));

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final url = await ImageCompressionService.uploadImage(file);
      if (mounted) setState(() => _image = url);
    } catch (e) {
      debugPrint('⚠️ lost image upload: $e');
      if (mounted) _snack('بارکردنی وێنە سەرکەوتوو نەبوو');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final item = LostItem(
      id: widget.item?.id,
      kind: _kind,
      category: _category,
      title: _title.text,
      description: _desc.text,
      place: _place.text,
      imageUrl: _image,
      contactPhone: _phone.text,
      itemDate: _date,
      status: _resolved ? 'resolved' : 'open',
    );
    setState(() => _busy = true);
    try {
      await (widget.saver ?? LostFoundService.save)(item);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('⚠️ lost save: $e');
      if (mounted) {
        setState(() => _busy = false);
        _snack('پاشەکەوت نەکرا. دڵنیابە کە تۆ بەڕێوەبەری ئەم بەشەیت.');
      }
    }
  }

  Future<void> _delete() async {
    final id = widget.item?.id;
    if (id == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: AppLang.direction,
        child: AppAlertDialog(
          tone: DialogTone.danger,
          title: Text(tr('سڕینەوە')),
          content: Text(tr('ئایا دڵنیایت؟')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('پاشگەزبوونەوە'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('سڕینەوە'))),
          ],
        ),
      ),
    );
    if (yes != true) return;
    try {
      await LostFoundService.delete(id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _snack('هەڵەیەک ڕوویدا');
    }
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label, {String? hint}) =>
        InputDecoration(labelText: tr(label), hintText: hint == null ? null : tr(hint), border: const OutlineInputBorder());
    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr(widget.item == null ? 'زیادکردنی بابەت' : 'دەستکاریکردن')),
          actions: [
            if (widget.item != null)
              IconButton(onPressed: _busy ? null : _delete, icon: const Icon(Icons.delete_outline_rounded)),
          ],
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'lost', label: Text(tr('ونبوو'))),
                  ButtonSegment(value: 'found', label: Text(tr('دۆزراوە'))),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: deco('جۆر'),
                items: [
                  for (final e in lostCategories.entries) DropdownMenuItem(value: e.key, child: Text(tr(e.value))),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('lost-title'),
                controller: _title,
                maxLength: 120,
                decoration: deco('ناونیشان', hint: 'بۆ نموونە: جزدانی ڕەش لە بازاڕ'),
                validator: (v) => (v ?? '').trim().length < 2 ? tr('ناونیشان بنووسە') : null,
              ),
              TextFormField(
                controller: _desc,
                maxLength: 1000,
                maxLines: 4,
                decoration: deco('وەسف'),
              ),
              TextFormField(controller: _place, maxLength: 120, decoration: deco('شوێن / گەڕەک')),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                // ژمارەی تەلەفۆن هەمیشە چەپ بۆ ڕاست، تا «0770 123 4567» پێچەوانە نەبێتەوە
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.end,
                maxLength: 30,
                decoration: deco('ژمارەی پەیوەندی'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_rounded),
                title: Text(tr('بەروار')),
                subtitle: Text(_date == null
                    ? '—'
                    : AppLang.localDigits('${_date!.year}/${_date!.month}/${_date!.day}')),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date ?? DateTime.now(),
                    firstDate: DateTime.now().subtract(const Duration(days: 365)),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(12)),
                child: Text(
                  tr('⚠️ وێنەی ناسنامە، پاسپۆرت یان کارتی بانک دامەنێ. تەنها جۆری بەڵگەنامەکە بنووسە؛ خاوەنەکەی بە پەیوەندیکردن دەیسەلمێنێت.'),
                  style: const TextStyle(fontSize: 12.5, height: 1.5, color: Color(0xFF92400E)),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                if (_image.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(_image, width: 64, height: 64, fit: BoxFit.cover),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickImage,
                  icon: const Icon(Icons.photo_rounded),
                  label: Text(tr(_image.isEmpty ? 'وێنە (ئیختیاری)' : 'گۆڕینی وێنە')),
                ),
                if (_image.isNotEmpty)
                  IconButton(onPressed: () => setState(() => _image = ''), icon: const Icon(Icons.close_rounded)),
              ]),
              if (widget.item != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('گەڕێندرایەوە بۆ خاوەنەکەی')),
                  value: _resolved,
                  onChanged: (v) => setState(() => _resolved = v),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('lost-save'),
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded),
                label: Text(tr('پاشەکەوتکردن')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
