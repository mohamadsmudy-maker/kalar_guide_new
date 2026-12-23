import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';

/// 🔍 خانەی گەڕانی هاوبەش — یەک شێوە و یەک بەرزی لە هەموو پەڕەکاندا.
///
/// دوگمەی سڕینەوە خۆی دەردەکەوێت کاتێک نووسین هەیە، بۆیە شاشەکە پێویستی بە
/// `setState` ی تایبەت نییە بۆی.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    final accent = AppColors.primaryOf(context);
    final secondary = AppColors.textSecondaryOf(context);
    final line = AppColors.borderOf(context);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimaryOf(context),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintMaxLines: 1,
          hintStyle: TextStyle(fontSize: 14, color: secondary),
          prefixIcon: Icon(Icons.search_rounded, size: 22, color: accent),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: tr('سڕینەوەی گەڕان'),
                  icon: Icon(Icons.close_rounded, size: 20, color: secondary),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          filled: true,
          fillColor: AppColors.surfaceOf(context),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: border(line),
          enabledBorder: border(line),
          focusedBorder: border(accent, 1.6),
        ),
      ),
    );
  }
}
