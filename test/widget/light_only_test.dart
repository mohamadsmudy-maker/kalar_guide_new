import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/widgets/common/light_only.dart';

void main() {
  testWidgets('light-only screens stay light inside a dark app', (t) async {
    Brightness? seen;
    await t.pumpWidget(MaterialApp(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: ThemeMode.dark,
      home: LightOnly(child: Builder(builder: (c) {
        seen = Theme.of(c).brightness;
        return const SizedBox();
      })),
    ));
    expect(seen, Brightness.light);
  });
}
