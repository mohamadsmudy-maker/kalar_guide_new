// یارمەتیدەری ناوخۆیی پەیام و پەنجەرەکان: دەق و ئایکۆن لە ویجێتە کۆنەکان دەردەهێنێت
import 'package:flutter/material.dart';

/// ئیمۆجی سەرەتا/کۆتایی دەق — ئایکۆنەکە جێگای دەگرێتەوە
final RegExp _edgeEmoji = RegExp(
  r'^[\s\u2600-\u27BF\u2B00-\u2BFF\u231A-\u23FF\uFE0F\u200D\u{1F000}-\u{1FAFF}]+'
  r'|[\s\u2600-\u27BF\u2B00-\u2BFF\u231A-\u23FF\uFE0F\u200D\u{1F000}-\u{1FAFF}]+$',
  unicode: true,
);

String stripEdgeEmoji(String s) {
  final out = s.replaceAll(_edgeEmoji, '');
  return out.isEmpty ? s : out;
}

/// `Text`، `Row([Icon, Text])` و هاوشێوەکانیان → (دەق، ئایکۆن).
/// ئەگەر شتێکی نەناسراوی تێدا بێت `text` دەبێتە null و ویجێتەکە وەک خۆی بەکاردێت.
({Text? text, Icon? icon}) flattenLabel(Widget? w) {
  if (w is Text && w.data != null) return (text: w, icon: null);
  if (w is Icon) return (text: null, icon: w);
  if (w is Directionality) return flattenLabel(w.child);
  if (w is Flexible) return flattenLabel(w.child); // Expanded ـیش
  if (w is Container) return flattenLabel(w.child);
  if (w is Row) {
    Text? text;
    Icon? icon;
    for (final c in w.children) {
      if (c is SizedBox && c.child == null) continue;
      final r = flattenLabel(c);
      if (r.text == null && r.icon == null) return (text: null, icon: null);
      if (r.text != null && text != null) return (text: null, icon: null);
      text ??= r.text;
      icon ??= r.icon;
    }
    return (text: text, icon: icon);
  }
  return (text: null, icon: null);
}
