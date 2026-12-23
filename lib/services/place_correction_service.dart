import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/db_errors.dart';
import 'auth_service.dart';

/// ✏️ هاوڵاتی زانیاریی هەڵە یان کەمی شوێنێک ڕاست دەکاتەوە.
///
/// ڕاستکردنەوەکە لە `place_suggestions` بە `dukan_id` ـەوە تۆمار دەکرێت و
/// تەنها ئەدمین جێبەجێی دەکات (مایگرەیشنی ٤٧).
class PlaceCorrectionService {
  PlaceCorrectionService._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// ئەو خانانەی دەگۆڕدرێن
  static const fields = ['name', 'phone', 'address'];

  /// تێبینیی ئامادە کاتێک هاوڵاتی دەڵێت شوێنەکە نەماوە
  static const closedNote = 'داخراوە یان نەماوە';

  static String _text(Object? v) => (v ?? '').toString().trim();

  /// تەنها ئەو خانانەی پڕکراونەتەوە و لەگەڵ ئێستای شوێنەکە جیاوازن
  static Map<String, String> changes(
    Map<String, dynamic> place,
    Map<String, dynamic> suggested,
  ) =>
      {
        for (final f in fields)
          if (_text(suggested[f]).isNotEmpty &&
              _text(suggested[f]) != _text(place[f]))
            f: _text(suggested[f]),
      };

  /// 'ok' | 'login' | 'refused' | 'error'
  static Future<String> send(
    Map<String, dynamic> place,
    Map<String, String> changed, {
    String? note,
  }) async {
    if (!AuthSessionManager.isLoggedIn) return 'login';
    try {
      await _db.from('place_suggestions').insert({
        'dukan_id': int.parse('${place['id']}'),
        'name': changed['name'] ?? _text(place['name']),
        'phone': changed['phone'],
        'address': changed['address'],
        'note': note,
      });
      return 'ok';
    } on PostgrestException {
      // RLS: تایبەتمەندییەکە کوژاوەتەوە یان ١٠ پێشنیاری چاوەڕوانی هەیە
      return 'refused';
    } catch (_) {
      return 'error';
    }
  }

  /// ئەدمین: گۆڕانکارییەکان لە شوێنەکەدا تۆمار دەکات
  static Future<void> apply(Object placeId, Map<String, String> changed) async {
    if (changed.isEmpty) return;
    expectChanged(
        await _db.from('dukan').update(changed).eq('id', placeId).select('id'));
  }
}
