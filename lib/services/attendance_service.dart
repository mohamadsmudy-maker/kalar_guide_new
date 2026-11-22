// lib/services/attendance_service.dart
//
// 🧹 غیاباتی کرێکارانی خۆڵ و خاشاک (مایگرەیشنی ٣٦: 20261212_worker_attendance.sql)
//
// چاودێر: لیستی کرێکارانی تیمی خۆی دەبینێت، غیابەکان نیشانە دەکات و دەینێرێت.
// ئەدمین: پەسەندکردنی داواکاری، مووچە، لێبڕین/ئیزافی و ڕاپۆرتی مانگانە.
import 'package:supabase_flutter/supabase_flutter.dart';

/// تیمێک (سەر جادە، ناوبازاڕ، سەیارەی کابیسە)
class AttTeam {
  const AttTeam({required this.key, required this.name, this.supervisorPhone = '', this.sort = 0});

  final String key;
  final String name;
  final String supervisorPhone;
  final int sort;

  factory AttTeam.fromMap(Map<String, dynamic> m) => AttTeam(
        key: '${m['key']}',
        name: '${m['name'] ?? m['key']}',
        supervisorPhone: '${m['supervisor_phone'] ?? ''}',
        sort: (m['sort'] as num?)?.toInt() ?? 0,
      );
}

/// شەفت. [deadline] دوایین کاتی ناردنە بە کاتی عێراق ("05:30")، یان بەتاڵ.
class AttShift {
  const AttShift({required this.key, required this.name, this.deadline = '', this.sort = 0});

  final String key;
  final String name;
  final String deadline;
  final int sort;

  factory AttShift.fromMap(Map<String, dynamic> m) => AttShift(
        key: '${m['key']}',
        name: '${m['name'] ?? m['key']}',
        deadline: AttendanceService.hhmm(m['deadline']),
        sort: (m['sort'] as num?)?.toInt() ?? 0,
      );
}

/// کرێکارێک لە لیستی ئەمڕۆ. [present] null = هێشتا نەنێردراوە.
class AttRosterEntry {
  const AttRosterEntry({required this.workerId, required this.name, this.phone = '', this.present});

  final int workerId;
  final String name;
  final String phone;
  final bool? present;

  factory AttRosterEntry.fromMap(Map<String, dynamic> m) => AttRosterEntry(
        workerId: (m['worker_id'] as num).toInt(),
        name: '${m['name'] ?? ''}',
        phone: '${m['phone'] ?? ''}',
        present: m['present'] as bool?,
      );
}

/// دۆخی ناردنی ئەمڕۆ بەپێی کاتی سێرڤەر
class AttStatus {
  const AttStatus({
    required this.date,
    this.now = '',
    this.deadline = '',
    this.open = true,
    this.submittedAt,
    this.absentCount = 0,
    this.totalCount = 0,
  });

  final DateTime date;
  final String now;
  final String deadline;
  final bool open;
  final DateTime? submittedAt;
  final int absentCount;
  final int totalCount;

  bool get submitted => submittedAt != null;

  factory AttStatus.fromMap(Map<String, dynamic> m) => AttStatus(
        date: DateTime.tryParse('${m['date']}') ?? DateTime.now(),
        now: '${m['now'] ?? ''}',
        deadline: '${m['deadline'] ?? ''}',
        open: m['open'] != false,
        submittedAt: DateTime.tryParse('${m['submitted_at'] ?? ''}')?.toLocal(),
        absentCount: (m['absent_count'] as num?)?.toInt() ?? 0,
        totalCount: (m['total_count'] as num?)?.toInt() ?? 0,
      );
}

/// شەفت و مووچەی مانگانەی کرێکارێک
class AttShiftSalary {
  const AttShiftSalary(this.shift, this.salary);

  final String shift;
  final num salary;

  Map<String, dynamic> toJson() => {'shift': shift, 'salary': salary};
}

