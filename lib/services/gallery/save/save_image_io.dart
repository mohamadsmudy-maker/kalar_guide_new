import 'dart:typed_data';

import 'package:gal/gal.dart';

/// 📱 ئەندرۆید/iOS: وێنە دەچێتە Gallery ـی مۆبایل
Future<bool> saveImageBytes(Uint8List bytes, String name) async {
  if (!await Gal.hasPermission()) {
    if (!await Gal.requestPermission()) return false;
  }
  await Gal.putImageBytes(bytes, name: name);
  return true;
}
