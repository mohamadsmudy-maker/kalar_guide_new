import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/screens/admin/admin_incomplete_places.dart';
import 'package:kalar_guide_new/screens/stores/correct_place_sheet.dart';
import 'package:kalar_guide_new/services/place_correction_service.dart';
import 'package:kalar_guide_new/widgets/common/filter_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const place = {
    'id': 7,
    'name': 'دەرمانخانەی ژیان',
    'phone': '',
    'address': 'کەلار',
  };

  test('تەنها خانە گۆڕاوەکان دەژمێردرێن', () {
    expect(
      PlaceCorrectionService.changes(place, {
        'name': 'دەرمانخانەی ژیان ',
        'phone': '07701112233',
        'address': null,
      }),
      {'phone': '07701112233'},
    );
  });

  test('چی لە شوێنێک کەمە', () {
    expect(missingInPlace(place), ['phone', 'image', 'location', 'category']);
    expect(
      missingInPlace({
        'phone': '1',
        'logo': 'x',
        'latitude': 34.6,
        'longitude': '45.3',
        'category': 'تەندروستی',
      }),
      isEmpty,
    );
  });

  Future<List<Object?>> open(WidgetTester t, {String result = 'ok'}) async {
    final sent = <Object?>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => CorrectPlaceSheet(
                place: place,
                sender: (changed, note) async {
                  sent.addAll([changed, note]);
                  return result;
                },
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return sent;
  }

  Future<void> send(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const ValueKey('correct-send')));
    await t.tap(find.byKey(const ValueKey('correct-send')));
    await t.pumpAndSettle();
  }

  testWidgets('بێ گۆڕین نانێردرێت، ژمارەی هەڵە ڕەت دەکرێتەوە', (t) async {
    final sent = await open(t);
    await send(t);
    expect(find.text('هیچ شتێکت نەگۆڕیوە'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('correct-phone')), '١');
    await send(t);
    expect(find.text('ژمارەی مۆبایل دروست نییە'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('ژمارەی کوردی دەبێتە لاتینی و دەنێردرێت', (t) async {
    final sent = await open(t);
    await t.enterText(
        find.byKey(const ValueKey('correct-phone')), '٠٧٧٠١١١٢٢٣٣');
    await t.tap(find.byKey(const ValueKey('place-closed')));
    await send(t);
    expect(sent, [
      {'phone': '07701112233'},
      PlaceCorrectionService.closedNote,
    ]);
    expect(find.byType(CorrectPlaceSheet), findsNothing);
    expect(find.textContaining('سوپاس!'), findsOneWidget);
  });

  testWidgets('کاتێک ناچێت فۆرمەکە و نووسینەکە دەمێننەوە', (t) async {
    await open(t, result: 'error');
    await t.enterText(
        find.byKey(const ValueKey('correct-phone')), '07701112233');
    await send(t);
    expect(find.text('07701112233'), findsOneWidget);
    expect(find.textContaining('ئینتەرنێتەکەت بپشکنە'), findsOneWidget);
  });

  testWidgets('لیستی ناتەواو بەپێی جۆری کەمی', (t) async {
    await t.pumpWidget(MaterialApp(
      home: AdminIncompletePlacesScreen(
        loader: () async => [
          {...place, 'category': 'تەندروستی'},
          {'id': 8, 'name': 'پارکی شار', 'phone': '1', 'category': 'گەشت'},
        ],
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('دەرمانخانەی ژیان'), findsOneWidget);
    expect(find.text('پارکی شار'), findsNothing);
    expect(find.text('١ لە ٢ شوێن تەواون'), findsOneWidget);
    await t.tap(find.widgetWithText(FilterPill, 'وێنە'));
    await t.pumpAndSettle();
    expect(find.text('پارکی شار'), findsOneWidget);
  });
}
