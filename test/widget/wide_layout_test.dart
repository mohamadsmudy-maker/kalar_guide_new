import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/widgets/common/wide_screen_frame.dart';
import 'package:kalar_guide_new/widgets/common/wide_tile_grid.dart';

ThemeData _theme() => ThemeData(
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: WidePageTransitionsBuilder(),
      }),
    );

class _Wide extends StatelessWidget implements WidePage {
  const _Wide();
  @override
  Widget build(BuildContext c) => Scaffold(body: Text('w=${MediaQuery.sizeOf(c).width.round()}'));
}

class _Full extends StatelessWidget implements FullWidthPage {
  const _Full();
  @override
  Widget build(BuildContext c) => Scaffold(body: Text('w=${MediaQuery.sizeOf(c).width.round()}'));
}

Future<double> _pageWidth(WidgetTester tester, Size size, {bool wide = false, bool full = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(
    navigatorKey: key,
    theme: _theme(),
    home: const Scaffold(body: Text('home')),
  ));
  key.currentState!.push(MaterialPageRoute(
    builder: (c) => full ? const _Full() : wide ? const _Wide() : Scaffold(body: Text('w=${MediaQuery.sizeOf(c).width.round()}')),
  ));
  await tester.pumpAndSettle();
  final t = tester.widget<Text>(find.textContaining('w='));
  return double.parse(t.data!.substring(2));
}

void main() {
  testWidgets('کۆمپیوتەر: پەڕەکان لە ناوەڕاست بە پانی دیاریکراو', (tester) async {
    expect(await _pageWidth(tester, const Size(1600, 900)), WideLayout.pageWidth);
    expect(tester.takeException(), isNull);
  });

  testWidgets('مۆبایل: پەڕەکان هەموو پانییەکە دەگرن', (tester) async {
    expect(await _pageWidth(tester, const Size(400, 800)), 400);
  });

  testWidgets('کۆمپیوتەر: داشبۆرد (WidePage) پانترە', (tester) async {
    expect(await _pageWidth(tester, const Size(1600, 900), wide: true), WideLayout.widePageWidth);
  });

  testWidgets('تۆڕی کارت: لە شاشەی پان چەند ستوونێک', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: WideTileGrid(tiles: [
            for (var i = 0; i < 6; i++)
              WideTile(icon: Icons.star, color: Colors.blue, title: 't$i', subtitle: 's', onTap: () {}, badge: i),
          ]),
        ),
      ),
    ));
    final a = tester.getTopLeft(find.text('t0'));
    final b = tester.getTopLeft(find.text('t1'));
    expect(a.dy, b.dy); // هەمان ڕیز
    expect(tester.takeException(), isNull);
  });

  testWidgets('کۆمپیوتەر: نەخشە (FullWidthPage) هەموو پانییەکە دەگرێت', (tester) async {
    expect(await _pageWidth(tester, const Size(1600, 900), full: true), 1600);
  });
}
