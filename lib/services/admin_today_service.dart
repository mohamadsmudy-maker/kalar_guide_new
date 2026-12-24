// lib/services/admin_today_service.dart
//
// ✅ «کاری ئەمڕۆ»ی ئەدمین: کام زانیاری کۆن بووە یان ناتەواوە.
// لۆژیکەکە ([buildTodayTasks]) لە هێنانی داتا جیایە، بۆ ئەوەی تاقی بکرێتەوە.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/tr.dart';
import '../models/opening_hours.dart';
import '../utils/db_errors.dart';
import '../widgets/live_badge.dart';
import 'currency_service.dart';
import 'fuel_service.dart';
import 'pharmacy_duty_service.dart';

enum TodayTaskId { pharmacy, fuel, currency, complaints, news, places }

/// [soon] ئەمڕۆ تەواوە بەڵام بەم زووانە پێویستە · [off] بەشەکە کوژاوەتەوە ·
/// [unknown] داتاکە نەهات (نابێت وەک «تەواو» پیشان بدرێت)
enum TodayTaskState { due, soon, done, off, unknown }

class TodayTask {
  const TodayTask(this.id, this.state, this.detail);
  final TodayTaskId id;
  final TodayTaskState state;
  final String detail;
}

/// دوایین نوێکردنەوەی نرخ. [exists]: نرخ هەیە، تەنانەت ئەگەر کاتەکەی نەزانرێت
typedef PriceFreshness = ({DateTime? at, bool exists});

/// داتای خاو؛ `null` واتە ئەو بەشە نەهات
class TodaySnapshot {
  const TodaySnapshot({
    this.dutyNights,
    this.fuel,
    this.currency,
    this.oldComplaints,
    this.newsLoaded = false,
    this.lastNews,
    this.places,
    this.placesDoneToday = 0,
  });

  /// ئەو شەوانەی ئێشکگریان بۆ دانراوە (`yyyy-MM-dd`)
  final Set<String>? dutyNights;
  final PriceFreshness? fuel;
  final PriceFreshness? currency;

  /// سکاڵای چاوەڕوان کە لە [AdminToday.complaintDelay] کۆنترن
  final int? oldComplaints;
  final bool newsLoaded;
  final DateTime? lastNews;
  final List<IncompletePlace>? places;
  final int placesDoneToday;

  bool get isEmpty =>
      dutyNights == null &&
      fuel == null &&
      currency == null &&
      oldComplaints == null &&
      !newsLoaded &&
      places == null;
}

/// شوێنێک کە تەلەفۆن یان کاتی کارکردنی نییە
class IncompletePlace {
  const IncompletePlace({
    required this.id,
    required this.name,
    required this.category,
    required this.subCategory,
    required this.noPhone,
    required this.noHours,
  });

  final Object id;
  final String name;
  final String category;
  final String subCategory;
  final bool noPhone;
  final bool noHours;

  String get kind => subCategory.isNotEmpty ? subCategory : category;

  /// مزگەوت، پارک، ATM...: تەلەفۆن و کاتی کارکردنیان پێویست نییە
  static const _exempt = ['مزگەوت', 'قەبرستان', 'پارک', 'شوێنەگشتی', 'ATM'];

  /// ئەوانەی خەڵک زۆرتر پەیوەندییان پێوە دەکات لە پێشەوە
  static const _priority = [
    ['تەندروستی', 'نەخۆشخانە', 'دەرمانخانە', 'پزیشک'],
    ['چێشتخانە', 'مێوانخانە'],
    ['دراو', 'بانک', 'بەنزین', 'سووتەمەنی'],
    ['پۆلیس', 'فەرمانگە'],
  ];

  int get rank {
    final text = '$category $subCategory';
    final i = _priority.indexWhere((words) => words.any(text.contains));
    return i < 0 ? _priority.length : i;
  }

