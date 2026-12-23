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

/// 🗓️ کارتی «ئەمڕۆ» لە پەڕەی سەرەکی: بەروار و کەشوهەوا لە یەک دێڕدا، پاشان
/// نوێژی داهاتوو، دۆلار و بەنزین لە یەک ڕیزدا.
///
/// بە ئەنقەست نزم و کاڵە: هەواڵەکان و هەواڵی بەپەلە لە سەرەوەی گرنگترن.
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
        final cells = _cells(on);
        final waste = on('waste_schedule') ? TodayService.info.value.waste : null;
        final wasteDay = wasteDayLabel(waste, _now);
        final line = AppColors.borderOf(context);
        return Material(
          color: AppColors.surfaceOf(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(on('weather')),
              if (cells.isNotEmpty) ...[
                Divider(height: 1, thickness: 1, color: line),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, cell) in cells.indexed) ...[
                        if (i > 0) VerticalDivider(width: 1, thickness: 1, color: line),
                        Expanded(child: cell),
                      ],
                    ],
                  ),
                ),
              ],
              if (waste != null && wasteDay != null) ...[
                Divider(height: 1, thickness: 1, color: line),
                _WasteRow(day: wasteDay, time: AppLang.localDigits(waste.timeText)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _header(bool weatherOn) {
    final snapshot = weatherOn ? WeatherService.instance.snapshot.value : null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: tr(WasteSchedule.dayName(_now.weekday)),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  TextSpan(
                    text: '  ${todayDateLabel(_now)}',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryOf(context)),
                  ),
                ]),
                style: TextStyle(height: 1.4, color: AppColors.textPrimaryOf(context)),
              ),
            ),
            if (snapshot != null) _weather(snapshot),
          ],
        ),
      ),
    );
  }

  Widget _weather(WeatherSnapshot snapshot) {
    final current = snapshot.current;
    final today = snapshot.today;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final icon = weatherIcon(current.code, isDay: current.isDay);
    String degrees(int v) => '\u200E${AppLang.localDigits('$v')}°';
    return Semantics(
      button: true,
      label: '${tr('کەشوهەوا')}: ${degrees(current.temp)}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(context, const WeatherScreen()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                if (today != null) ...[
                  Text(
                    '${degrees(today.max)} / ${degrees(today.min)}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryOf(context)),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  degrees(current.temp),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimaryOf(context)),
                ),
                const SizedBox(width: 6),
                Icon(icon,
                    size: 24,
                    color: icon == Icons.wb_sunny_rounded
                        ? const Color(0xFFF5A300)
                        : _accent(AppColors.toneBlue, isDark)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _cells(bool Function(String) on) {
    final info = TodayService.info.value;
    final prayer = on('prayer') ? NextPrayer.of(_now) : null;
    return [
      if (prayer != null)
        _Cell(
          icon: Icons.mosque_rounded,
          color: AppColors.toneTeal,
          label: prayer.name,
          value: prayer.time,
          note: prayer.shortLeft,
          onTap: () => _open(context, const PrayerTimesScreen()),
        ),
      if (on('currency_prices') && info.dollar != null)
        _Cell(
          icon: Icons.attach_money_rounded,
          color: AppColors.toneBlue,
          label: tr('١٠٠ دۆلار'),
          value: info.dollar!.label,
          note: info.dollar!.isStale ? info.dollar!.age : tr('ئەمڕۆ'),
          stale: info.dollar!.isStale,
          onTap: () => _open(context, const CurrencyRatesScreen()),
        ),
      if (on('fuel_prices') && info.fuel != null)
        _Cell(
          icon: Icons.local_gas_station_rounded,
          color: AppColors.toneAmber,
          label: tr('لیترێک بەنزین'),
          value: info.fuel!.label,
          note: info.fuel!.isStale ? info.fuel!.age : tr('ئەمڕۆ'),
          stale: info.fuel!.isStale,
          onTap: () => _open(context, const FuelTypesScreen()),
        ),
    ];
  }
}

Color _accent(Color tone, bool isDark) =>
    isDark ? Color.lerp(tone, Colors.white, 0.4)! : tone;

/// یەک خانەی ڕیزەکە: ناو، ژمارە، و تێبینییەکی بچووک
class _Cell extends StatelessWidget {
  const _Cell({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.note,
    required this.onTap,
    this.stale = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  /// «١ کاتژمێر» بۆ نوێژ، «٣٣ ڕۆژ لەمەوبەر» بۆ نرخی کۆن
  final String note;

  /// نرخی کۆن بە ڕەنگی ئاگاداری: هەرگیز وەک نرخی ئەمڕۆ پیشان نادرێت
  final bool stale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = AppColors.textSecondaryOf(context);
    // دەقی درێژ (ئینگلیزی، فۆنتی گەورە) بچووک دەبێتەوە لە جیاتی بڕین
    Widget fit(Widget child) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: child);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            fit(Row(children: [
              Icon(icon, size: 15, color: _accent(color, isDark)),
              const SizedBox(width: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 12, height: 1.4, fontWeight: FontWeight.w700, color: secondary)),
            ])),
            fit(Text(value,
                style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimaryOf(context)))),
            fit(Text(note,
                style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: stale ? _accent(AppColors.toneAmber, isDark) : secondary))),
          ],
        ),
      ),
    );
  }
}

/// تەنها بۆ ئەوانەی گەڕەکی خۆیان هەڵبژاردووە
class _WasteRow extends StatelessWidget {
  const _WasteRow({required this.day, required this.time});

  final String day;
  final String time;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () => _open(context, const NeighborhoodsScreen()),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(children: [
            Icon(Icons.local_shipping_rounded, size: 18, color: _accent(AppColors.toneTeal, isDark)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(tr('ئۆتۆمبێلی خۆڵ'),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondaryOf(context))),
            ),
            Text(time.isEmpty ? day : '$day  $time',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimaryOf(context))),
          ]),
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
