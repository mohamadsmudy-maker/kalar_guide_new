import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// پێشبینینی وێنەیەکی هەڵبژێردراو (image_picker).
/// لە وێبدا `path` لینکێکی blob ـە، بۆیە Image.file کار ناکات.
Widget pickedImage(
  String path, {
  BoxFit? fit,
  double? width,
  double? height,
  int? cacheWidth,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  if (kIsWeb) {
    return Image.network(path,
        fit: fit, width: width, height: height, cacheWidth: cacheWidth, errorBuilder: errorBuilder);
  }
  return Image.file(File(path),
      fit: fit, width: width, height: height, cacheWidth: cacheWidth, errorBuilder: errorBuilder);
}
