import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../services/app_control.dart';
import '../../services/today_service.dart';
import '../../services/waste_schedule_service.dart';
import '../../services/weather_service.dart';
import '../currency/currency_rates_screen.dart';
import '../daily/prayer_times_screen.dart';
import '../departments/departments_screen.dart';
import '../emergency/emergency_main_screen.dart';
import '../fuel/fuel_types_screen.dart';
import '../map_screen.dart';
import '../neighborhoods/neighborhoods_screen.dart';
import '../pharmacy/on_duty_pharmacy_screen.dart';
import '../weather/weather_screen.dart';

const _months = [
  'کانوونی دووەم', 'شوبات', 'ئازار', 'نیسان', 'ئایار', 'حوزەیران', //
  'تەممووز', 'ئاب', 'ئەیلوول', 'تشرینی یەکەم', 'تشرینی دووەم', 'کانوونی یەکەم',
];

/// «٢٢ی کانوونی یەکەم»
String todayDateLabel(DateTime d) {
  final day = AppLang.localDigits('${d.day}');
  final month = tr(_months[d.month - 1]);
  return AppLang.code == 'ku' ? '$dayی $month' : '$day $month';
}

/// ئایکۆنی کەشوهەوا بەپێی کۆدی WMO (ئیمۆجی لە هەموو ئامێرێک جیاوازە)
IconData weatherIcon(int? code, {required bool isDay}) => switch (code) {
      null => Icons.thermostat_rounded,
      0 || 1 => isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round,
      2 => isDay ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded,
      3 => Icons.cloud_rounded,
      45 || 48 => Icons.foggy,
      >= 71 && <= 77 || 85 || 86 => Icons.ac_unit_rounded,
      >= 95 => Icons.thunderstorm_rounded,
      >= 51 => Icons.water_drop_rounded,
      _ => Icons.wb_cloudy_rounded,
    };

/// دەقی ڕۆژی هاتنی ئۆتۆمبێلی خۆڵ: «ئەمڕۆ»، «سبەی» یان ناوی ڕۆژ
String? wasteDayLabel(WasteSchedule? schedule, DateTime now) {
  final next = schedule?.nextCollection(now);
  if (next == null) return null;
  final days = next.difference(DateTime(now.year, now.month, now.day)).inHours;
  if (days < 20) return tr('ئەمڕۆ');
  if (days < 30) return tr('سبەی');
  return tr(WasteSchedule.dayName(next.weekday));
}

void _open(BuildContext context, Widget screen) {
  HapticFeedback.selectionClick();
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
}

/// 🗓️ کارتی «ئەمڕۆ» لە پەڕەی سەرەکی: بەروار، کەشوهەوا، نوێژی داهاتوو و نرخەکان.
///
/// هەر بەشێک داتای نەبێت یان لە ناوەندی کۆنترۆڵ کوژابێتەوە، پیشان نادرێت.
class TodayCard extends StatefulWidget {
  const TodayCard({super.key, this.clock});

