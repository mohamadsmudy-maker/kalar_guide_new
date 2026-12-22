import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/tr.dart';

/// RLS ڕێگەی نەدا: update/delete هیچ ڕیزێکی نەگۆڕی (بێ هەڵە لە سێرڤەرەوە)
class NoRowsChanged implements Exception {
  const NoRowsChanged();
  @override
  String toString() => 'NoRowsChanged';
}

/// بۆ update/delete ـەکان: `.select('id')` لە کۆتایی زیاد بکە و ئەنجامەکە بدە بەمە.
/// ئەگەر هیچ ڕیزێک نەگۆڕا (RLS)، هەڵە فڕێدەدات لە جیاتی «سەرکەوتوو» ی درۆ.
List<dynamic> expectChanged(Object? rows) {
  if (rows is List && rows.isNotEmpty) return rows;
  throw const NoRowsChanged();
}

/// پەیامی ڕوون بۆ بەکارهێنەر لە جیاتی دەقی تەکنیکی PostgrestException
/// سێرڤەر دوای ٨ هەوڵی هەڵە بۆ ١٥ خولەک ڕایدەگرێت (app_login، verify_vendor_code)
bool isTooManyAttempts(Object e) =>
    e is PostgrestException && e.message.contains('too_many_attempts');

String friendlyDbError(Object e) {
  final denied = e is NoRowsChanged ||
      (e is PostgrestException && (e.code == '42501' || e.message.contains('row-level security')));
  if (denied) {
    return tr('دەسەڵاتی ئەم کارەت نییە. تکایە لە هەژمارەکەت دەربچۆ و دووبارە بچۆرە ژوورەوە.');
  }
  if (e is PostgrestException) return trf('هەڵە: {0}', [e.message]);
  return trf('هەڵە: {0}', [e]);
}
