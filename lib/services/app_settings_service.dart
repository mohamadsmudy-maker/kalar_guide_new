// lib/services/app_settings_service.dart
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// ⚙️ ڕێکخستنە گشتییەکانی ئەپ (Supabase: app_settings) — ئەدمین دەیانگۆڕێت
class AppSettingsService {
  AppSettingsService._();

  static const String placeSuggestions = 'place_suggestions_enabled';

  /// لینکی کەناڵی یوتیووبی ئەپ (بۆ دوگمەی «سەبسکرایب» لە بەشی ڤیدیۆ)
  static const String youtubeChannel = 'youtube_channel_url';

  static final Map<String, Object?> _cache = {};

  /// true/false؛ ئەگەر خشتەکە نەبوو یان هەڵە ڕوویدا → [fallback]
  static Future<bool> isOn(String key, {bool fallback = false, bool refresh = false}) async {
    if (!refresh && _cache.containsKey(key)) return _cache[key] == true;
    try {
      final row = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', key)
          .maybeSingle();
      final on = row?['value'] == true;
      _cache[key] = on;
      return on;
    } catch (e) {
      debugPrint('⚠️ app_settings $key: $e');
      return fallback;
    }
  }

  /// تەنها ئەدمین (RLS). true = پاشەکەوت کرا
  static Future<bool> set(String key, bool on) async {
    try {
      await Supabase.instance.client.from('app_settings').upsert({
        'key': key,
        'value': on,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      _cache[key] = on;
      return true;
    } catch (e) {
      debugPrint('⚠️ app_settings set $key: $e');
      return false;
    }
  }

  /// دەقێک (بۆ نموونە لینک)؛ '' ئەگەر نەبوو
  static Future<String> getString(String key, {bool refresh = false}) async {
    if (!refresh && _cache.containsKey(key)) return '${_cache[key] ?? ''}';
    try {
      final row = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', key)
          .maybeSingle();
      final v = row?['value'];
      final s = v is String ? v.trim() : '';
      _cache[key] = s;
      return s;
    } catch (e) {
      debugPrint('⚠️ app_settings $key: $e');
      return '';
    }
  }

  /// تەنها ئەدمین (RLS). true = پاشەکەوت کرا
  static Future<bool> setString(String key, String value) async {
    try {
      await Supabase.instance.client.from('app_settings').upsert({
        'key': key,
        'value': value.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      _cache[key] = value.trim();
      return true;
    } catch (e) {
      debugPrint('⚠️ app_settings set $key: $e');
      return false;
    }
  }
}