  @visibleForTesting
  final DateTime Function()? clock;

  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard> {
  late DateTime _now = _clock();
  Timer? _timer;

  DateTime _clock() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      final now = _clock();
      if (mounted && now.minute != _now.minute) setState(() => _now = now);
    });
    unawaited(TodayService.ensureFresh());
    if (AppControl.state.value.feature('weather')) {
      unawaited(WeatherService.instance
          .ensureFresh(maxAge: const Duration(minutes: 10)));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TodayService.info,
        WeatherService.instance.snapshot,
        AppControl.state,
      ]),
      builder: (context, _) {
        final on = AppControl.state.value.feature;
        final prayer = on('prayer') ? NextPrayer.of(_now) : null;
        final tiles = _tiles(on);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(on('weather')),
                  if (prayer != null) _PrayerRow(prayer: prayer),
                  if (tiles.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, tile) in tiles.indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: tile),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(bool weatherOn) {
    final snapshot = weatherOn ? WeatherService.instance.snapshot.value : null;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 6, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(WasteSchedule.dayName(_now.weekday)),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      height: 1.3,
                      fontWeight: FontWeight.w900),
                ),
                Text(
                  todayDateLabel(_now),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.3,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (snapshot != null) _weather(snapshot),
        ],
      ),
    );
  }

  Widget _weather(WeatherSnapshot snapshot) {
    final current = snapshot.current;
    final today = snapshot.today;
    String degrees(int v) => '\u200E${AppLang.localDigits('$v')}°';
    return Semantics(
      button: true,
      label: '${tr('کەشوهەوا')}: ${degrees(current.temp)}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(context, const WeatherScreen()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    degrees(current.temp),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w900),
                  ),
                  if (today != null)
                    Text(
                      '${degrees(today.max)}  ${degrees(today.min)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Icon(weatherIcon(current.code, isDay: current.isDay),
                  color: const Color(0xFFFFD54F), size: 34),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _tiles(bool Function(String) on) {
    final info = TodayService.info.value;
    final waste = info.waste;
    final wasteDay = wasteDayLabel(waste, _now);
    return [
      if (on('currency_prices') && info.dollar != null)
        _StatTile(
          label: tr('١٠٠ دۆلار'),
          value: info.dollar!.label,
          note: info.dollar!.isStale ? info.dollar!.age : null,
          onTap: () => _open(context, const CurrencyRatesScreen()),
        ),
      if (on('fuel_prices') && info.fuel != null)
        _StatTile(
          label: tr('لیترێک بەنزین'),
          value: info.fuel!.label,
          note: info.fuel!.isStale ? info.fuel!.age : null,
          onTap: () => _open(context, const FuelTypesScreen()),
        ),
      if (on('waste_schedule') && waste != null && wasteDay != null)
        _StatTile(
          label: tr('ئۆتۆمبێلی خۆڵ'),
          value: wasteDay,
          note: waste.timeText.isEmpty ? null : waste.timeText,
          onTap: () => _open(context, const NeighborhoodsScreen()),
        ),
    ];
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.prayer});

  final NextPrayer prayer;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(context, const PrayerTimesScreen()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            const Icon(Icons.mosque_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${prayer.name} ${prayer.time}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900),
              ),
            ),
            Expanded(
              child: Text(
                prayer.leftLabel,
                maxLines: 1,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.note,
  });

  final String label;
  final String value;

  /// بۆ نموونە «٣٣ ڕۆژ لەمەوبەر» کاتێک نرخەکە کۆنە
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w900),
              ),
              if (note != null)
                Text(
                  note!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Color(0xFFFFE082),
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ⚡ چوار ڕێگای خێرا کە هاوڵاتی زۆرترین جار پێویستی پێیانە
class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppControlState>(
      valueListenable: AppControl.state,
      builder: (context, control, _) {
        final items = [
          (
            null,
            tr('نەخشە'),
            Icons.map_rounded,
            AppColors.toneBlue,
            () => const MapScreen() as Widget
          ),
          (
            'emergency',
            tr('فریاکەوتن'),
            Icons.emergency_rounded,
            AppColors.toneRed,
            () => const EmergencyScreen() as Widget
          ),
          (
            'pharmacy_duty',
            tr('دەرمانخانە'),
            Icons.local_pharmacy_rounded,
            AppColors.toneTeal,
            () => const OnDutyPharmacyScreen() as Widget
          ),
          (
            'departments',
            tr('مامەڵەکان'),
            Icons.account_balance_rounded,
            AppColors.toneIndigo,
            () => const DepartmentsScreen() as Widget
          ),
          (
            null,
            tr('گەڕەکان'),
            Icons.location_city_rounded,
            AppColors.toneAmber,
            () => const NeighborhoodsScreen() as Widget
          ),
        ].where((e) => e.$1 == null || control.feature(e.$1!)).take(4).toList();
        return Row(
          children: [
            for (final (i, (_, label, icon, color, screen))
                in items.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _QuickTile(
                  label: label,
                  icon: icon,
                  color: color,
                  onTap: () => _open(context, screen()),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: AppColors.borderOf(context)),
    );
    return Material(
      color: AppColors.surfaceOf(context),
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(
            children: [
              Icon(icon,
                  size: 26,
                  color:
                      isDark ? Color.lerp(color, Colors.white, 0.35) : color),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
