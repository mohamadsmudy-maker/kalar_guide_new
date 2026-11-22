// lib/screens/attendance/attendance_screen.dart
//
// 🧹 غیاباتی ڕۆژانەی کرێکاران — شاشەی چاودێر.
//
// چاودێر تیم و شەفت هەڵدەبژێرێت، تەنها لەسەر ناوی ئەوانەی غیابن دەدات و
// دەینێرێت؛ هەموو ئەوانی تر «ئامادە» تۆمار دەکرێن. شەفتی بەیانیان دوای
// کاتی دیاریکراو (٥:٣٠) لە سێرڤەرەوە دادەخرێت. ئەدمین ([adminMode]) هەر
// ڕۆژێک و هەر کاتێک دەتوانێت ڕاستی بکاتەوە.
//
// ئەم شاشەیە ئامرازێکی ناوخۆیی ستافی شارەوانییە، بۆیە تەنها بە کوردییە.

import 'package:flutter/material.dart';

import '../../services/attendance_service.dart';
import 'attendance_requests_screen.dart';
import 'attendance_widgets.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, this.team, this.date, this.shift, this.adminMode = false});

  /// ئەگەر null بێت، تیمەکانی بەکارهێنەر بار دەکرێن
  final AttTeam? team;

  /// تەنها ئەدمین: ڕۆژێکی تر جگە لە ئەمڕۆ
  final DateTime? date;
  final String? shift;
  final bool adminMode;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  List<AttTeam>? _teams;
  List<AttShift> _shifts = const [];
  AttTeam? _team;
  String? _shift;

  List<AttRosterEntry>? _roster;
  AttStatus? _status;
  final Set<int> _absent = {};
  bool _dirty = false;
  bool _loading = false;
  bool _sending = false;
  String? _error;
  String _query = '';

  bool get _pastDay => widget.date != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() => _error = null);
    try {
      final teams = widget.team != null ? [widget.team!] : await AttendanceService.myTeams();
      final shifts = await AttendanceService.shifts();
      if (!mounted) return;
      setState(() {
        _teams = teams;
        _shifts = shifts;
        _team = teams.isEmpty ? null : teams.first;
        _shift = widget.shift ?? (shifts.isEmpty ? null : shifts.first.key);
      });
      await _load();
    } catch (e) {
      debugPrint('⚠️ attendance init: $e');
      if (mounted) setState(() => _error = 'نەتوانرا زانیارییەکان بار بکرێن');
    }
  }

  Future<void> _load() async {
    final team = _team, shift = _shift;
    if (team == null || shift == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        AttendanceService.roster(team.key, shift, date: widget.date),
        if (!_pastDay) AttendanceService.status(team.key, shift),
      ]);
      if (!mounted || team != _team || shift != _shift) return;
      final roster = results[0] as List<AttRosterEntry>;
      setState(() {
        _roster = roster;
        _status = _pastDay ? null : results[1] as AttStatus?;
        _absent
          ..clear()
          ..addAll(roster.where((r) => r.present == false).map((r) => r.workerId));
        _dirty = false;
      });
    } catch (e) {
      debugPrint('⚠️ attendance load: $e');
      if (mounted) setState(() => _error = 'نەتوانرا لیستەکە بار بکرێت');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _closed => !widget.adminMode && !_pastDay && _status != null && !_status!.open;

  void _toggle(AttRosterEntry w) {
    if (_closed) {
      attSnack(context, 'کاتی ناردن تەواو بووە؛ ناتوانیت بیگۆڕیت', ok: false);
      return;
    }
    setState(() {
      _absent.contains(w.workerId) ? _absent.remove(w.workerId) : _absent.add(w.workerId);
      _dirty = true;
    });
  }

  Future<void> _send() async {
    final team = _team, shift = _shift, roster = _roster;
    if (team == null || shift == null || roster == null || roster.isEmpty) return;
    final absentNames = roster.where((r) => _absent.contains(r.workerId)).map((r) => r.name).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('ناردنی غیابات'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${team.name} — ${_shiftName(shift)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                if (_pastDay) Text('بەرواری ${AttendanceService.ymd(widget.date!)}'),
                const SizedBox(height: 10),
                Text('ئامادە: ${roster.length - absentNames.length}   •   غیاب: ${absentNames.length}'),
                const SizedBox(height: 8),
                if (absentNames.isEmpty)
                  const Text('هیچ کەسێک غیاب نییە — هەمووان ئامادە تۆمار دەکرێن.')
                else
                  for (final n in absentNames)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        const Icon(Icons.close_rounded, color: attRed, size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(n)),
                      ]),
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('پاشگەزبوونەوە')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ناردن')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    setState(() => _sending = true);
    try {
      final r = await AttendanceService.submit(team.key, shift, _absent, date: widget.date);
      if (!mounted) return;
      attSnack(context, AttendanceService.message(r), ok: r == 'ok');
      if (r == 'ok' || r == 'closed') await _load();
    } catch (e) {
      debugPrint('⚠️ attendance submit: $e');
      if (mounted) attSnack(context, 'نەنێردرا — پەیوەندی ئینتەرنێت بپشکنە', ok: false);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _shiftName(String key) => _shifts.firstWhere((s) => s.key == key, orElse: () => AttShift(key: key, name: key)).name;

  Future<void> _workerMenu(AttRosterEntry w, String action) async {
    final team = _team;
    if (team == null) return;
    switch (action) {
      case 'overtime':
      case 'deduction':
        final saved = await showAdjustmentDialog(
          context,
          workerId: w.workerId,
          workerName: w.name,
          kind: action,
          shifts: _shifts,
          shift: _shift,
        );
        if (saved == true && mounted) attSnack(context, 'تۆمار کرا ✅');
      case 'remove':
        final reason = await promptText(context,
            title: 'داوای لابردنی ${w.name}', hint: 'هۆکار (بۆ نموونە: وازی هێناوە)', action: 'ناردنی داواکاری');
        if (reason == null) return;
        try {
          final r = await AttendanceService.requestRemove(w.workerId, reason: reason);
          if (mounted) {
            attSnack(context, r == 'ok' ? 'داواکاری نێردرا بۆ ئەدمین' : AttendanceService.message(r), ok: r == 'ok');
          }
        } catch (e) {
          if (mounted) attSnack(context, 'هەڵەیەک ڕوویدا', ok: false);
        }
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('نەنێردراوە'),
          content: const Text('گۆڕانکارییەکانت نەنێردراون. دەتەوێت بەبێ ناردن بڕۆیت؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('مانەوە')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ڕۆیشتن')),
          ],
        ),
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final teams = _teams;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: attGreen,
            foregroundColor: Colors.white,
            centerTitle: true,
            title: Text(_pastDay ? 'غیاباتی ${AttendanceService.ymd(widget.date!)}' : 'غیاباتی کرێکاران',
                style: const TextStyle(fontWeight: FontWeight.w900)),
            actions: [
              if (!widget.adminMode && _team != null)
                IconButton(
                  tooltip: 'داواکارییەکان',
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => AttendanceRequestsScreen(team: _team!, shifts: _shifts),
                  )),
                ),
              IconButton(tooltip: 'نوێکردنەوە', onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded)),
            ],
          ),
          body: teams == null
              ? (_error != null ? attErrorView(_error!, _init) : const Center(child: CircularProgressIndicator()))
              : teams.isEmpty
                  ? attEmptyView(Icons.lock_outline_rounded,
                      'تۆ وەک چاودێری هیچ تیمێک دانەنراویت.\nبا ئەدمین ژمارە مۆبایلەکەت بۆ تیمەکەت دابنێت.')
                  : _body(teams),
          bottomNavigationBar: _bottomBar(),
        ),
      ),
    );
  }

  Widget _body(List<AttTeam> teams) {
    final roster = _roster;
    final q = _query.trim();
    final shown = roster?.where((r) => q.isEmpty || r.name.contains(q)).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          if (teams.length > 1)
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final t in teams)
                ChoiceChip(
                  label: Text(t.name),
                  selected: _team?.key == t.key,
                  onSelected: (_) async {
                    if (_team?.key == t.key || !await _confirmLeave()) return;
                    setState(() {
                      _team = t;
                      _roster = null;
                    });
                    _load();
                  },
                ),
            ])
          else
            Text(_team?.name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          if (_shifts.length > 1)
            SegmentedButton<String>(
              segments: [
                for (final s in _shifts)
                  ButtonSegment(
                    value: s.key,
                    label: Text(s.name),
                    icon: Icon(s.key == 'morning' ? Icons.wb_twilight_rounded : Icons.nights_stay_rounded),
                  ),
              ],
              selected: {if (_shift != null) _shift!},
              onSelectionChanged: (s) async {
                if (!await _confirmLeave()) return;
                setState(() {
                  _shift = s.first;
                  _roster = null;
                });
                _load();
              },
            ),
          const SizedBox(height: 10),
          if (_status != null) _statusCard(_status!),
          if (_error != null) attErrorView(_error!, _load),
          if (roster == null && _error == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (roster != null && roster.isEmpty)
            attEmptyView(Icons.groups_rounded, 'هیچ کرێکارێک لەم شەفتەدا نییە.\nلە دوگمەی سەرەوە داوای زیادکردن بنێرە.')
          else if (roster != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'گەڕان بە ناو',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text('تەنها لەسەر ناوی ئەوانە بدە کە غیابن. ئەوانی تر ئامادە تۆمار دەکرێن.',
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
            const SizedBox(height: 6),
            for (final w in shown!) _workerTile(w),
          ],
        ],
      ),
    );
  }

  Widget _statusCard(AttStatus s) {
    final color = !s.open ? attRed : (s.submitted ? attGreen : attOrange);
    final lines = <String>[
      'ئەمڕۆ ${AttendanceService.ymd(s.date)}  •  کاتی ئێستا ${s.now}',
      if (s.deadline.isNotEmpty) 'دوایین کاتی ناردن: ${s.deadline}',
      if (s.submitted)
        'نێردرا لە ${attTime(s.submittedAt!)} — ${s.absentCount} غیاب لە ${s.totalCount}'
      else
        'هێشتا نەنێردراوە',
      if (!s.open) widget.adminMode ? 'کات تەواو بووە (ئەدمین دەتوانێت بیگۆڕێت)' : 'کاتی ناردن تەواو بووە',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(!s.open ? Icons.lock_clock_rounded : (s.submitted ? Icons.check_circle_rounded : Icons.schedule_rounded),
            color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final l in lines) Text(l, style: const TextStyle(fontWeight: FontWeight.w600))],
          ),
        ),
      ]),
    );
  }

  Widget _workerTile(AttRosterEntry w) {
    final absent = _absent.contains(w.workerId);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: absent ? attRed.withValues(alpha: 0.12) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: absent ? attRed : Colors.transparent, width: 1.4),
      ),
      child: ListTile(
        onTap: () => _toggle(w),
        leading: Icon(absent ? Icons.cancel_rounded : Icons.check_circle_outline_rounded,
            color: absent ? attRed : attGreen, size: 30),
        title: Text(w.name,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              decoration: absent ? TextDecoration.lineThrough : null,
            )),
        subtitle: Text(absent ? 'غیاب' : 'ئامادە',
            style: TextStyle(color: absent ? attRed : attGreen, fontWeight: FontWeight.w700)),
        trailing: PopupMenuButton<String>(
          onSelected: (a) => _workerMenu(w, a),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'overtime', child: Text('ئیزافی کار')),
            PopupMenuItem(value: 'deduction', child: Text('لێبڕین')),
            PopupMenuItem(value: 'remove', child: Text('داوای لابردن')),
          ],
        ),
      ),
    );
  }

  Widget? _bottomBar() {
    final roster = _roster;
    if (roster == null || roster.isEmpty || _team == null) return null;
    final closed = _closed;
    final submitted = _pastDay ? roster.any((r) => r.present != null) : (_status?.submitted ?? false);
    final label = closed
        ? 'کاتی ناردن تەواو بووە'
        : '${submitted ? 'ناردنەوە' : 'ناردن'}  •  ${_absent.length} غیاب لە ${roster.length}';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: SizedBox(
          height: 52,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: closed ? Colors.grey : attGreen),
            onPressed: closed || _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Icon(closed ? Icons.lock_rounded : Icons.send_rounded),
            label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }
}
