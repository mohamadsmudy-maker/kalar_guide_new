// lib/widgets/common/light_only.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/settings_provider.dart';
import '../../config/theme.dart';

/// ☀️ بۆ ئەو شاشانەی تەنها بۆ دۆخی ڕووناک دیزاین کراون (کارتی سپی، ڕەنگی
/// دیاریکراو). لە دۆخی تاریکدا بێ ئەمە دەقی ناو خانەکان سپی دەبوو لەسەر
/// پاشبنەمای سپی و نەدەخوێنرایەوە؛ ئێستا ئەو شاشانە هەمیشە ڕووناک دەمێننەوە.
class LightOnly extends StatelessWidget {
  const LightOnly({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.light) return child;
    TextTheme? text;
    try {
      text = context.read<SettingsProvider>().getLightTextTheme(AppTheme.baseTextTheme());
    } catch (_) {
      text = null;
    }
    return Theme(data: AppTheme.lightTheme(textTheme: text), child: child);
  }
}
