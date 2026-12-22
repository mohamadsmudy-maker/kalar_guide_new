// lib/screens/daily/daily_screen.dart
// ULTRA PRO MAX V2 — Daily services dashboard
//
// ✅ هەموو دەقەکان بە سێ زمان (ku / ar / en)
// ✅ مانگە عەرەبییەکان بۆ زمانی عەرەبی
// ✅ کاتژمێر تەنها کاتێک خولەک دەگۆڕێت ڕیبیلد دەکات
// ✅ گرید لەگەڵ قەبارەی فۆنت گەورە دەبێت (overflow نییە)

import '../../widgets/common/page_header.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/settings_provider.dart';
import '../../services/app_control.dart';
import '../../services/home_widget_service.dart';
import '../../services/prayer/kalar_prayer_times.dart';
import '../../services/today_service.dart';
import '../../services/weather_service.dart';
import '../home/today_card.dart';
import '../neighborhoods/neighborhoods_screen.dart';
import '../pharmacy/on_duty_pharmacy_screen.dart';

import '../currency/currency_rates_screen.dart';
import '../fuel/fuel_types_screen.dart';
import 'prayer_times_screen.dart';
import '../events/events_screen.dart';
import '../weather/weather_screen.dart';
import '../../l10n/tr.dart';

class DailyScreen extends StatefulWidget {
  final VoidCallback? onMenuTap;

  const DailyScreen({super.key, this.onMenuTap});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen>
    with AutomaticKeepAliveClientMixin {
  late final Timer _clockTimer;
  final ValueNotifier<DateTime> _now = ValueNotifier<DateTime>(DateTime.now());

  String _lang = 'ku';
  bool _isRefreshing = false;

  @override
  bool get wantKeepAlive => true;

  bool get _isEn => _lang == 'en';
  bool get _isAr => _lang == 'ar';
  bool get _isRtl => !_isEn;

  static const Map<String, Map<String, String>> _tr = {
    'title': {'ku': 'ڕۆژانە', 'ar': 'يومي', 'en': 'Daily'},
    'refresh': {'ku': 'نوێکردنەوە', 'ar': 'تحديث', 'en': 'Refresh'},
    'refresh_error': {
      'ku': 'نوێکردنەوەی زانیاری کەشوهەوا سەرکەوتوو نەبوو.',
      'ar': 'تعذر تحديث بيانات الطقس. حاول مرة أخرى.',
      'en': 'Could not refresh weather data. Please try again.',
    },
    'currency_sub': {
      'ku': 'نرخی دۆلار و دینار',
      'ar': 'سعر الدولار والدينار',
      'en': 'USD & IQD rates'
    },
    'fuel_sub': {
      'ku': 'نرخی بەنزین',
      'ar': 'أسعار البنزين',
      'en': 'Fuel prices'
    },
    'weather': {'ku': 'کەشوهەوا', 'ar': 'الطقس', 'en': 'Weather'},
    'weather_sub': {
      'ku': 'پلەی گەرمی',
      'ar': 'درجة الحرارة',
      'en': 'Temperature'
    },
  };

  String _t(String key) => trRow(_tr[key], _lang) ?? key;

  @override
  void initState() {
    super.initState();
    AppControl.state.addListener(_onControl);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final prev = _now.value;
      // تەنها کاتێک خولەک دەگۆڕێت → ڕیبیلدی کەمتر
      if (now.minute != prev.minute ||
          now.hour != prev.hour ||
          now.day != prev.day) {
        _now.value = now;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(TodayService.ensureFresh());
      unawaited(
        WeatherService.instance.ensureFresh(
          maxAge: const Duration(minutes: 10),
        ),
      );
    });
  }