/// کرێکار بە شەفت و مووچەکانییەوە (بۆ ئەدمین)
class AttWorker {
  const AttWorker({
    required this.id,
    required this.team,
    required this.name,
    this.phone = '',
    this.note = '',
    this.active = true,
    this.shifts = const [],
  });

  final int id;
  final String team;
  final String name;
  final String phone;
  final String note;
  final bool active;
  final List<AttShiftSalary> shifts;

  factory AttWorker.fromMap(Map<String, dynamic> m) => AttWorker(
        id: (m['id'] as num).toInt(),
        team: '${m['team']}',
        name: '${m['name'] ?? ''}',
        phone: '${m['phone'] ?? ''}',
        note: '${m['note'] ?? ''}',
        active: m['active'] != false,
        shifts: [
          for (final s in (m['att_worker_shifts'] as List? ?? const []))
            AttShiftSalary('${(s as Map)['shift']}', (s['monthly_salary'] as num?) ?? 0),
        ],
      );
}

/// داواکاری زیادکردن یان لابردنی کرێکار
class AttRequest {
  const AttRequest({
    required this.id,
    required this.team,
    required this.kind,
    this.workerId,
    this.name = '',
    this.workerName = '',
    this.phone = '',
    this.shifts = const [],
    this.reason = '',
    this.status = 'pending',
    this.requestedByName = '',
    this.createdAt,
    this.reviewNote = '',
  });

  final int id;
  final String team;

  /// `add` یان `remove`
  final String kind;
  final int? workerId;
  final String name;

  /// ناوی کرێکار بۆ داواکاری لابردن
  final String workerName;
  final String phone;
  final List<AttShiftSalary> shifts;
  final String reason;

  /// `pending` | `approved` | `rejected`
  final String status;
  final String requestedByName;
  final DateTime? createdAt;
  final String reviewNote;

  bool get isAdd => kind == 'add';
  String get displayName => isAdd ? name : (workerName.isNotEmpty ? workerName : name);

  factory AttRequest.fromMap(Map<String, dynamic> m) {
    final w = m['att_workers'];
    return AttRequest(
      id: (m['id'] as num).toInt(),
      team: '${m['team']}',
      kind: '${m['kind']}',
      workerId: (m['worker_id'] as num?)?.toInt(),
      name: '${m['name'] ?? ''}',
      workerName: w is Map ? '${w['name'] ?? ''}' : '',
      phone: '${m['phone'] ?? ''}',
      shifts: [
        for (final s in (m['shifts'] as List? ?? const []))
          AttShiftSalary('${(s as Map)['shift']}', (s['salary'] as num?) ?? 0),
      ],
      reason: '${m['reason'] ?? ''}',
      status: '${m['status'] ?? 'pending'}',
      requestedByName: '${m['requested_by_name'] ?? m['requested_by'] ?? ''}',
      createdAt: DateTime.tryParse('${m['created_at'] ?? ''}')?.toLocal(),
      reviewNote: '${m['review_note'] ?? ''}',
    );
  }
}

/// لێبڕین یان ئیزافی کار
class AttAdjustment {
  const AttAdjustment({
    required this.id,
    required this.workerId,
    required this.kind,
    required this.amount,
    required this.date,
    this.shift,
    this.note = '',
    this.workerName = '',
    this.createdBy = '',
  });

  final int id;
  final int workerId;

  /// `deduction` یان `overtime`
  final String kind;
  final num amount;
  final DateTime date;
  final String? shift;
  final String note;
  final String workerName;
  final String createdBy;

  bool get isOvertime => kind == 'overtime';

