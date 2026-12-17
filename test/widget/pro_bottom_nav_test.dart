import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/widgets/pro_bottom_nav.dart';

void main() {
  const items = [
    ProNavItem(label: 'A', icon: Icons.home_outlined, activeIcon: Icons.home),
    ProNavItem(label: 'B', icon: Icons.map_outlined, activeIcon: Icons.map),
    ProNavItem(label: 'C', icon: Icons.star_outline, activeIcon: Icons.star),
  ];

  Future<List<int>> pump(WidgetTester t, {required VoidCallback onBody}) async {
    final taps = <int>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        extendBody: true,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onBody,
          child: const SizedBox.expand(),
        ),
        bottomNavigationBar:
            ProBottomNav(currentIndex: 0, onTap: taps.add, items: items),
      ),
    ));
    return taps;
  }

  testWidgets('tapping a tab reports its index', (t) async {
    final taps = await pump(t, onBody: () {});
    await t.tap(find.text('C'));
    await t.pumpAndSettle();
    expect(taps, [2]);
  });

  testWidgets('the active tab keeps its label and is marked selected', (t) async {
    await pump(t, onBody: () {});
    expect(find.text('A'), findsOneWidget);
    bool selected(String label) => t
        .widget<Semantics>(find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == label))
        .properties
        .selected!;
    expect(selected('A, 1/3'), isTrue);
    expect(selected('B, 2/3'), isFalse);
  });
}