  void _onControl() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppControl.state.removeListener(_onControl);
    _clockTimer.cancel();
    _now.dispose();
    super.dispose();
  }

  void _open(Widget screen) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  Future<void> _onRefresh() async {
    if (_isRefreshing) return;

    HapticFeedback.mediumImpact();
    setState(() => _isRefreshing = true);
    _now.value = DateTime.now();

    try {
      await Future.wait<void>([
        WeatherService.instance.refresh(),
        TodayService.refresh(),
        Future<void>.delayed(const Duration(milliseconds: 450)),
      ]);
    } catch (error, stackTrace) {
      debugPrint('DailyScreen refresh error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(_t('refresh_error')),
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  String _digits(String value) {
    if (_isEn) return value;
    const english = '0123456789';
    final localDigits = _lang == 'fa' ? '۰۱۲۳۴۵۶۷۸۹' : '٠١٢٣٤٥٦٧٨٩';
    var result = value;
    for (var i = 0; i < english.length; i++) {
      result = result.replaceAll(english[i], localDigits[i]);
    }
    return result;
  }

  String _dateLabel(DateTime date) {
    const kuWeekdays = [
      'دووشەممە',
      'سێشەممە',
      'چوارشەممە',
      'پێنجشەممە',
      'هەینی',
      'شەممە',
      'یەکشەممە',
    ];
    const kuMonths = [
      'کانوونی دووەم',
      'شوبات',
      'ئازار',
      'نیسان',
      'ئایار',
      'حوزەیران',
      'تەممووز',
      'ئاب',
      'ئەیلوول',
      'تشرینی یەکەم',
      'تشرینی دووەم',
      'کانوونی یەکەم',
    ];

    final weekday = date.weekday - 1;
    final month = date.month - 1;

    const arWeekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const arMonths = [
      'كانون الثاني',
      'شباط',
      'آذار',
      'نيسان',
      'أيار',
      'حزيران',
      'تموز',
      'آب',
      'أيلول',
      'تشرين الأول',
      'تشرين الثاني',
      'كانون الأول',
    ];
    const enWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    const faWeekdays = [
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنج‌شنبه',
      'جمعه',
      'شنبه',
      'یک‌شنبه',
    ];
    const faMonths = [
      'ژانویه',
      'فوریه',
      'مارس',
      'آوریل',
      'مه',
      'ژوئن',
      'ژوئیه',
      'اوت',
      'سپتامبر',
      'اکتبر',
      'نوامبر',
      'دسامبر',
    ];

    if (_isEn) {
      return '${enWeekdays[weekday]}, ${date.day} ${enMonths[month]} ${date.year}';
    }
    if (_isAr) {
      return _digits(
          '${arWeekdays[weekday]}، ${date.day} ${arMonths[month]} ${date.year}');
    }
    if (_lang == 'fa') {
      return _digits(
          '${faWeekdays[weekday]}، ${date.day} ${faMonths[month]} ${date.year}');
    }
    return _digits(
        '${tr(kuWeekdays[weekday])}، ${date.day}ی ${tr(kuMonths[month])} ${date.year}');
  }

  String _timeLabel(DateTime date) {
    final hour = date.hour;
    final minute = date.minute.toString().padLeft(2, '0');

    if (_isEn) {
      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour % 12 == 0 ? 12 : hour % 12;
      return '${displayHour.toString().padLeft(2, '0')}:$minute $period';
    }
    return _digits('${hour.toString().padLeft(2, '0')}:$minute');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    _lang = context
        .select<SettingsProvider, String>((settings) => settings.languageId);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final feature = AppControl.state.value.feature;

    return Directionality(
      textDirection: _isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              _buildAppBar(isDark),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                sliver: SliverToBoxAdapter(
                  child: _Reveal(index: 0, child: _buildWelcomeCard(feature('prayer'))),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: ListenableBuilder(
                  listenable: Listenable.merge(
                      [TodayService.info, WeatherService.instance.snapshot]),
                  builder: (context, _) =>
                      _buildGrid(_services(feature), isDark),
                ),
              ),
              SliverToBoxAdapter(
                  child: SizedBox(
                      height: 24 + MediaQuery.paddingOf(context).bottom)),
            ],
          ),
        ),
      ),
    );
  }

  /// کارتەکان بە نرخ و کاتی ڕاستەقینەوە
  List<_ServiceData> _services(bool Function(String) feature) {
    final today = TodayService.info.value;
    final weather = WeatherService.instance.snapshot.value;
    final wasteDay = wasteDayLabel(today.waste, _now.value);
    final wasteTime = today.waste?.timeText ?? '';
    return [
      if (feature('currency_prices'))
        _ServiceData(
          title: tr('١٠٠ دۆلار'),
          subtitle: _t('currency_sub'),
          value: today.dollar?.label,
          note: today.dollar?.isStale == true ? today.dollar!.age : null,
          icon: Icons.currency_exchange_rounded,
          color: AppColors.toneTeal,
          onTap: () => _open(const CurrencyRatesScreen()),
        ),
      if (feature('fuel_prices'))
        _ServiceData(
          title: tr('لیترێک بەنزین'),
          subtitle: _t('fuel_sub'),
          value: today.fuel?.label,
          note: today.fuel?.isStale == true ? today.fuel!.age : null,
          icon: Icons.local_gas_station_rounded,
          color: AppColors.toneAmber,
          onTap: () => _open(const FuelTypesScreen()),
        ),
      if (feature('weather'))
        _ServiceData(
          title: _t('weather'),
          subtitle: _t('weather_sub'),
          value: weather == null
              ? null
              : '\u200E${_digits('${weather.current.temp}')}°',
          icon: weather == null
              ? Icons.cloud_rounded
              : weatherIcon(weather.current.code, isDay: weather.current.isDay),
          color: AppColors.toneBlue,
          onTap: () => _open(const WeatherScreen()),
        ),
      if (feature('waste_schedule'))
        _ServiceData(
          title: tr('ئۆتۆمبێلی خۆڵ'),
          subtitle: tr('گەڕەکەکەت هەڵبژێرە'),
          value: wasteDay,
          note: wasteDay == null || wasteTime.isEmpty ? null : wasteTime,
          icon: Icons.delete_sweep_rounded,
          color: AppColors.toneTeal,
          onTap: () => _open(const NeighborhoodsScreen()),
        ),
      if (feature('events'))
        _ServiceData(
          title: tr('ڕووداو و بۆنەکان'),
          subtitle: tr('چالاکییەکانی شارەکەمان'),
          icon: Icons.event_rounded,
          color: AppColors.toneBlue,
          onTap: () => _open(const EventsScreen()),
        ),
      if (feature('pharmacy_duty'))
        _ServiceData(
          title: tr('دەرمانخانە'),
          subtitle: tr('دەرمانخانەی ئێشکگر'),
          icon: Icons.local_pharmacy_rounded,
          color: AppColors.toneTeal,
          onTap: () => _open(const OnDutyPharmacyScreen()),
        ),
    ];
  }

  Widget _buildGrid(List<_ServiceData> services, bool isDark) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final columns = width >= 900
            ? 4
            : width >= 620
                ? 3
                : 2;
        // بەرزی کارت لەگەڵ قەبارەی فۆنت گەورە دەبێت
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final extent = 152 + 64 * (textScale - 1).clamp(0.0, 1.0);

        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: extent,
          ),
          itemCount: services.length,
          itemBuilder: (context, index) => _Reveal(
            index: index + 1,
            child: _ServiceCard(service: services[index], isDark: isDark),
          ),
        );
      },
    );
  }

  Widget _buildAppBar(bool isDark) {
    return SliverPageBar(
      title: _t('title'),
      onMenu: widget.onMenuTap,
      actions: [
        IconButton(
          key: const ValueKey('refresh'),
          tooltip: _t('refresh'),
          onPressed: _isRefreshing ? null : _onRefresh,
          icon: _isRefreshing
              ? const BarSpinner()
              : const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  /// بەروار و کات + هەر پێنج نوێژەکەی ئەمڕۆ
  Widget _buildWelcomeCard(bool prayerOn) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ValueListenableBuilder<DateTime>(
        valueListenable: _now,
        builder: (context, now, _) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _dateLabel(now),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _timeLabel(now),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            if (prayerOn) _PrayerStrip(now: now, onTap: () => _open(const PrayerTimesScreen())),
          ],
        ),
      ),
    );
  }


}