  factory AttAdjustment.fromMap(Map<String, dynamic> m) {
    final w = m['att_workers'];
    return AttAdjustment(
      id: (m['id'] as num).toInt(),
      workerId: (m['worker_id'] as num).toInt(),
      kind: '${m['kind']}',
      amount: (m['amount'] as num?) ?? 0,
      date: DateTime.tryParse('${m['work_date']}') ?? DateTime.now(),
      shift: m['shift'] as String?,
      note: '${m['note'] ?? ''}',
      workerName: w is Map ? '${w['name'] ?? ''}' : '',
      createdBy: '${m['created_by'] ?? ''}',
    );
  }
}

/// ڕیزێکی ڕاپۆرتی مانگانە (کرێکار × شەفت)
class AttReportRow {
  const AttReportRow({
    required this.workerId,
    required this.name,
    required this.team,
    required this.shift,
    this.active = true,
    this.salary = 0,
    this.daysPresent = 0,
    this.daysAbsent = 0,
    this.absenceDeduction = 0,
    this.deductions = 0,
    this.overtime = 0,
    this.net = 0,
  });

  final int workerId;
  final String name;
  final String team;
  final String shift;
  final bool active;
  final num salary;
  final int daysPresent;
  final int daysAbsent;
  final num absenceDeduction;
  final num deductions;
  final num overtime;
  final num net;

  factory AttReportRow.fromMap(Map<String, dynamic> m) => AttReportRow(
        workerId: (m['worker_id'] as num).toInt(),
        name: '${m['name'] ?? ''}',
        team: '${m['team']}',
        shift: '${m['shift']}',
        active: m['active'] != false,
        salary: (m['monthly_salary'] as num?) ?? 0,
        daysPresent: (m['days_present'] as num?)?.toInt() ?? 0,
        daysAbsent: (m['days_absent'] as num?)?.toInt() ?? 0,
        absenceDeduction: (m['absence_deduction'] as num?) ?? 0,
        deductions: (m['deductions'] as num?) ?? 0,
        overtime: (m['overtime'] as num?) ?? 0,
        net: (m['net'] as num?) ?? 0,
      );
}

/// ناردنی تیمێک بۆ ڕۆژێک (بۆ پشکنینی ئەدمین)
class AttSubmission {
  const AttSubmission({
    required this.team,
    required this.shift,
    required this.date,
    this.submittedAt,
    this.submittedBy = '',
    this.absentCount = 0,
    this.totalCount = 0,
  });

  final String team;
  final String shift;
  final DateTime date;
  final DateTime? submittedAt;
  final String submittedBy;
  final int absentCount;
  final int totalCount;

  factory AttSubmission.fromMap(Map<String, dynamic> m) => AttSubmission(
        team: '${m['team']}',
        shift: '${m['shift']}',
        date: DateTime.tryParse('${m['work_date']}') ?? DateTime.now(),
        submittedAt: DateTime.tryParse('${m['submitted_at'] ?? ''}')?.toLocal(),
        submittedBy: '${m['submitted_by'] ?? ''}',
        absentCount: (m['absent_count'] as num?)?.toInt() ?? 0,
        totalCount: (m['total_count'] as num?)?.toInt() ?? 0,
      );
}

