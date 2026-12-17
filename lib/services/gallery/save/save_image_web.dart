import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// 🌐 وێب: فایلەکە داگیرێت (download)
Future<bool> saveImageBytes(Uint8List bytes, String name) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/jpeg'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = '$name.jpg'
    ..style.display = 'none';
  web.document.body?.append(a);
  a.click();
  a.remove();
  Future.delayed(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
  return true;
}
