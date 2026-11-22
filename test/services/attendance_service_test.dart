// test/services/attendance_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/services/attendance_service.dart';

void main() {
  test('money groups thousands', () {
    expect(AttendanceService.money(0), '0');
    expect(AttendanceService.money(350000), '350,000');
    expect(AttendanceService.money(1250000), '1,250,000');
    expect(AttendanceService.money(-10000), '-10,000');
  });

  test('hhmm trims seconds', () {
    expect(AttendanceService.hhmm('05:30:00'), '05:30');
    expect(AttendanceService.hhmm(null), '');
  });

  test('ymd pads', () => expect(AttendanceService.ymd(DateTime(2026, 3, 7)), '2026-03-07'));

  test('worker with two shifts and two salaries', () {
    final w = AttWorker.fromMap({
      'id': 4,
      'team': 'street',
      'name': 'ئەحمەد',
      'active': true,
      'att_worker_shifts': [
        {'shift': 'morning', 'monthly_salary': 300000},
        {'shift': 'evening', 'monthly_salary': 150000},
      ],
    });
    expect(w.shifts.length, 2);
    expect(w.shifts.last.salary, 150000);
  });

  test('status from server', () {
    final s = AttStatus.fromMap({
      'date': '2026-11-22',
      'now': '05:41',
      'deadline': '05:30',
      'open': false,
      'submitted_at': '2026-11-22T02:10:00+00:00',
      'absent_count': 3,
      'total_count': 40,
    });
    expect(s.open, isFalse);
    expect(s.submitted, isTrue);
    expect(s.absentCount, 3);
  });

  test('remove request shows the worker name', () {
    final r = AttRequest.fromMap({
      'id': 1,
      'team': 'market',
      'kind': 'remove',
      'worker_id': 9,
      'att_workers': {'name': 'سەلام'},
      'status': 'pending',
    });
    expect(r.isAdd, isFalse);
    expect(r.displayName, 'سەلام');
  });

  test('every RPC result has a Kurdish message', () {
    for (final c in ['ok', 'forbidden', 'closed', 'invalid', 'empty', 'duplicate', 'not_found', 'already']) {
      expect(AttendanceService.message(c), isNot('هەڵەیەک ڕوویدا'));
    }
  });
}
