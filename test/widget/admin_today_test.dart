import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/config/theme.dart';
import 'package:kalar_guide_new/models/opening_hours.dart';
import 'package:kalar_guide_new/screens/admin/admin_incomplete_places.dart';
import 'package:kalar_guide_new/screens/admin/admin_today_card.dart';
import 'package:kalar_guide_new/services/admin_today_service.dart';
import 'package:kalar_guide_new/utils/db_errors.dart';
import 'package:kalar_guide_new/widgets/opening_hours_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _food = IncompletePlace(
    id: 7, name: 'چێشتخانەی شار', category: '', subCategory: 'چێشتخانەکان', noPhone: true, noHours: true);
const _bank =
    IncompletePlace(id: 8, name: 'بانکی کەلار', category: '', subCategory: 'بانک', noPhone: false, noHours: true);

const _rows = [
  {'id': 9, 'name': 'قوتابخانەی شۆڕش', 'category': 'پەروەردە', 'sub_category': 'قوتابخانە'},
  {'id': 7, 'name': 'چێشتخانەی شار', 'category': 'چێشتخانە', 'sub_category': 'چێشتخانەکان'},
  {'id': 8, 'name': 'بانکی کەلار', 'category': 'بانک', 'sub_category': 'بانک', 'phone': '0750'},
  {'id': 6, 'name': 'مزگەوتی گەورە', 'category': 'ئاینی', 'sub_category': 'مزگەوت'},
];

void main() {
  final now = DateTime(2026, 12, 23, 12);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> card(WidgetTester t, TodaySnapshot s, {void Function(Widget)? onOpen, double scale = 1}) async {
    t.view.physicalSize = const Size(360, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme(),
      builder: (c, w) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminTodayCard(now: now, loader: () async => s, onOpen: (w) async => onOpen?.call(w)),
        ),
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('کارە ماوەکان دەژمێرێت و دێڕەکە شاشەی خۆی دەکاتەوە', (t) async {
    Widget? opened;
    await card(
      t,
      TodaySnapshot(
        dutyNights: const {},
        fuel: (at: now, exists: true),
        currency: (at: now.subtract(const Duration(days: 29)), exists: true),
        oldComplaints: 0,
        newsLoaded: true,
        lastNews: now,
        places: const [_food],
      ),
      onOpen: (w) => opened = w,
    );
    expect(find.text('٣ کار ماوە'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('today-places')));
    expect(opened, isA<AdminIncompletePlacesScreen>());
  });

  testWidgets('داتای نەهاتوو هەرگیز وەک «هەمووی تەواوە» پیشان نادرێت', (t) async {
    await card(t, TodaySnapshot(oldComplaints: 0, newsLoaded: true, lastNews: now, places: const []));
    expect(find.text('هەموو کارەکانی ئەمڕۆ تەواون'), findsNothing);
    expect(find.text('هەندێک زانیاری نەهات'), findsOneWidget);
  });

  testWidgets('هیچ نەهات → پەیامی ئینتەرنێت، بێ دێڕ', (t) async {
    await card(t, const TodaySnapshot());
    expect(find.textContaining('ئینتەرنێتەکەت'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('نووسینی گەورە لە شاشەی بچووکدا ناشکێت', (t) async {
    await card(t, const TodaySnapshot(dutyNights: {}, places: [_food, _bank]), scale: 1.6);
    expect(t.takeException(), isNull);
  });

  group('شوێنە ناتەواوەکان', () {
    late List<Map<String, dynamic>> places;
    (Object, String?, OpeningHours?)? saved;
    Object? failure;

    Future<void> screen(WidgetTester t) async {
      t.view.physicalSize = const Size(400, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      places = List.of(_rows);
      saved = null;
      failure = null;
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme(),
        home: AdminIncompletePlacesScreen(
          loader: () async => List.of(places),
          saver: (id, {phone, hours}) async {
            if (failure != null) throw failure!;
            saved = (id, phone, hours);
            places.removeWhere((p) => p['id'] == id);
          },
        ),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('ژمارەی کوردی پاشەکەوت دەکرێت، ئامانج زیاد دەکات و شوێنەکە لادەچێت', (t) async {
      await screen(t);
      expect(find.text('بانکی کەلار'), findsNothing); // تەلەفۆنی هەیە
      expect(find.text('مزگەوتی گەورە'), findsNothing); // تەلەفۆنی پێویست نییە
      // چێشتخانە پێش قوتابخانە
      expect(t.getTopLeft(find.text('چێشتخانەی شار')).dy,
          lessThan(t.getTopLeft(find.text('قوتابخانەی شۆڕش')).dy));
      await t.tap(find.text('چێشتخانەی شار'));
      await t.pumpAndSettle();
      expect(find.byType(OpeningHoursEditor), findsNothing);
      await t.enterText(find.byKey(const ValueKey('place-phone')), '٠٧٥٠ ١٢٣ ٤٥٦٧');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('place-save')));
      await t.pumpAndSettle();
      expect(saved, (7, '07501234567', null));
      expect(find.text('چێشتخانەی شار'), findsNothing);
      expect(find.textContaining('١ لە ٥'), findsOneWidget);
    });

    testWidgets('ژمارەی هەڵە و هەڵەی داتابەیس: پەنجەرەکە و دەقەکە دەمێننەوە', (t) async {
      await screen(t);
      await t.tap(find.text('چێشتخانەی شار'));
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('place-phone'));
      await t.enterText(field, 'abc');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('place-save')));
      await t.pumpAndSettle();
      expect(find.text('ژمارەکە دروست نییە'), findsOneWidget);

      failure = const NoRowsChanged();
      await t.enterText(field, '07501234567');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('place-save')));
      await t.pumpAndSettle();
      expect(find.textContaining('دەسەڵاتی ئەم کارەت نییە'), findsOneWidget);
      expect(find.text('07501234567'), findsOneWidget);
      expect(await AdminToday.placesDoneToday(), 0);
    });

    testWidgets('لابردن لە لیست هیچ نانێرێت و ناژمێردرێت', (t) async {
      await screen(t);
      await t.tap(find.text('چێشتخانەی شار'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('place-skip')));
      await t.tap(find.byKey(const ValueKey('place-skip')));
      await t.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('چێشتخانەی شار'), findsNothing);
      expect(await AdminToday.placesDoneToday(), 0);
    });
  });
}
