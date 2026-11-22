// lib/screens/attendance/attendance_requests_screen.dart
//
// 📝 چاودێر: داواکاری زیادکردنی کرێکاری نوێ و بینینی دۆخی داواکارییەکانی
// (زیادکردن/لابردن). ئەدمین پەسەندیان دەکات.

import 'package:flutter/material.dart';

import '../../services/attendance_service.dart';
import 'attendance_widgets.dart';

class AttendanceRequestsScreen extends StatefulWidget {
  const AttendanceRequestsScreen({super.key, required this.team, required this.shifts});

  final AttTeam team;
  final List<AttShift> shifts;

  @override
  State<AttendanceRequestsScreen> createState() => _AttendanceRequestsScreenState();
}

class _AttendanceRequestsScreenState extends State<AttendanceRequestsScreen> {
  List<AttRequest>? _items;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final items = await AttendanceService.requests(team: widget.team.key);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('⚠️ attendance requests: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _requestAdd() async {
    final f = await showWorkerForm(
      context,
      title: 'داوای زیادکردنی کرێکار',
      shifts: widget.shifts,
      noteLabel: 'هۆکار / تێبینی بۆ ئەدمین',
      action: 'ناردنی داواکاری',
    );
    if (f == null) return;
    try {
      final r = await AttendanceService.requestAdd(widget.team.key, f.name, f.phone, f.shifts, reason: f.note);
      if (!mounted) return;
      attSnack(context, r == 'ok' ? 'داواکاری نێردرا بۆ ئەدمین' : AttendanceService.message(r), ok: r == 'ok');
      _load();
    } catch (e) {
      if (mounted) attSnack(context, 'هەڵەیەک ڕوویدا', ok: false);
    }
  }

  String _shiftNames(List<AttShiftSalary> s) =>
      s.map((x) => widget.shifts.firstWhere((v) => v.key == x.shift, orElse: () => AttShift(key: x.shift, name: x.shift)).name).join(' + ');

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: attGreen,
          foregroundColor: Colors.white,
          centerTitle: true,
          title: Text('داواکارییەکان — ${widget.team.name}', style: const TextStyle(fontWeight: FontWeight.w900)),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: attGreen,
          foregroundColor: Colors.white,
          onPressed: _requestAdd,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('کرێکاری نوێ'),
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
            children: [
              const Text(
                'بۆ لابردنی کرێکار: لە لیستی غیابات، لەسەر ⋮ ی تەنیشت ناوەکەی بدە ← «داوای لابردن».\n'
                'هەموو زیادکردن و لابردنێک دوای پەسەندکردنی ئەدمین جێبەجێ دەبێت.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              if (_error)
                attErrorView('نەتوانرا بار بکرێت', _load)
              else if (items == null)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else if (items.isEmpty)
                attEmptyView(Icons.inbox_rounded, 'هیچ داواکارییەک نییە')
              else
                for (final r in items)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: Icon(r.isAdd ? Icons.person_add_rounded : Icons.person_remove_rounded,
                          color: r.isAdd ? attGreen : attRed),
                      title: Text('${r.isAdd ? 'زیادکردن' : 'لابردن'}: ${r.displayName}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (r.isAdd && r.shifts.isNotEmpty) Text(_shiftNames(r.shifts)),
                          if (r.reason.isNotEmpty) Text('هۆکار: ${r.reason}'),
                          if (r.reviewNote.isNotEmpty) Text('وەڵامی ئەدمین: ${r.reviewNote}'),
                          if (r.createdAt != null)
                            Text('${AttendanceService.ymd(r.createdAt!)} ${attTime(r.createdAt!)}',
                                style: const TextStyle(fontSize: 11.5)),
                        ],
                      ),
                      trailing: attRequestStatusChip(r.status),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
