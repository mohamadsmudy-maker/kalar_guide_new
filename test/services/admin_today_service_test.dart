import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/services/admin_today_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 23, 12);

  TodayTask task(TodaySnapshot s, TodayTaskId id, {Set<String> off = const {}, DateTime? at}) =>
      buildTodayTasks(s, feature: (k) => !off.contains(k), now: at ?? now).firstWhere((t) => t.id == id);

  Map<String, dynamic> row({String sub = 'چێشتخانەکان', Object? phone, Object? hours, int id = 1, String cat = ''}) =>
      {'id': id, 'name': 'ناو$id', 'category': cat, 'sub_category': sub, 'phone': phone, 'opening_hours': hours};

  const appHours = {
    'is24h': false,
    'days': {
      'sat': {'open': '08:00', 'close': '21:00'}
    },
  };

  group('دەرمانخانەی ئێشکگر', () {
    test('ئەمشەو بەتاڵە → پێویستە، بەیانی بەتاڵە → بەم زووانە، هەمووی پڕە → تەواو', () {
      expect(task(const TodaySnapshot(dutyNights: {}), TodayTaskId.pharmacy).state, TodayTaskState.due);
      final soon = task(const TodaySnapshot(dutyNights: {'2026-12-23', '2026-12-25'}), TodayTaskId.pharmacy);
      expect(soon.state, TodayTaskState.soon);
      expect(soon.detail, contains('٢٤/١٢'));
      expect(
          task(const TodaySnapshot(dutyNights: {'2026-12-23', '2026-12-24', '2026-12-25'}), TodayTaskId.pharmacy)
              .state,
          TodayTaskState.done);
    });

    test('پێش کاتژمێر ٨ی بەیانی هێشتا شەوی دوێنێیە', () {
      final t = task(const TodaySnapshot(dutyNights: {'2026-12-22'}), TodayTaskId.pharmacy,
          at: DateTime(2026, 12, 23, 3));
      expect(t.state, TodayTaskState.soon);
    });

    test('بەشەکە کوژاوەتەوە → نە پێویستە و نە تەواو', () {
      expect(task(const TodaySnapshot(dutyNights: {}), TodayTaskId.pharmacy, off: {'pharmacy_duty'}).state,
          TodayTaskState.off);
    });
  });

  test('نرخ: نوێ، کۆن، بێ کات، بێ نرخ، و نەهاتوو', () {
    TodayTask fuel(PriceFreshness? p) => task(TodaySnapshot(fuel: p), TodayTaskId.fuel);
    expect(fuel((at: now.subtract(const Duration(hours: 3)), exists: true)).state, TodayTaskState.done);
    final old = fuel((at: now.subtract(const Duration(days: 29)), exists: true));
    expect(old.state, TodayTaskState.due);
    expect(old.detail, '٢٩ ڕۆژە نوێ نەکراوەتەوە');
    expect(fuel((at: null, exists: true)).detail, contains('مانگ'));
    expect(fuel((at: null, exists: false)).detail, 'هیچ نرخێک تۆمار نەکراوە');
    expect(fuel(null).state, TodayTaskState.unknown);
  });

  test('سکاڵا و هەواڵ', () {
    expect(task(const TodaySnapshot(oldComplaints: 6), TodayTaskId.complaints).detail, startsWith('٦'));
    expect(task(const TodaySnapshot(oldComplaints: 0), TodayTaskId.complaints).state, TodayTaskState.done);
    TodayTask news(DateTime? at) => task(TodaySnapshot(newsLoaded: true, lastNews: at), TodayTaskId.news);
    expect(news(now.subtract(const Duration(days: 2))).state, TodayTaskState.done);
    expect(news(now.subtract(const Duration(days: 21))).state, TodayTaskState.due);
    expect(news(null).state, TodayTaskState.due);
    expect(task(const TodaySnapshot(), TodayTaskId.news).state, TodayTaskState.unknown);
  });

  group('شوێنەکان', () {
    test('مزگەوت، پارک و ATM ناژمێردرێن، بەڵام بانک بەڵێ', () {
      for (final s in ['مزگەوت', 'قەبرستان', 'پارک', 'شوێنەگشتیەکان', 'ئامێری پارەوەرگرتن(ATM)']) {
        expect(IncompletePlace.of(row(sub: s)), isNull, reason: s);
      }
      expect(IncompletePlace.of(row(sub: 'بانک')), isNotNull);
      // بەشەکە «پارک»ـی تێدایە، بەڵام ژێربەشەکە یاریگایە
      expect(IncompletePlace.of(row(sub: 'یاریگا', cat: 'پارک و شوێنەگشتیەکان')), isNotNull);
    });

    test('کاتی بنەڕەتیی داتابەیس وەک کاتی ڕاستەقینە ناژمێردرێت', () {
      const dbDefault = {
        'friday': {'open': '08:00', 'close': '20:00', 'closed': false}
      };
      final p = IncompletePlace.of(row(phone: '0750', hours: dbDefault))!;
      expect((p.noPhone, p.noHours), (false, true));
      expect(IncompletePlace.of(row(phone: '0750', hours: appHours)), isNull);
    });

    test('تەندروستی و چێشتخانە پێش قوتابخانە', () {
      final list = IncompletePlace.from([
        row(id: 1, sub: 'قوتابخانە', cat: 'پەروەردە'),
        row(id: 2, sub: 'چێشتخانەکان'),
        row(id: 3, sub: 'نەخۆشخانە', cat: 'تەندروستی'),
      ]);
      expect([for (final p in list) p.id], [3, 2, 1]);
    });

    test('ئامانجی ڕۆژ: دوای ٥ شوێن تەواوە، هەرچەندە لیستەکە ماوە', () {
      final places = [IncompletePlace.of(row())!];
      expect(task(TodaySnapshot(places: places, placesDoneToday: 4), TodayTaskId.places).state, TodayTaskState.due);
      expect(task(TodaySnapshot(places: places, placesDoneToday: 5), TodayTaskId.places).state, TodayTaskState.done);
      expect(task(const TodaySnapshot(places: []), TodayTaskId.places).state, TodayTaskState.done);
    });

    test('ژمێرەری ڕۆژانە بەیانی دەست پێدەکاتەوە', () async {
      SharedPreferences.setMockInitialValues({});
      await AdminToday.markPlaceDone(now);
      await AdminToday.markPlaceDone(now);
      expect(await AdminToday.placesDoneToday(now), 2);
      expect(await AdminToday.placesDoneToday(now.add(const Duration(days: 1))), 0);
    });
  });

  test('normalizePhone', () {
    expect(normalizePhone('٠٧٥٠ ١٢٣ ٤٥٦٧'), '07501234567');
    expect(normalizePhone('۰۷۵۰-123-4567'), '07501234567');
    expect(normalizePhone('+964 (750) 123 4567'), '+9647501234567');
    expect(normalizePhone('115'), '115');
    expect(normalizePhone('نازانم'), isNull);
    expect(normalizePhone('07'), isNull);
  });
}
