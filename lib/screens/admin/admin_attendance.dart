// lib/screens/admin/admin_attendance.dart
//
// 🧹 ئەدمین: غیاباتی کرێکارانی خۆڵ و خاشاک.
//   • داواکاری: پەسەندکردنی زیادکردن/لابردنی کرێکار (مووچە لێرە دادەنرێت)
//   • کرێکاران: لیست، شەفت و مووچەی هەر شەفتێک، زیادکردنی ڕاستەوخۆ
//   • ڕۆژانە: کام تیم ناردوویەتی، کێ غیاب بووە، ڕاستکردنەوەی هەر ڕۆژێک
//   • ڕاپۆرت: ڕاپۆرتی مانگانە + لێبڕین و ئیزافی + PDF
//   • ڕێکخستن: ژمارەی مۆبایلی چاودێرەکان و دوایین کاتی ناردنی هەر شەفتێک
//
// ئامرازێکی ناوخۆیی ستافە، بۆیە تەنها بە کوردییە.

import 'package:flutter/material.dart';

import '../../services/attendance_pdf_service.dart';
import '../../services/attendance_service.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/attendance_widgets.dart';

class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({super.key});

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  List<AttTeam>? _teams;
  List<AttShift> _shifts = const [];
  bool _error = false;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _loadBase();
  }

  Future<void> _loadBase() async {
    setState(() => _error = false);
    try {
      final r = await Future.wait<Object>([
        AttendanceService.teams(),
        AttendanceService.shifts(),
        AttendanceService.pendingCount(),
      ]);
      if (!mounted) return;
      setState(() {
        _teams = r[0] as List<AttTeam>;
        _shifts = r[1] as List<AttShift>;
        _pending = r[2] as int;
      });
    } catch (e) {
      debugPrint('⚠️ admin attendance: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teams = _teams;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: attGreen,
            foregroundColor: Colors.white,
            centerTitle: true,
            title: const Text('غیاباتی کرێکاران', style: TextStyle(fontWeight: FontWeight.w900)),
            bottom: TabBar(
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              tabs: [
                Tab(text: _pending > 0 ? 'داواکاری ($_pending)' : 'داواکاری'),
                const Tab(text: 'کرێکاران'),
                const Tab(text: 'ڕۆژانە'),
                const Tab(text: 'ڕاپۆرتی مانگ'),
                const Tab(text: 'ڕێکخستن'),
              ],
            ),
          ),
          body: _error
              ? attErrorView('نەتوانرا بار بکرێت. ئایا مایگرەیشنی 20261212_worker_attendance.sql جێبەجێ کراوە؟', _loadBase)
              : teams == null
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(children: [
                      _RequestsTab(teams: teams, shifts: _shifts, onChanged: _loadBase),
                      _WorkersTab(teams: teams, shifts: _shifts),
                      _DailyTab(teams: teams, shifts: _shifts),
                      _ReportTab(teams: teams, shifts: _shifts),
                      _SettingsTab(teams: teams, shifts: _shifts, onChanged: _loadBase),
                    ]),
        ),
      ),
    );
  }
}

String _teamName(List<AttTeam> teams, String key) =>
    teams.firstWhere((t) => t.key == key, orElse: () => AttTeam(key: key, name: key)).name;

String _shiftName(List<AttShift> shifts, String key) =>
    shifts.firstWhere((s) => s.key == key, orElse: () => AttShift(key: key, name: key)).name;

// ═══════════════════════════════════════════════════════════════════
// داواکارییەکان
// ═══════════════════════════════════════════════════════════════════
class _RequestsTab extends StatefulWidget {
  const _RequestsTab({required this.teams, required this.shifts, required this.onChanged});

  final List<AttTeam> teams;
  final List<AttShift> shifts;
  final VoidCallback onChanged;

