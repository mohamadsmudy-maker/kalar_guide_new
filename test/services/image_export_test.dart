import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kalar_guide_new/services/gallery/image_export.dart';

void main() {
  testWidgets('composite: logo stamp in the bottom-right corner, size kept, JPG out', (t) async {
    final photo = img.Image(width: 800, height: 600)..clear(img.ColorRgb8(40, 160, 60));
    final logo = File('assets/images/kalar.png').readAsBytesSync();

    final out = await t.runAsync(() => ImageExport.composite(img.encodePng(photo), logo));
    final dec = img.decodeJpg(out!)!;
    if (Platform.environment['SHOTS'] != null) File('${Platform.environment['SHOTS']}/wm_test.jpg').writeAsBytesSync(out);

    expect(dec.width, 800);
    expect(dec.height, 600);
    // گۆشەی سەرەوەی چەپ دەستی لێ نەدراوە
    final tl = dec.getPixel(20, 20);
    expect(tl.g, greaterThan(140));
    expect(tl.r, lessThan(70));
    // گۆشەی خوارەوەی ڕاست: کارتی تاریک + لۆگۆی شین
    final card = dec.getPixel(800 - 300, 600 - 30);
    expect(card.g, lessThan(120));
    var b = 0, g = 0;
    for (var y = 600 - 70; y < 600 - 25; y++) {
      for (var x = 800 - 72; x < 800 - 28; x++) {
        final p = dec.getPixel(x, y);
        b += p.b.toInt();
        g += p.g.toInt();
      }
    }
    expect(b, greaterThan(g));
  });

  testWidgets('composite: large photos are scaled down to maxSide', (t) async {
    final photo = img.Image(width: 4000, height: 1000);
    final logo = File('assets/images/kalar.png').readAsBytesSync();
    final out = await t.runAsync(() => ImageExport.composite(img.encodePng(photo), logo));
    final dec = img.decodeJpg(out!)!;
    expect(dec.width, ImageExport.maxSide);
    expect(dec.height, 512);
  });
}