// -----------------------------------------------------------------------------
// Data
// -----------------------------------------------------------------------------

class _ServiceData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  /// نرخ یان کاتی ئێستا؛ ئەگەر نەبێت [subtitle] پیشان دەدرێت
  final String? value;

  /// تێبینیی ژێر [value]، بۆ نموونە «٣٣ ڕۆژ لەمەوبەر»
  final String? note;

  const _ServiceData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.value,
    this.note,
  });
}

// -----------------------------------------------------------------------------
// Reveal animation
// -----------------------------------------------------------------------------

class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;

  const _Reveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final delay = index.clamp(0, 10) * 45;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

// -----------------------------------------------------------------------------
// Service card
// -----------------------------------------------------------------------------

class _ServiceCard extends StatelessWidget {
  final _ServiceData service;
  final bool isDark;

  const _ServiceCard({
    required this.service,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final color = service.color;

    return Semantics(
      button: true,
      label: '${service.title}. ${service.value ?? service.subtitle}. ${service.note ?? ''}',
      excludeSemantics: true,
      child: Container(
        // ✅ چاککرا: سێبەرەکان لێرەدان بۆ ئەوەی کارتەکە خڕ بێت
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.045),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: service.onTap,
              splashColor: color.withValues(alpha: 0.08),
              highlightColor: color.withValues(alpha: 0.04),
              child: Ink(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFE8EDF3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color:
                                color.withValues(alpha: isDark ? 0.18 : 0.10),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(service.icon, color: color, size: 25),
                        ),
                        const Spacer(),
                        Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : const Color(0xFFF1F4F8),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: isDark
                                  ? Colors.white54
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      service.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      service.value ?? service.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: service.value == null ? 14 : 18,
                        height: 1.3,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    if (service.note != null)
                      Text(
                        service.note!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFFCC80)
                              : AppColors.toneAmber,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 🕌 پێنج نوێژەکەی ئەمڕۆ بە یەک دێڕ؛ نوێژی داهاتوو دیاری کراوە
class _PrayerStrip extends StatelessWidget {
  const _PrayerStrip({required this.now, required this.onTap});

  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final next = NextPrayer.of(now);
    final names = HomeWidgetService.prayerNames();
    final times = KalarPrayerTimes.forDay(now).times;
    // دوای عیشا، نوێژی داهاتوو هی سبەینێیە و لێرە دیاری ناکرێت
    final nextId = next != null && next.at.day == now.day ? next.id : null;
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      child: InkWell(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
          child: Column(
            children: [
              Row(
                children: [
                  for (final id in KalarPrayerTimes.ids)
                    if (id != 'sunrise')
                      Expanded(child: _cell(names[id]!, times[id], id == nextId)),
                ],
              ),
              if (next != null) ...[
                const SizedBox(height: 10),
                Text(
                  '${trf('نوێژی داهاتوو: {0}', [next.name])} — ${next.leftLabel}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(String name, String? hm, bool active) {
    final color = active ? AppColors.heroDark : Colors.white;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: active ? Colors.white : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(NextPrayer.formatTime(hm),
              maxLines: 1,
              style: TextStyle(
                  color: color, fontSize: 15, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