class AttendanceService {
  AttendanceService._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// "05:30:00" → "05:30"
  static String hhmm(Object? v) {
    final s = '${v ?? ''}';
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  /// بەروار بە شێوەی yyyy-MM-dd
  static String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 1250000 → "1,250,000"
  static String money(num v) {
    final s = v.round().abs().toString();
    final b = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  /// پەیامی کوردی بۆ ئەنجامی RPC
  static String message(String code) => switch (code) {
        'ok' => 'نێردرا ✅',
        'forbidden' => 'دەسەڵاتت نییە',
        'closed' => 'کاتی ناردن تەواو بووە',
        'invalid' => 'زانیارییەکان تەواو نین',
        'empty' => 'هیچ کرێکارێک لەم شەفتەدا نییە',
        'duplicate' => 'پێشتر داواکاری بۆ ئەم کرێکارە نێردراوە',
        'not_found' => 'نەدۆزرایەوە',
        'already' => 'پێشتر بڕیاری لەسەر دراوە',
        _ => 'هەڵەیەک ڕوویدا',
      };

  // ── چاودێر ───────────────────────────────────────────────────────

  /// ئەو تیمانەی بەکارهێنەر چاودێرییان دەکات (ئەدمین: هەموو)
  static Future<List<AttTeam>> myTeams() async {
    try {
      final rows = await _db.rpc('app_att_my_teams') as List;
      return [for (final r in rows) AttTeam.fromMap(Map<String, dynamic>.from(r as Map))];
    } catch (_) {
      return const [];
    }
  }

  static Future<List<AttShift>> shifts() async {
    final rows = await _db.from('att_shifts').select().order('sort') as List;
    return [for (final r in rows) AttShift.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  static Future<List<AttRosterEntry>> roster(String team, String shift, {DateTime? date}) async {
    final rows = await _db.rpc('app_att_roster', params: {
      'p_team': team,
      'p_shift': shift,
      'p_date': date == null ? null : ymd(date),
    }) as List;
    return [for (final r in rows) AttRosterEntry.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  static Future<AttStatus?> status(String team, String shift) async {
    final r = await _db.rpc('app_att_status', params: {'p_team': team, 'p_shift': shift});
    return r is Map ? AttStatus.fromMap(Map<String, dynamic>.from(r)) : null;
  }

  /// → 'ok' | 'forbidden' | 'closed' | 'invalid' | 'empty'
  static Future<String> submit(String team, String shift, Iterable<int> absent, {DateTime? date}) async {
    final r = await _db.rpc('app_att_submit', params: {
      'p_team': team,
      'p_shift': shift,
      'p_absent': absent.toList(),
      'p_date': date == null ? null : ymd(date),
    });
    return '$r';
  }

  static Future<String> requestAdd(String team, String name, String phone, List<AttShiftSalary> shifts,
      {String reason = ''}) async {
    final r = await _db.rpc('app_att_request_add', params: {
      'p_team': team,
      'p_name': name.trim(),
      'p_phone': phone.trim(),
      'p_shifts': [for (final s in shifts) s.toJson()],
      'p_reason': reason.trim(),
    });
    return '$r';
  }

  static Future<String> requestRemove(int workerId, {String reason = ''}) async {
    final r = await _db.rpc('app_att_request_remove', params: {'p_worker_id': workerId, 'p_reason': reason.trim()});
    return '$r';
  }

  /// داواکارییەکان (چاودێر: هی تیمەکانی خۆی؛ ئەدمین: هەموو)
  static Future<List<AttRequest>> requests({bool pendingOnly = false, String? team}) async {
    var q = _db.from('att_requests').select('*, att_workers(name)');
    if (pendingOnly) q = q.eq('status', 'pending');
    if (team != null) q = q.eq('team', team);
    final rows = await q.order('created_at', ascending: false).limit(200) as List;
    return [for (final r in rows) AttRequest.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  static Future<void> addAdjustment({
    required int workerId,
    required String kind,
    required num amount,
    required DateTime date,
    String? shift,
    String note = '',
  }) async {
    await _db.from('att_adjustments').insert({
      'worker_id': workerId,
      'kind': kind,
      'amount': amount,
      'work_date': ymd(date),
      'shift': shift,
      'note': note.trim().isEmpty ? null : note.trim(),
      'created_by': await _myPhone(),
    });
  }

  static Future<String?> _myPhone() async {
    try {
      final r = await _db.rpc('app_current_user') as List;
      return r.isEmpty ? null : (r.first as Map)['phone'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<List<AttAdjustment>> adjustments(DateTime month, {String? team}) async {
    final from = DateTime(month.year, month.month);
    final to = DateTime(month.year, month.month + 1);
    final sel = team == null ? '*, att_workers(name, team)' : '*, att_workers!inner(name, team)';
    var q = _db.from('att_adjustments').select(sel).gte('work_date', ymd(from)).lt('work_date', ymd(to));
    if (team != null) q = q.eq('att_workers.team', team);
    final rows = await q.order('work_date', ascending: false) as List;
    return [for (final r in rows) AttAdjustment.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  // ── ئەدمین ───────────────────────────────────────────────────────

  static Future<int> pendingCount() async {
    try {
      final rows = await _db.from('att_requests').select('id').eq('status', 'pending') as List;
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  static Future<String> review(int id, bool approve, {String note = '', List<AttShiftSalary>? shifts}) async {
    final r = await _db.rpc('app_att_review', params: {
      'p_id': id,
      'p_approve': approve,
      'p_note': note.trim(),
      'p_shifts': shifts == null ? null : [for (final s in shifts) s.toJson()],
    });
    return '$r';
  }

  static Future<List<AttTeam>> teams() async {
    final rows = await _db.from('att_teams').select().order('sort') as List;
    return [for (final r in rows) AttTeam.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  static Future<void> saveTeam(AttTeam t) => _db.from('att_teams').update({
        'name': t.name.trim(),
        'supervisor_phone': t.supervisorPhone.trim().isEmpty ? null : t.supervisorPhone.trim(),
      }).eq('key', t.key);

  /// [deadline] "05:30" یان بەتاڵ (بێ سنوور)
  static Future<void> saveShift(String key, String name, String deadline) =>
      _db.from('att_shifts').update({'name': name.trim(), 'deadline': deadline.trim().isEmpty ? null : deadline.trim()}).eq('key', key);

  static Future<List<AttWorker>> workers({String? team, bool includeInactive = false}) async {
    var q = _db.from('att_workers').select('*, att_worker_shifts(shift, monthly_salary)');
    if (team != null) q = q.eq('team', team);
    if (!includeInactive) q = q.eq('active', true);
    final rows = await q.order('name') as List;
    return [for (final r in rows) AttWorker.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  /// زیادکردن یان دەستکاریی ڕاستەوخۆی ئەدمین
  static Future<void> saveWorker({
    int? id,
    required String team,
    required String name,
    String phone = '',
    String note = '',
    required List<AttShiftSalary> shifts,
  }) async {
    final row = {
      'team': team,
      'name': name.trim(),
      'phone': phone.trim().isEmpty ? null : phone.trim(),
      'note': note.trim().isEmpty ? null : note.trim(),
    };
    final int wid;
    if (id == null) {
      final r = await _db.from('att_workers').insert(row).select('id').single();
      wid = (r['id'] as num).toInt();
    } else {
      await _db.from('att_workers').update(row).eq('id', id);
      wid = id;
    }
    final keep = shifts.map((s) => s.shift).toList();
    var del = _db.from('att_worker_shifts').delete().eq('worker_id', wid);
    if (keep.isNotEmpty) del = del.not('shift', 'in', '(${keep.join(',')})');
    await del;
    if (shifts.isNotEmpty) {
      await _db.from('att_worker_shifts').upsert([
        for (final s in shifts) {'worker_id': wid, 'shift': s.shift, 'monthly_salary': s.salary},
      ]);
    }
  }

  static Future<void> setWorkerActive(int id, bool active) => _db.from('att_workers').update({
        'active': active,
        'removed_at': active ? null : DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);

  static Future<List<AttSubmission>> submissions(DateTime date) async {
    final rows = await _db.from('att_submissions').select().eq('work_date', ymd(date)) as List;
    return [for (final r in rows) AttSubmission.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  static Future<void> deleteAdjustment(int id) => _db.from('att_adjustments').delete().eq('id', id);

  static Future<List<AttReportRow>> monthReport(DateTime month) async {
    final rows = await _db.rpc('app_att_month_report', params: {'p_month': ymd(DateTime(month.year, month.month))}) as List;
    return [for (final r in rows) AttReportRow.fromMap(Map<String, dynamic>.from(r as Map))];
  }
}
