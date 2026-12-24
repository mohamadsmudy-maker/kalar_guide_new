import 'package:flutter/foundation.dart';

import '../l10n/tr.dart';
import '../screens/currency/currency_strings.dart';
import 'app_control.dart';
import 'currency_service.dart';
import 'fuel_service.dart';
import 'home_widget_service.dart';
import 'prayer/kalar_prayer_times.dart';
import 'waste_schedule_service.dart';

/// نرخێک لەگەڵ کاتی دوایین نوێکردنەوەی
class TodayPrice {
  const TodayPrice(this.value, this.updatedAt);

  final num value;
  final DateTime? updatedAt;

  /// «١٤٢٬٠٠٠»
  String get label => CurrencyService.formatPrice(value, AppLang.code);

  /// نرخی کۆن هەرگیز وەک نرخی ئەمڕۆ پیشان نادرێت
  bool get isStale => CurrencyStrings.isStale(updatedAt);

  String get age => CurrencyStrings.timeAgo(updatedAt, AppLang.code);
}

/// 🗓️ زانیاریی «ئەمڕۆ»: دۆلار، بەنزین و ڕۆژی هاتنی ئۆتۆمبێلی خۆڵ
class TodayInfo {
  const TodayInfo({this.dollar, this.fuel, this.waste});

  /// نرخی فرۆشتنی ١٠٠ دۆلار بە دینار
  final TodayPrice? dollar;

  /// نرخی لیترێک بەنزینی ئاسایی
  final TodayPrice? fuel;

  /// خشتەی ئەو گەڕەکەی بەکارهێنەر هەڵیبژاردووە
  final WasteSchedule? waste;
}

/// نوێژی داهاتوو بەپێی کاتی ئێستا
class NextPrayer {
  const NextPrayer(this.id, this.at, this.left);

  final String id;
  final DateTime at;
  final Duration left;

  String get name => HomeWidgetService.prayerNames()[id] ?? id;

  String get time => formatTime('${at.hour}:${at.minute}');

  /// «16:57» ← «٤:٥٧»
  static String formatTime(String? hm) {
    final parts = (hm ?? '').split(':').map(int.tryParse).toList();
    if (parts.length != 2 || parts.contains(null)) return '—';
    final hour = parts[0]! % 12 == 0 ? 12 : parts[0]! % 12;
    return AppLang.localDigits('$hour:${'${parts[1]}'.padLeft(2, '0')}');
  }

  String get leftLabel {
    final hours = left.inHours, minutes = left.inMinutes % 60;
    return hours == 0
        ? trf('{0} خولەکی ماوە', [AppLang.localDigits('$minutes')])
        : trf('{0} کاتژمێر و {1} خولەک',
            [AppLang.localDigits('$hours'), AppLang.localDigits('$minutes')]);
  }

  /// بۆ شوێنی تەسک: «٦٤ خولەکی ماوە» → «١:٠٤ ماوە»
  String get shortLeft {
    final hours = left.inHours, minutes = left.inMinutes % 60;
    return hours == 0
        ? leftLabel
        : trf('{0} ماوە', [AppLang.localDigits('$hours:${'$minutes'.padLeft(2, '0')}')]);
  }

  static NextPrayer? of(DateTime now) {
    for (var i = 0; i < 2; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      final times = KalarPrayerTimes.forDay(day).times;
      for (final id in KalarPrayerTimes.ids) {
        if (id == 'sunrise') continue;
        final hm = times[id];
        if (!KalarPrayerTimes.isValidTime(hm)) continue;
        final at = day.add(Duration(minutes: KalarPrayerTimes.toMinutes(hm!)));
        // بە خولەک دەژمێردرێت، بۆیە چرکەکان سەر دەخرێن
        if (at.isAfter(now)) {
          return NextPrayer(id, at,
              Duration(minutes: (at.difference(now).inSeconds / 60).ceil()));
        }
      }
    }
    return null;
  }
}

class TodayService {
  TodayService._();

  static final ValueNotifier<TodayInfo> info = ValueNotifier(const TodayInfo());

  /// تێستەکان دەتوانن بیگۆڕن بۆ ئەوەی پێویستیان بە Supabase نەبێت
  @visibleForTesting
  static Future<TodayInfo> Function() loader = _load;

  static DateTime? _loadedAt;
  static Future<void>? _running;

  static Future<void> ensureFresh(
      {Duration maxAge = const Duration(minutes: 10)}) {
    final at = _loadedAt;
    if (at != null && DateTime.now().difference(at) < maxAge) {
      return Future.value();
    }
    return refresh();
  }

  static Future<void> refresh() => _running ??= _run();

  static Future<void> _run() async {
    try {
      info.value = await loader();
      _loadedAt = DateTime.now();
    } catch (e) {
      debugPrint('⚠️ today info: $e');
    } finally {
      _running = null;
    }
  }

  static Future<TodayInfo> _load() async {
    final control = AppControl.state.value;
    final (dollar, fuel, waste) = await (
      control.feature('currency_prices') ? _dollar() : Future.value(),
      control.feature('fuel_prices') ? _fuel() : Future.value(),
      control.feature('waste_schedule') ? _waste() : Future.value(),
    ).wait;
    return TodayInfo(dollar: dollar, fuel: fuel, waste: waste);
  }

  static Future<TodayPrice?> _dollar() async {
    try {
      final market = (await CurrencyService.getMarketSnapshot()).markets['usd'];
      if (market == null || market.avgSell <= 0) return null;
      return TodayPrice(market.avgSell, market.lastUpdated);
    } catch (e) {
      debugPrint('⚠️ today dollar: $e');
      return null;
    }
  }

  static Future<TodayPrice?> _fuel() async {
    try {
      final market = (await FuelService.getMarketSnapshot()).markets['normal'];
      if (market == null || market.avg <= 0) return null;
      return TodayPrice(market.avg, market.lastUpdated);
    } catch (e) {
      debugPrint('⚠️ today fuel: $e');
      return null;
    }
  }

  static Future<WasteSchedule?> _waste() async {
    final id = await WasteScheduleService.subscribedNeighborhood();
    return id == null ? null : WasteScheduleService.forNeighborhood(id);
  }
}