  /// `null` ئەگەر شوێنەکە تەواو بێت یان پێویستی پێ نەبێت
  static IncompletePlace? of(Map<String, dynamic> m) {
    final sub = '${m['sub_category'] ?? ''}'.trim();
    final cat = '${m['category'] ?? ''}'.trim();
    // ژێربەش وردترە: ATM لە ناو «بانک و نوسینگەی دراو»ـدایە
    if (_exempt.any((sub.isNotEmpty ? sub : cat).contains)) return null;
    final noPhone = '${m['phone'] ?? ''}'.trim().isEmpty;
    // کاتی بنەڕەتیی داتابەیس (٨–٨ بۆ هەمووان) شێوەی ئەپی نییە → وەک بەتاڵ
    final noHours = OpeningHours.fromJson(m['opening_hours']) == null;
    if (!noPhone && !noHours) return null;
    return IncompletePlace(
      id: m['id'] as Object,
      name: '${m['name'] ?? ''}'.trim(),
      category: cat,
      subCategory: sub,
      noPhone: noPhone,
      noHours: noHours,
    );
  }

  static List<IncompletePlace> from(Iterable<Map<String, dynamic>> rows) =>
      rows.map(of).nonNulls.toList()
        ..sort((a, b) {
          final r = a.rank.compareTo(b.rank);
          return r != 0 ? r : a.name.compareTo(b.name);
        });
}

class AdminToday {
  AdminToday._();

  static const Duration complaintDelay = Duration(hours: 48);
  static const Duration newsEvery = Duration(days: 3);

  /// ئامانجی ڕۆژانە: ١٦٠ شوێن بە یەک ڕۆژ تەواو ناکرێن
  static const int placesPerDay = 5;

  /// چەند شەو پێشوەخت پێویستە ئێشکگر دانرابێت
  static const int dutyNightsAhead = 3;

  static SupabaseClient get _db => Supabase.instance.client;

  /// هەر بەشێک جیا دەهێنرێت؛ شکستی یەکێک ئەوانی تر ناوەستێنێت
  static Future<TodaySnapshot> load({DateTime? now}) async {
    final n = now ?? DateTime.now();
    Future<T?> safe<T>(String name, Future<T> Function() run) async {
      try {
        return await run();
      } catch (e) {
        debugPrint('⚠️ admin today ($name): $e');
        return null;
      }
    }

    final duty = safe('pharmacy', () async {
      final list = await PharmacyDutyService.fetchRange(PharmacyDutyService.dutyNight(n), dutyNightsAhead);
      return {for (final d in list) PharmacyDutyService.dateKey(d.dutyDate)};
    });
    final complaints = safe('complaints', () => _db
        .from('complaints')
        .select('id')
        .eq('status', 'pending')
        .lt('created_at', n.subtract(complaintDelay).toUtc().toIso8601String())
        .count()
        .then((r) => r.count));
    final news = safe('news', () async {
      final rows = await _db.from('news').select('created_at').order('created_at', ascending: false).limit(1);
      return [for (final r in rows) DateTime.tryParse('${r['created_at']}')];
    });
    final places = safe('places', loadPlaces);
    // ئەم دووانە لە کاتی هەڵەدا لیستی بەتاڵ دەگەڕێننەوە، نەک هەڵە
    final fuel = safe<PriceFreshness>('fuel', () async {
      final s = await FuelService.getMarketSnapshot(monthsBack: 1);
      return (at: s.lastUpdated, exists: s.prices.isNotEmpty);
    });
    final currency = safe<PriceFreshness>('currency', () async {
      final s = await CurrencyService.getMarketSnapshot(monthsBack: 1);
      return (at: s.lastUpdated, exists: s.markets.values.any((m) => m.hasData));
    });

    final placeRows = await places;
    final newsRows = await news;
    PriceFreshness? trust(PriceFreshness? p) =>
        p != null && !p.exists && placeRows == null ? null : p;
    return TodaySnapshot(
      dutyNights: await duty,
      fuel: trust(await fuel),
      currency: trust(await currency),
      oldComplaints: await complaints,
      newsLoaded: newsRows != null,
      lastNews: newsRows == null || newsRows.isEmpty ? null : newsRows.first,
      places: placeRows,
      placesDoneToday: await placesDoneToday(n),
    );
  }

  static const _pageSize = 1000;

