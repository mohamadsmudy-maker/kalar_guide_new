import '../utils/db_errors.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/emergency_service.dart';
import 'cache_service.dart';

/// 🚑 Repository بۆ فریاکەوتن
class EmergencyServiceRepository {
  static SupabaseClient get _client => Supabase.instance.client;

  static Future<List<EmergencyService>> getAll() async {
    try {
      // 🚑 بێ ئینتەرنێتیش: دوایین لیستی هەڵگیراو
      final res = await CacheService.fetchList(
        'emergency_services_v1',
        () async => List<Map<String, dynamic>>.from(await _client
            .from('emergency_services')
            .select()
            .order('display_order') as List),
        keepFor: const Duration(days: 30),
      );

      return res
          .map((e) => EmergencyService.fromJson(
        Map<String, dynamic>.from(e as Map),
      ))
          .toList();
    } catch (e) {
      debugPrint('❌ getAll emergency error: $e');
      return [];
    }
  }

  static Future<List<EmergencyService>> getByCategory(
      String category) async {
    try {
      final res = await _client
          .from('emergency_services')
          .select()
          .eq('category', category)
          .order('display_order');

      return (res as List)
          .map((e) => EmergencyService.fromJson(
        Map<String, dynamic>.from(e as Map),
      ))
          .toList();
    } catch (e) {
      debugPrint('❌ getByCategory error: $e');
      return [];
    }
  }

  static Future<List<EmergencyService>> getImportant() async {
    try {
      final res = await _client
          .from('emergency_services')
          .select()
          .eq('is_important', true)
          .order('display_order');

      return (res as List)
          .map((e) => EmergencyService.fromJson(
        Map<String, dynamic>.from(e as Map),
      ))
          .toList();
    } catch (e) {
      debugPrint('❌ getImportant error: $e');
      return [];
    }
  }

  static Future<bool> addService(Map<String, dynamic> data) async {
    try {
      await _client.from('emergency_services').insert(data);
      return true;
    } catch (e) {
      debugPrint('❌ addService error: $e');
      return false;
    }
  }

  static Future<bool> updateService(
      String id, Map<String, dynamic> data) async {
    try {
      expectChanged(await _client
          .from('emergency_services')
          .update(data)
          .eq('id', id).select('id'));
      return true;
    } catch (e) {
      debugPrint('❌ updateService error: $e');
      return false;
    }
  }

  static Future<bool> deleteService(String id) async {
    try {
      expectChanged(await _client.from('emergency_services').delete().eq('id', id).select('id'));
      return true;
    } catch (e) {
      debugPrint('❌ deleteService error: $e');
      return false;
    }
  }
}