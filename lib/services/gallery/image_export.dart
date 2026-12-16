import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';

import '../../l10n/tr.dart';
import 'save/save_image_io.dart' if (dart.library.js_interop) 'save/save_image_web.dart' as saver;

/// 🖼️ وێنەی گەلەری بە لۆگۆی ئەپەوە: داگرتن و هاوبەشکردن
///
/// وێنەکە دادەبەزێت، لۆگۆ + «ڕێبەری کەلار» لە گۆشەی خوارەوە دادەنرێت و وەک JPG
/// دەردەچێت. ڕووبەری گەورە بچووک دەکرێتەوە بۆ [maxSide] (خێراتر و بچووکتر).
class ImageExport {
  ImageExport._();

  static const int maxSide = 2048;
  static const String logoAsset = 'assets/images/kalar.png';

  static Future<Uint8List> _download(String url) async {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200 || r.bodyBytes.isEmpty) {
      throw Exception('HTTP ${r.statusCode}');
    }
    return r.bodyBytes;
  }

  static Future<ui.Image> _decode(Uint8List bytes, {int? maxSide}) async {
    final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buf);
    int? tw, th;
    if (maxSide != null && (desc.width > maxSide || desc.height > maxSide)) {
      if (desc.width >= desc.height) {
        tw = maxSide;
      } else {
        th = maxSide;
      }
    }
    final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  /// وێنەی ئامادە بە لۆگۆوە (JPG)
  static Future<Uint8List> watermarked(String url) async {
    final logo = (await rootBundle.load(logoAsset)).buffer.asUint8List();
    return composite(await _download(url), logo);
  }

  /// وێنە + لۆگۆ → JPG (بێ تۆڕ؛ بۆ تاقیکردنەوەش)
  static Future<Uint8List> composite(Uint8List photoBytes, Uint8List logoBytes) async {
    final photo = await _decode(photoBytes, maxSide: maxSide);
    final w = photo.width, h = photo.height;
    final short = w < h ? w : h;
    final logoSize = (short * 0.085).clamp(40.0, 150.0);
    final logo = await _decode(logoBytes, maxSide: (logoSize * 2).round());

    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawImage(photo, Offset.zero, Paint()..filterQuality = FilterQuality.high);
    _stamp(c, logo, Size(w.toDouble(), h.toDouble()), logoSize);
    final out = await rec.endRecording().toImage(w, h);
    final raw = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
    photo.dispose();
    logo.dispose();
    out.dispose();
    if (raw == null) throw Exception('encode');
    final args = _Raw(raw.buffer.asUint8List(), w, h);
    return kIsWeb ? _encodeJpg(args) : compute(_encodeJpg, args);
  }

  /// نیشانەی ئەپ: کارتێکی نیوە-ڕوون لە گۆشەی خوارەوەی ڕاست (لۆگۆ + ناو)
  static void _stamp(Canvas c, ui.Image logo, Size size, double l) {
    final pad = l * 0.22;
    final text = TextPainter(
      text: TextSpan(
        text: 'ڕێبەری کەلار',
        style: TextStyle(
          fontFamily: 'Rabar',
          color: Colors.white,
          fontSize: l * 0.36,
          fontWeight: FontWeight.w800,
          shadows: const [Shadow(blurRadius: 3, color: Colors.black54)],
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final cardW = pad + l + pad * 0.9 + text.width + pad * 1.2;
    final cardH = l + pad * 2 * 0.7;
    final margin = l * 0.3;
    final rect = Rect.fromLTWH(size.width - cardW - margin, size.height - cardH - margin, cardW, cardH);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(cardH * 0.28));
    c.drawRRect(rr, Paint()..color = const Color(0x66000000));
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (l * 0.02).clamp(1.0, 3.0)
          ..color = const Color(0x40FFFFFF));
    // لۆگۆ لای ڕاست (RTL)، ناو لای چەپی لۆگۆ
    final logoRect = Rect.fromLTWH(rect.right - pad - l, rect.top + (cardH - l) / 2, l, l);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(logoRect, Radius.circular(l * 0.12)));
    c.drawImageRect(logo, Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()), logoRect,
        Paint()..filterQuality = FilterQuality.high);
    c.restore();
    text.paint(c, Offset(logoRect.left - pad * 0.9 - text.width, rect.top + (cardH - text.height) / 2));
  }

  static String fileName() => 'kalar_guide_${DateTime.now().millisecondsSinceEpoch}';

  /// 📤 هاوبەشکردن بە لۆگۆوە
  static Future<void> share(String url, String title) async {
    final bytes = await watermarked(url);
    final name = fileName();
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: '$name.jpg', mimeType: 'image/jpeg')],
      text: '${tr(title)}\n\n${tr('گەلەری کەلار')} • ${tr('ئەپی ڕێبەری کەلار')}',
      fileNameOverrides: ['$name.jpg'],
    );
  }

  /// 💾 داگرتن بە لۆگۆوە → Gallery ـی مۆبایل / download لە وێب. false = ڕێگەپێنەدرا
  static Future<bool> save(String url) async {
    final bytes = await watermarked(url);
    return saver.saveImageBytes(bytes, fileName());
  }
}

class _Raw {
  final Uint8List rgba;
  final int w, h;
  const _Raw(this.rgba, this.w, this.h);
}

Uint8List _encodeJpg(_Raw r) {
  final im = img.Image.fromBytes(width: r.w, height: r.h, bytes: r.rgba.buffer, numChannels: 4);
  return img.encodeJpg(im, quality: 90);
}
