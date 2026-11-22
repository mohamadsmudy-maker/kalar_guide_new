// lib/screens/attendance/attendance_widgets.dart
//
// بەشە هاوبەشەکانی شاشەکانی غیابات (چاودێر و ئەدمین).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/attendance_service.dart';

const attGreen = Color(0xFF0F9D7A);
const attRed = Color(0xFFDC3545);
const attOrange = Color(0xFFD9822B);
const attBlue = Color(0xFF1E88E5);

void attSnack(BuildContext context, String msg, {bool ok = true}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: ok ? attGreen : attRed,
    content: Text(msg, textDirection: TextDirection.rtl),
  ));
}

String attTime(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Widget attErrorView(String msg, VoidCallback retry) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const Icon(Icons.wifi_off_rounded, size: 40, color: attRed),
        const SizedBox(height: 8),
        Text(msg, textAlign: TextAlign.center),
        TextButton(onPressed: retry, child: const Text('هەوڵدانەوە')),
      ]),
    );

Widget attEmptyView(IconData icon, String msg) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(children: [
        Icon(icon, size: 48, color: Colors.grey),
        const SizedBox(height: 10),
        Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );

/// دەقێک وەردەگرێت؛ null = پاشگەزبوونەوە
Future<String?> promptText(BuildContext context,
    {required String title, String hint = '', String action = 'باشە', String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 300,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('پاشگەزبوونەوە')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(action)),
        ],
      ),
    ),
  );
}

/// تۆمارکردنی ئیزافی کار یان لێبڕین بۆ کرێکارێک. true = تۆمار کرا.
Future<bool?> showAdjustmentDialog(
  BuildContext context, {
  required int workerId,
  required String workerName,
  required String kind,
  required List<AttShift> shifts,
  String? shift,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _AdjustmentDialog(
      workerId: workerId,
      workerName: workerName,
      kind: kind,
      shifts: shifts,
      shift: shift,
    ),
  );
}

class _AdjustmentDialog extends StatefulWidget {
  const _AdjustmentDialog({
    required this.workerId,
    required this.workerName,
    required this.kind,
    required this.shifts,
    this.shift,
  });

  final int workerId;
  final String workerName;
  final String kind;
  final List<AttShift> shifts;
  final String? shift;

  @override
  State<_AdjustmentDialog> createState() => _AdjustmentDialogState();
}

class _AdjustmentDialogState extends State<_AdjustmentDialog> {
  late String _kind = widget.kind;
  late String? _shift = widget.shift;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  Future<void> _save() async {
    final amount = num.tryParse(_amount.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      attSnack(context, 'بڕەکە بنووسە', ok: false);
      return;
    }
    setState(() => _saving = true);
    try {
      await AttendanceService.addAdjustment(
        workerId: widget.workerId,
        kind: _kind,
        amount: amount,
        date: _date,
        shift: _shift,
        note: _note.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('⚠️ adjustment: $e');
      if (mounted) {
        setState(() => _saving = false);
        attSnack(context, 'تۆمار نەکرا', ok: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(widget.workerName),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'overtime', label: Text('ئیزافی کار')),
                  ButtonSegment(value: 'deduction', label: Text('لێبڕین')),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'بڕ (دینار)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              if (widget.shifts.length > 1)
                DropdownButtonFormField<String?>(
                  initialValue: _shift,
                  decoration: const InputDecoration(labelText: 'شەفت', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('دیاری نەکراو')),
                    for (final s in widget.shifts) DropdownMenuItem(value: s.key, child: Text(s.name)),
                  ],
                  onChanged: (v) => setState(() => _shift = v),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text('بەروار: ${AttendanceService.ymd(_date)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime.now().subtract(const Duration(days: 62)),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'تێبینی / هۆکار', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('پاشگەزبوونەوە')),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('تۆمارکردن')),
        ],
      ),
    );
  }
}

/// فۆرمی کرێکار: ناو، مۆبایل و شەفتەکان. ئەگەر [withSalary] بێت مووچەی
/// هەر شەفتێکیش دەپرسێت (ئەدمین). ئەنجام: null = پاشگەزبوونەوە.
class AttWorkerForm {
  const AttWorkerForm({required this.name, required this.phone, required this.shifts, this.note = ''});