  @override
  State<_RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<_RequestsTab> with AutomaticKeepAliveClientMixin {
  List<AttRequest>? _items;
  bool _history = false;
  bool _error = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final items = await AttendanceService.requests(pendingOnly: !_history);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('⚠️ att requests: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _decide(AttRequest r, bool approve) async {
    List<AttShiftSalary>? shifts;
    String note = '';
    if (approve && r.isAdd) {
      final f = await showWorkerForm(
        context,
        title: 'پەسەندکردنی ${r.name}',
        shifts: widget.shifts,
        withSalary: true,
        editableName: false,
        noteLabel: 'تێبینی بۆ چاودێر',
        initial: AttWorkerForm(name: r.name, phone: r.phone, shifts: r.shifts),
        action: 'پەسەندکردن',
      );
      if (f == null) return;
      shifts = f.shifts;
      note = f.note;
    } else {
      final t = await promptText(
        context,
        title: approve ? 'لابردنی ${r.displayName} پەسەند دەکەیت؟' : 'ڕەتکردنەوەی داواکاری',
        hint: 'تێبینی (ئارەزوومەندانە)',
        action: approve ? 'پەسەندکردن' : 'ڕەتکردنەوە',
      );
      if (t == null) return;
      note = t;
    }
    try {
      final res = await AttendanceService.review(r.id, approve, note: note, shifts: shifts);
      if (!mounted) return;
      attSnack(context, res == 'ok' ? (approve ? 'پەسەندکرا ✅' : 'ڕەتکرایەوە') : AttendanceService.message(res),
          ok: res == 'ok');
      _load();
      widget.onChanged();
    } catch (e) {
      if (mounted) attSnack(context, 'هەڵەیەک ڕوویدا', ok: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = _items;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('پیشاندانی داواکارییە کۆنەکانیش'),
            value: _history,
            onChanged: (v) {
              setState(() => _history = v);
              _load();
            },
          ),
          if (_error)
            attErrorView('نەتوانرا بار بکرێت', _load)
          else if (items == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (items.isEmpty)
            attEmptyView(Icons.task_alt_rounded, 'هیچ داواکارییەکی چاوەڕوان نییە')
          else
            for (final r in items)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 5),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(r.isAdd ? Icons.person_add_rounded : Icons.person_remove_rounded,
                            color: r.isAdd ? attGreen : attRed),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${r.isAdd ? 'زیادکردن' : 'لابردن'}: ${r.displayName}',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
                        ),
                        attRequestStatusChip(r.status),
                      ]),
                      const SizedBox(height: 6),
                      Text('تیم: ${_teamName(widget.teams, r.team)}'),
                      if (r.isAdd && r.phone.isNotEmpty) Text('مۆبایل: ${r.phone}'),
                      if (r.isAdd && r.shifts.isNotEmpty)
                        Text('شەفت: ${r.shifts.map((s) => _shiftName(widget.shifts, s.shift)).join(' + ')}'),
                      if (r.reason.isNotEmpty) Text('هۆکار: ${r.reason}'),
                      Text('لەلایەن: ${r.requestedByName}'
                          '${r.createdAt == null ? '' : '  •  ${AttendanceService.ymd(r.createdAt!)} ${attTime(r.createdAt!)}'}',
                          style: const TextStyle(fontSize: 12)),
                      if (r.reviewNote.isNotEmpty) Text('تێبینی: ${r.reviewNote}', style: const TextStyle(fontSize: 12)),
                      if (r.status == 'pending')
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          TextButton(
                            onPressed: () => _decide(r, false),
                            style: TextButton.styleFrom(foregroundColor: attRed),
                            child: const Text('ڕەتکردنەوە'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () => _decide(r, true),
                            style: FilledButton.styleFrom(backgroundColor: attGreen),
                            child: const Text('پەسەندکردن'),
                          ),
                        ]),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// کرێکاران
// ═══════════════════════════════════════════════════════════════════
class _WorkersTab extends StatefulWidget {
  const _WorkersTab({required this.teams, required this.shifts});

  final List<AttTeam> teams;
  final List<AttShift> shifts;

  @override
  State<_WorkersTab> createState() => _WorkersTabState();
}

