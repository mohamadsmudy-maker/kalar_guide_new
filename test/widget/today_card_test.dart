import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/l10n/tr.dart';
import 'package:kalar_guide_new/screens/home/today_card.dart';
import 'package:kalar_guide_new/services/today_service.dart';
import 'package:kalar_guide_new/services/waste_schedule_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('NextPrayer', () {
    test('نوێژی داهاتووی هەمان ڕۆژ', () {
      final noon = NextPrayer.of(DateTime(2026, 12, 22, 9))!;
      expect(noon.id, 'dhuhr');
      expect(noon.at.day, 22);
    });

    test('دوای عیشا بەیانیی سبەینێیە', () {
      final next = NextPrayer.of(DateTime(2026, 12, 22, 23, 30))!;
      expect(next.id, 'fajr');
      expect(next.at.day, 23);
    });

    test('خۆرهەڵاتن نوێژ نییە', () {
      final fajr = NextPrayer.of(DateTime(2026, 12, 22, 1))!;
      final after = NextPrayer.of(fajr.at)!;
      expect(after.id, 'dhuhr');
    });

    test('کات بە ١٢ کاتژمێری و ژمارەی کوردی', () {
      expect(NextPrayer.formatTime('16:57'), '٤:٥٧');
      expect(NextPrayer.formatTime('00:05'), '١٢:٠٥');
      expect(NextPrayer.formatTime('x'), '—');
    });
  });

  test('کاتی ماوە بە کورتی', () {
    NextPrayer p(int minutes) => NextPrayer('asr', DateTime(2026), Duration(minutes: minutes));
    expect(p(64).shortLeft, '١:٠٤ ماوە');
    expect(p(9).shortLeft, '٩ خولەکی ماوە');
  });

  testWidgets('کارتەکە نزم دەمێنێتەوە بۆ ئەوەی هەواڵەکان لە سەرەوە بن', (t) async {
    t.view.physicalSize = const Size(411, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final old = DateTime.now().subtract(const Duration(days: 28));
    TodayService.info.value =
        TodayInfo(dollar: TodayPrice(154000, old), fuel: TodayPrice(1000, old));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: TodayCard(clock: () => DateTime(2026, 12, 22, 9)),
        ),
      ),
    ));
    await t.pump();
    expect(t.getSize(find.byType(TodayCard)).height, lessThan(150));
    await t.pumpWidget(const SizedBox());
  });

  test('ڕۆژی خۆڵ: ئەمڕۆ، سبەی، ناوی ڕۆژ', () {
    const schedule = WasteSchedule(
        neighborhoodId: 1,
        neighborhoodName: 'ئازادی',
        weekdays: [2],
        timeText: '');
    expect(wasteDayLabel(schedule, DateTime(2026, 12, 22, 6)), 'ئەمڕۆ');
    expect(wasteDayLabel(schedule, DateTime(2026, 12, 21, 6)), 'سبەی');
    expect(wasteDayLabel(schedule, DateTime(2026, 12, 19, 6)), 'سێشەممە');
    expect(wasteDayLabel(null, DateTime(2026, 12, 22)), isNull);
  });

  testWidgets('کارت: بەروار، نوێژ و نرخ؛ نرخی کۆن تەمەنەکەی دیارە', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final old = DateTime.now().subtract(const Duration(days: 28));
    TodayService.loader = () async => TodayInfo(
          dollar: TodayPrice(154000, old),
          fuel: TodayPrice(1000, DateTime.now()),
        );
    TodayService.info.value = await TodayService.loader();
    await t.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: AppLang.direction,
        child: MediaQuery(
          data: const MediaQueryData(
              size: Size(360, 800), textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: [
                TodayCard(clock: () => DateTime(2026, 12, 22, 9)),
                const QuickActions(),
              ]),
            ),
          ),
        ),
      ),
    ));
    await t.pump();
    expect(find.textContaining('سێشەممە'), findsOneWidget);
    expect(find.textContaining('٢٢ی کانوونی یەکەم'), findsOneWidget);
    expect(find.textContaining('نیوەڕۆ'), findsOneWidget);
    expect(find.text('١٥٤,٠٠٠'), findsOneWidget);
    // تەنها دۆلارەکە کۆنە
    expect(find.textContaining('لەمەوبەر'), findsOneWidget);
    expect(find.text('نەخشە'), findsOneWidget);
    expect(find.text('فریاکەوتن'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
