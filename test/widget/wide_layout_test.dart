import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/widgets/common/wide_screen_frame.dart';

ThemeData _theme() => ThemeData(
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: WidePageTransitionsBuilder(),
      }),
    );

Future<double> _pageWidth(WidgetTester tester, Size size) async {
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
    builder: (c) => Scaffold(body: Text('w=${MediaQuery.sizeOf(c).width.round()}')),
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
}