  static Future<List<IncompletePlace>> loadPlaces() async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = List<Map<String, dynamic>>.from(await _db
          .from('dukan')
          .select('id, name, category, sub_category, phone, opening_hours')
          .order('id')
          .range(rows.length, rows.length + _pageSize - 1));
      rows.addAll(page);
      if (page.length < _pageSize) break;
    }
    final skipped = await skippedPlaces();
    return [
      for (final p in IncompletePlace.from(rows))
        if (!skipped.contains('${p.id}')) p,
    ];
  }

  /// تەنها ئەو خانانە دەنێرێت کە پڕ کراونەتەوە
  static Future<void> savePlace(Object id, {String? phone, OpeningHours? hours}) async {
    final data = <String, dynamic>{
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (hours != null) 'opening_hours': hours.toJson(),
    };
    if (data.isEmpty) return;
    expectChanged(await _db.from('dukan').update(data).eq('id', id).select('id'));
  }

  // ── ژماردنی ڕۆژانە و ئەوانەی پێویستیان نییە (لەسەر ئەم ئامێرە) ──
  static const _doneKey = 'admin_places_done_v1';
  static const _skipKey = 'admin_places_skipped_v1';

  static Future<int> placesDoneToday([DateTime? now]) async {
    final raw = (await SharedPreferences.getInstance()).getString(_doneKey)?.split('|');
    final today = PharmacyDutyService.dateKey(now ?? DateTime.now());
    return raw != null && raw.length == 2 && raw[0] == today ? int.tryParse(raw[1]) ?? 0 : 0;
  }

  static Future<void> markPlaceDone([DateTime? now]) async {
    final n = now ?? DateTime.now();
    final count = await placesDoneToday(n) + 1;
    await (await SharedPreferences.getInstance())
        .setString(_doneKey, '${PharmacyDutyService.dateKey(n)}|$count');
  }

  static Future<Set<String>> skippedPlaces() async =>
      ((await SharedPreferences.getInstance()).getStringList(_skipKey) ?? const []).toSet();

  static Future<void> skipPlace(Object id) async => (await SharedPreferences.getInstance())
      .setStringList(_skipKey, [...{...await skippedPlaces(), '$id'}]);
}

/// ژمارەی تەلەفۆن: ژمارەی کوردی/فارسی → ئینگلیزی، بێ بۆشایی و هێڵ.
/// `null` ئەگەر ژمارەیەکی گونجاو نەبێت.
String? normalizePhone(String input) {
  final ascii = input.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) {
    final c = m[0]!.codeUnitAt(0);
    return '${c - (c >= 0x06F0 ? 0x06F0 : 0x0660)}';
  });
  final phone = ascii.replaceAll(RegExp(r'[\s\-().]'), '');
  // ١١٥ و ١٢٢ش ژمارەی ڕاستن
  return RegExp(r'^\+?\d{3,15}$').hasMatch(phone) ? phone : null;
}