class _WorkersTabState extends State<_WorkersTab> with AutomaticKeepAliveClientMixin {
  List<AttWorker>? _items;
  late String _team = widget.teams.isEmpty ? '' : widget.teams.first.key;
  bool _inactive = false;
  bool _error = false;
  String _q = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final items = await AttendanceService.workers(team: _team, includeInactive: _inactive);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('⚠️ att workers: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _edit([AttWorker? w]) async {
    final f = await showWorkerForm(
      context,
      title: w == null ? 'کرێکاری نوێ — ${_teamName(widget.teams, _team)}' : 'دەستکاری ${w.name}',
      shifts: widget.shifts,
      withSalary: true,
      initial: w == null ? null : AttWorkerForm(name: w.name, phone: w.phone, note: w.note, shifts: w.shifts),
    );
    if (f == null) return;
    try {
      await AttendanceService.saveWorker(
          id: w?.id, team: w?.team ?? _team, name: f.name, phone: f.phone, note: f.note, shifts: f.shifts);
      if (mounted) attSnack(context, 'پاشەکەوت کرا ✅');
      _load();
    } catch (e) {
      debugPrint('⚠️ save worker: $e');
      if (mounted) attSnack(context, 'پاشەکەوت نەکرا', ok: false);
    }
  }

  Future<void> _setActive(AttWorker w, bool active) async {
    try {
      await AttendanceService.setWorkerActive(w.id, active);
      _load();
    } catch (e) {
      if (mounted) attSnack(context, 'هەڵەیەک ڕوویدا', ok: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = _items?.where((w) => _q.isEmpty || w.name.contains(_q)).toList();
    final total = <String, num>{};
    for (final w in items ?? const <AttWorker>[]) {
      if (!w.active) continue;
      for (final s in w.shifts) {
        total[s.shift] = (total[s.shift] ?? 0) + s.salary;
      }
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'att-add-worker',
        backgroundColor: attGreen,
        foregroundColor: Colors.white,
        onPressed: () => _edit(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('کرێکاری نوێ'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
          children: [
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final t in widget.teams)
                ChoiceChip(
                  label: Text(t.name),
                  selected: _team == t.key,
                  onSelected: (_) {
                    setState(() {
                      _team = t.key;
                      _items = null;
                    });
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                  isDense: true, prefixIcon: Icon(Icons.search_rounded), hintText: 'گەڕان', border: OutlineInputBorder()),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('پیشاندانی لابراوەکانیش'),
              value: _inactive,
              onChanged: (v) {
                setState(() => _inactive = v);
                _load();
              },
            ),
            if (items != null)
              Text(
                '${items.where((w) => w.active).length} کرێکاری چالاک'
                '${total.entries.map((e) => '  •  ${_shiftName(widget.shifts, e.key)}: ${AttendanceService.money(e.value)} د.').join()}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: 6),
            if (_error)
              attErrorView('نەتوانرا بار بکرێت', _load)
            else if (items == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (items.isEmpty)
              attEmptyView(Icons.groups_rounded, 'هیچ کرێکارێک نییە')
            else
              for (final w in items)
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  child: ListTile(
                    onTap: () => _edit(w),
                    title: Text(w.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          decoration: w.active ? null : TextDecoration.lineThrough,
                        )),
                    subtitle: Text([
                      for (final s in w.shifts) '${_shiftName(widget.shifts, s.shift)}: ${AttendanceService.money(s.salary)} د.',
                      if (w.phone.isNotEmpty) w.phone,
                    ].join('\n')),
                    trailing: PopupMenuButton<String>(
                      onSelected: (a) => switch (a) {
                        'edit' => _edit(w),
                        'deactivate' => _setActive(w, false),
                        'activate' => _setActive(w, true),
                        _ => null,
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('دەستکاری / مووچە')),
                        if (w.active)
                          const PopupMenuItem(value: 'deactivate', child: Text('لابردن'))
                        else
                          const PopupMenuItem(value: 'activate', child: Text('گەڕاندنەوە')),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ڕۆژانە
// ═══════════════════════════════════════════════════════════════════
class _DailyTab extends StatefulWidget {
  const _DailyTab({required this.teams, required this.shifts});

  final List<AttTeam> teams;
  final List<AttShift> shifts;

  @override
  State<_DailyTab> createState() => _DailyTabState();
}

class _DailyTabState extends State<_DailyTab> with AutomaticKeepAliveClientMixin {
  DateTime _date = DateTime.now();
  List<AttSubmission>? _subs;
  final Map<String, List<AttRosterEntry>> _absent = {};
  bool _error = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _isToday => AttendanceService.ymd(_date) == AttendanceService.ymd(DateTime.now());

  Future<void> _load() async {
    setState(() {
      _error = false;
      _subs = null;
      _absent.clear();
    });
    try {
      final subs = await AttendanceService.submissions(_date);
      final absent = <String, List<AttRosterEntry>>{};
      await Future.wait([
        for (final s in subs)
          AttendanceService.roster(s.team, s.shift, date: _date).then((r) {
            absent['${s.team}/${s.shift}'] = r.where((e) => e.present == false).toList();
          }),
      ]);
      if (!mounted) return;
      setState(() {
        _subs = subs;
        _absent.addAll(absent);
      });
    } catch (e) {
      debugPrint('⚠️ att daily: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _open(AttTeam t, AttShift s) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AttendanceScreen(team: t, shift: s.key, adminMode: true, date: _isToday ? null : _date),
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final subs = _subs;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(children: [
            IconButton(
              onPressed: () {
                setState(() => _date = _date.subtract(const Duration(days: 1)));
                _load();
              },
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(_isToday ? 'ئەمڕۆ ${AttendanceService.ymd(_date)}' : AttendanceService.ymd(_date)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2025),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) {
                    setState(() => _date = d);
                    _load();
                  }
                },
              ),
            ),
            IconButton(
              onPressed: _isToday
                  ? null
                  : () {
                      setState(() => _date = _date.add(const Duration(days: 1)));
                      _load();
                    },
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ]),
          const SizedBox(height: 8),
          if (_error)
            attErrorView('نەتوانرا بار بکرێت', _load)
          else if (subs == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else
            for (final t in widget.teams)
              for (final s in widget.shifts) _card(t, s, subs.where((x) => x.team == t.key && x.shift == s.key).firstOrNull),
        ],
      ),
    );
  }

  Widget _card(AttTeam t, AttShift s, AttSubmission? sub) {
    final absent = _absent['${t.key}/${s.key}'] ?? const [];
    final color = sub == null ? attOrange : attGreen;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withValues(alpha: 0.5))),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(t, s),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(sub == null ? Icons.hourglass_empty_rounded : Icons.check_circle_rounded, color: color),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('${t.name} — ${s.name}', style: const TextStyle(fontWeight: FontWeight.w900))),
                const Icon(Icons.edit_note_rounded),
              ]),
              const SizedBox(height: 4),
              if (sub == null)
                const Text('نەنێردراوە', style: TextStyle(color: attOrange, fontWeight: FontWeight.w700))
              else ...[
                Text('نێردرا ${sub.submittedAt == null ? '' : attTime(sub.submittedAt!)}'
                    '${sub.submittedBy.isEmpty ? '' : ' لەلایەن ${sub.submittedBy}'}'),
                Text('ئامادە: ${sub.totalCount - sub.absentCount}  •  غیاب: ${sub.absentCount}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                if (absent.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('غیابەکان: ${absent.map((e) => e.name).join('، ')}',
                        style: const TextStyle(color: attRed, fontWeight: FontWeight.w700)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ڕاپۆرتی مانگانە
// ═══════════════════════════════════════════════════════════════════
class _ReportTab extends StatefulWidget {
  const _ReportTab({required this.teams, required this.shifts});

  final List<AttTeam> teams;
  final List<AttShift> shifts;

  @override
  State<_ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<_ReportTab> with AutomaticKeepAliveClientMixin {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String? _team;
  List<AttReportRow>? _rows;
  List<AttAdjustment> _adj = const [];
  bool _error = false;
  bool _pdf = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = false;
      _rows = null;
    });
    try {
      final r = await Future.wait<Object>([
        AttendanceService.monthReport(_month),
        AttendanceService.adjustments(_month),
      ]);
      if (!mounted) return;
      setState(() {
        _rows = r[0] as List<AttReportRow>;
        _adj = r[1] as List<AttAdjustment>;
      });
    } catch (e) {
      debugPrint('⚠️ att report: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  void _shiftMonth(int d) {
    setState(() => _month = DateTime(_month.year, _month.month + d));
    _load();
  }

  Future<void> _deleteAdj(AttAdjustment a) async {
    try {
      await AttendanceService.deleteAdjustment(a.id);
      _load();
    } catch (e) {
      if (mounted) attSnack(context, 'نەسڕایەوە', ok: false);
    }
  }

  Future<void> _exportPdf(List<AttReportRow> rows) async {
    setState(() => _pdf = true);
    try {
      await AttendancePdfService.share(
        month: _month,
        rows: rows,
        teamName: (k) => _teamName(widget.teams, k),
        shiftName: (k) => _shiftName(widget.shifts, k),
        title: _team == null ? 'هەموو تیمەکان' : _teamName(widget.teams, _team!),
      );
    } catch (e) {
      debugPrint('⚠️ att pdf: $e');
      if (mounted) attSnack(context, 'PDF دروست نەکرا', ok: false);
    } finally {
      if (mounted) setState(() => _pdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rows = _rows?.where((r) => _team == null || r.team == _team).toList();
    final adj = _adj.where((a) => _team == null || rows?.any((r) => r.workerId == a.workerId) == true).toList();
    num sum(num Function(AttReportRow) f) => rows == null ? 0 : rows.fold<num>(0, (a, r) => a + f(r));
    final ym = '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(children: [
            IconButton(onPressed: () => _shiftMonth(-1), icon: const Icon(Icons.chevron_right_rounded)),
            Expanded(
                child: Center(child: Text('مانگی $ym', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)))),
            IconButton(onPressed: () => _shiftMonth(1), icon: const Icon(Icons.chevron_left_rounded)),
          ]),
          Wrap(spacing: 8, runSpacing: 6, children: [
            ChoiceChip(label: const Text('هەموو'), selected: _team == null, onSelected: (_) => setState(() => _team = null)),
            for (final t in widget.teams)
              ChoiceChip(label: Text(t.name), selected: _team == t.key, onSelected: (_) => setState(() => _team = t.key)),
          ]),
          const SizedBox(height: 8),
          if (_error)
            attErrorView('نەتوانرا بار بکرێت', _load)
          else if (rows == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else ...[
            Card(
              color: attGreen.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('کۆی مووچە: ${AttendanceService.money(sum((r) => r.salary))} د.'),
                  Text('لێبڕینی غیاب: ${AttendanceService.money(sum((r) => r.absenceDeduction))} د.'),
                  Text('لێبڕینەکانی تر: ${AttendanceService.money(sum((r) => r.deductions))} د.'),
                  Text('ئیزافی کار: ${AttendanceService.money(sum((r) => r.overtime))} د.'),
                  const Divider(),
                  Text('کۆی پارەی دەدرێت: ${AttendanceService.money(sum((r) => r.net))} د.',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
                  const SizedBox(height: 4),
                  const Text('مووچەی ڕۆژێک = مووچەی مانگانە ÷ ٣٠', style: TextStyle(fontSize: 11.5)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: attBlue),
              onPressed: rows.isEmpty || _pdf ? null : () => _exportPdf(rows),
              icon: _pdf
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('ڕاپۆرتی PDF'),
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty) attEmptyView(Icons.bar_chart_rounded, 'هیچ داتایەک بۆ ئەم مانگە نییە'),
            for (final r in rows)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 3),
                child: ListTile(
                  title: Text('${r.name}${r.active ? '' : ' (لابراو)'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(
                    '${_teamName(widget.teams, r.team)} • ${_shiftName(widget.shifts, r.shift)}\n'
                    'ئامادە ${r.daysPresent} ڕۆژ • غیاب ${r.daysAbsent} ڕۆژ (−${AttendanceService.money(r.absenceDeduction)})\n'
                    'مووچە ${AttendanceService.money(r.salary)}'
                    '${r.deductions > 0 ? ' • لێبڕین −${AttendanceService.money(r.deductions)}' : ''}'
                    '${r.overtime > 0 ? ' • ئیزافی +${AttendanceService.money(r.overtime)}' : ''}',
                  ),
                  isThreeLine: true,
                  trailing: Text(AttendanceService.money(r.net),
                      style: const TextStyle(fontWeight: FontWeight.w900, color: attGreen)),
                ),
              ),
            if (adj.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('لێبڕین و ئیزافییەکانی ئەم مانگە', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              for (final a in adj)
                ListTile(
                  dense: true,
                  leading: Icon(a.isOvertime ? Icons.add_circle_rounded : Icons.remove_circle_rounded,
                      color: a.isOvertime ? attGreen : attRed),
                  title: Text('${a.workerName} — ${a.isOvertime ? 'ئیزافی' : 'لێبڕین'} ${AttendanceService.money(a.amount)} د.'),
                  subtitle: Text('${AttendanceService.ymd(a.date)}'
                      '${a.shift == null ? '' : ' • ${_shiftName(widget.shifts, a.shift!)}'}'
                      '${a.note.isEmpty ? '' : ' • ${a.note}'}'
                      '${a.createdBy.isEmpty ? '' : ' • ${a.createdBy}'}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _deleteAdj(a),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ڕێکخستن: چاودێرەکان و کاتی ناردن
// ═══════════════════════════════════════════════════════════════════
class _SettingsTab extends StatefulWidget {
  const _SettingsTab({required this.teams, required this.shifts, required this.onChanged});

  final List<AttTeam> teams;
  final List<AttShift> shifts;
  final VoidCallback onChanged;

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  late final Map<String, TextEditingController> _teamName = {
    for (final t in widget.teams) t.key: TextEditingController(text: t.name),
  };
  late final Map<String, TextEditingController> _phone = {
    for (final t in widget.teams) t.key: TextEditingController(text: t.supervisorPhone),
  };
  late final Map<String, TextEditingController> _shiftName = {
    for (final s in widget.shifts) s.key: TextEditingController(text: s.name),
  };
  late final Map<String, TextEditingController> _deadline = {
    for (final s in widget.shifts) s.key: TextEditingController(text: s.deadline),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [..._teamName.values, ..._phone.values, ..._shiftName.values, ..._deadline.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final re = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    for (final s in widget.shifts) {
      final d = _deadline[s.key]!.text.trim();
      if (d.isNotEmpty && !re.hasMatch(d)) {
        attSnack(context, 'کاتی ${s.name} دەبێت وەک 05:30 بێت', ok: false);
        return;
      }
    }
    setState(() => _saving = true);
    try {
      for (final t in widget.teams) {
        await AttendanceService.saveTeam(
            AttTeam(key: t.key, name: _teamName[t.key]!.text, supervisorPhone: _phone[t.key]!.text));
      }
      for (final s in widget.shifts) {
        await AttendanceService.saveShift(s.key, _shiftName[s.key]!.text, _deadline[s.key]!.text);
      }
      if (mounted) attSnack(context, 'پاشەکەوت کرا ✅');
      widget.onChanged();
    } catch (e) {
      debugPrint('⚠️ att settings: $e');
      if (mounted) attSnack(context, 'پاشەکەوت نەکرا', ok: false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text('چاودێرەکان', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const Text(
          'چاودێر بە هەمان ژمارەی مۆبایل لە ئەپەکە دەچێتە ژوورەوە، پاشان لە پرۆفایل «غیاباتی کرێکاران» دەبینێت.',
          style: TextStyle(fontSize: 12.5),
        ),
        const SizedBox(height: 8),
        for (final t in widget.teams)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 5),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                TextField(
                  controller: _teamName[t.key],
                  decoration: const InputDecoration(labelText: 'ناوی تیم', isDense: true, border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _phone[t.key],
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'ژمارەی مۆبایلی چاودێر', isDense: true, border: OutlineInputBorder()),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 14),
        const Text('شەفتەکان', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const Text('دوایین کاتی ناردن بە کاتی عێراق (24 کاتژمێری). بەتاڵ = تا کۆتایی ڕۆژ.',
            style: TextStyle(fontSize: 12.5)),
        const SizedBox(height: 8),
        for (final s in widget.shifts)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 5),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _shiftName[s.key],
                    decoration: const InputDecoration(labelText: 'ناوی شەفت', isDense: true, border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _deadline[s.key],
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.datetime,
                    decoration: const InputDecoration(
                        labelText: 'دوایین کات', hintText: '05:30', isDense: true, border: OutlineInputBorder()),
                  ),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: attGreen, minimumSize: const Size.fromHeight(48)),
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_rounded),
          label: const Text('پاشەکەوتکردن'),
        ),
      ],
    );
  }
}