  final String name;
  final String phone;
  final String note;
  final List<AttShiftSalary> shifts;
}

Future<AttWorkerForm?> showWorkerForm(
  BuildContext context, {
  required String title,
  required List<AttShift> shifts,
  bool withSalary = false,
  bool editableName = true,
  String noteLabel = 'تێبینی',
  AttWorkerForm? initial,
  String action = 'پاشەکەوت',
}) {
  return showDialog<AttWorkerForm>(
    context: context,
    builder: (_) => _WorkerFormDialog(
      title: title,
      shifts: shifts,
      withSalary: withSalary,
      editableName: editableName,
      noteLabel: noteLabel,
      initial: initial,
      action: action,
    ),
  );
}

class _WorkerFormDialog extends StatefulWidget {
  const _WorkerFormDialog({
    required this.title,
    required this.shifts,
    required this.withSalary,
    required this.editableName,
    required this.noteLabel,
    required this.action,
    this.initial,
  });

  final String title;
  final List<AttShift> shifts;
  final bool withSalary;
  final bool editableName;
  final String noteLabel;
  final String action;
  final AttWorkerForm? initial;

  @override
  State<_WorkerFormDialog> createState() => _WorkerFormDialogState();
}

class _WorkerFormDialogState extends State<_WorkerFormDialog> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  final Map<String, bool> _on = {};
  final Map<String, TextEditingController> _salary = {};

  @override
  void initState() {
    super.initState();
    for (final s in widget.shifts) {
      final cur = widget.initial?.shifts.where((x) => x.shift == s.key).firstOrNull;
      _on[s.key] = cur != null || (widget.initial == null && s == widget.shifts.first);
      _salary[s.key] = TextEditingController(text: cur == null || cur.salary == 0 ? '' : '${cur.salary.round()}');
    }
  }

  void _ok() {
    if (_name.text.trim().length < 2) {
      attSnack(context, 'ناوی کرێکار بنووسە', ok: false);
      return;
    }
    final shifts = [
      for (final s in widget.shifts)
        if (_on[s.key] == true) AttShiftSalary(s.key, num.tryParse(_salary[s.key]!.text.trim()) ?? 0),
    ];
    if (shifts.isEmpty) {
      attSnack(context, 'لانیکەم یەک شەفت هەڵبژێرە', ok: false);
      return;
    }
    Navigator.pop(
        context, AttWorkerForm(name: _name.text.trim(), phone: _phone.text.trim(), note: _note.text.trim(), shifts: shifts));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(widget.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                enabled: widget.editableName,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'ناوی سیانی', border: OutlineInputBorder()),
              ),
              TextField(
                controller: _phone,
                enabled: widget.editableName,
                keyboardType: TextInputType.phone,
                maxLength: 30,
                decoration: const InputDecoration(labelText: 'ژمارەی مۆبایل (ئارەزوومەندانە)', border: OutlineInputBorder()),
              ),
              const Text('شەفتەکان', style: TextStyle(fontWeight: FontWeight.w800)),
              for (final s in widget.shifts) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _on[s.key],
                  title: Text(s.name),
                  onChanged: (v) => setState(() => _on[s.key] = v ?? false),
                ),
                if (widget.withSalary && _on[s.key] == true)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: _salary[s.key],
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'مووچەی مانگانەی ${s.name} (دینار)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              TextField(
                controller: _note,
                maxLength: 300,
                decoration: InputDecoration(labelText: widget.noteLabel, border: const OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('پاشگەزبوونەوە')),
          FilledButton(onPressed: _ok, child: Text(widget.action)),
        ],
      ),
    );
  }
}

/// چیپی دۆخی داواکاری
Widget attRequestStatusChip(String status) {
  final (label, color) = switch (status) {
    'approved' => ('پەسەندکرا', attGreen),
    'rejected' => ('ڕەتکرایەوە', attRed),
    _ => ('چاوەڕوانی ئەدمین', attOrange),
  };
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
  );
}