/// لیستی کارەکان لە داتای خاوەوە. [feature]: ئایا بەشەکە لە ئەپدا چالاکە؟
List<TodayTask> buildTodayTasks(
  TodaySnapshot s, {
  required bool Function(String key) feature,
  required DateTime now,
}) {
  final unknown = tr('زانیارییەکە نەهات');
  final off = tr('ئەم بەشە کوژاوەتەوە. بۆ کردنەوەی کرتە بکە');

  TodayTask pharmacy() {
    const id = TodayTaskId.pharmacy;
    if (!feature('pharmacy_duty')) return TodayTask(id, TodayTaskState.off, off);
    final nights = s.dutyNights;
    if (nights == null) return TodayTask(id, TodayTaskState.unknown, unknown);
    final first = PharmacyDutyService.dutyNight(now);
    for (var i = 0; i < AdminToday.dutyNightsAhead; i++) {
      final night = DateTime(first.year, first.month, first.day + i);
      if (nights.contains(PharmacyDutyService.dateKey(night))) continue;
      return i == 0
          ? TodayTask(id, TodayTaskState.due, tr('بۆ ئەمشەو هیچ دەرمانخانەیەک دانەنراوە'))
          : TodayTask(id, TodayTaskState.soon,
              trf('ئەمشەو دانراوە، بەڵام شەوی {0} بەتاڵە', [AppLang.localDigits('${night.day}/${night.month}')]));
    }
    return TodayTask(id, TodayTaskState.done, trf('بۆ {0} شەوی داهاتوو دانراوە', [AdminToday.dutyNightsAhead]));
  }

  TodayTask price(TodayTaskId id, String key, PriceFreshness? p) {
    if (!feature(key)) return TodayTask(id, TodayTaskState.off, off);
    if (p == null) return TodayTask(id, TodayTaskState.unknown, unknown);
    if (LiveBadge.isFresh(p.at, now: now)) {
      return TodayTask(id, TodayTaskState.done, tr('لە ٢٤ سەعاتی ڕابردوودا نوێ کراوەتەوە'));
    }
    final at = p.at;
    final String detail;
    if (at == null) {
      detail = p.exists ? tr('زیاتر لە مانگێکە نوێ نەکراوەتەوە') : tr('هیچ نرخێک تۆمار نەکراوە');
    } else {
      final days = now.difference(at.toLocal()).inDays;
      detail = days <= 1 ? tr('زیاتر لە ٢٤ سەعاتە نوێ نەکراوەتەوە') : trf('{0} ڕۆژە نوێ نەکراوەتەوە', [days]);
    }
    return TodayTask(id, TodayTaskState.due, detail);
  }

  TodayTask complaints() {
    const id = TodayTaskId.complaints;
    final n = s.oldComplaints;
    if (n == null) return TodayTask(id, TodayTaskState.unknown, unknown);
    return n == 0
        ? TodayTask(id, TodayTaskState.done, tr('هیچ سکاڵایەکی دواکەوتوو نییە'))
        : TodayTask(id, TodayTaskState.due, trf('{0} سکاڵا زیاتر لە ٢ ڕۆژە چاوەڕوانن', [n]));
  }

  TodayTask news() {
    const id = TodayTaskId.news;
    if (!feature('news')) return TodayTask(id, TodayTaskState.off, off);
    if (!s.newsLoaded) return TodayTask(id, TodayTaskState.unknown, unknown);
    final at = s.lastNews;
    if (at == null) return TodayTask(id, TodayTaskState.due, tr('هیچ هەواڵێک نییە'));
    final age = now.difference(at.toLocal());
    if (age <= AdminToday.newsEvery) {
      return TodayTask(id, TodayTaskState.done, tr('لە ٣ ڕۆژی ڕابردوودا هەواڵ دانراوە'));
    }
    return TodayTask(id, TodayTaskState.due, trf('{0} ڕۆژە هیچ هەواڵێک دانەنراوە', [age.inDays]));
  }

  TodayTask places() {
    const id = TodayTaskId.places;
    final list = s.places;
    if (list == null) return TodayTask(id, TodayTaskState.unknown, unknown);
    if (list.isEmpty) return TodayTask(id, TodayTaskState.done, tr('هەموو شوێنەکان تەواون'));
    final phones = list.where((p) => p.noPhone).length;
    final hours = list.where((p) => p.noHours).length;
    final missing = [
      if (phones > 0) trf('{0} بێ تەلەفۆن', [phones]),
      if (hours > 0) trf('{0} بێ کاتی کارکردن', [hours]),
    ].join(' · ');
    final done = s.placesDoneToday;
    return done >= AdminToday.placesPerDay
        ? TodayTask(id, TodayTaskState.done, trf('ئەمڕۆ {0} شوێنت تەواو کرد', [done]))
        : TodayTask(id, TodayTaskState.due,
            '$missing\n${trf('ئامانجی ئەمڕۆ: {0} لە {1}', [done, AdminToday.placesPerDay])}');
  }

  return [
    pharmacy(),
    price(TodayTaskId.fuel, 'fuel_prices', s.fuel),
    price(TodayTaskId.currency, 'currency_prices', s.currency),
    complaints(),
    news(),
    places(),
  ];
}
