// lib/services/lost_found_service.dart
import '../utils/db_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 🔎 بابەتێکی ونبوو یان دۆزراوە (مایگرەیشنی ٣٢)
class LostItem {
  const LostItem({
    this.id,
    required this.kind,
    this.category = 'other',
    required this.title,
    this.description = '',
    this.place = '',
    this.imageUrl = '',
    this.contactPhone = '',
    this.itemDate,
    this.status = 'open',
    this.createdAt,
  });

  final int? id;

  /// `lost` یان `found`
  final String kind;
  final String category;
  final String title;
  final String description;
  final String place;
  final String imageUrl;
  final String contactPhone;
  final DateTime? itemDate;

  /// `open` یان `resolved` (گەڕێندرایەوە بۆ خاوەنەکەی)
  final String status;
  final DateTime? createdAt;

  bool get resolved => status == 'resolved';

  factory LostItem.fromMap(Map<String, dynamic> m) => LostItem(
        id: (m['id'] as num?)?.toInt(),
        kind: '${m['kind'] ?? 'lost'}',
        category: '${m['category'] ?? 'other'}',
        title: '${m['title'] ?? ''}',
        description: '${m['description'] ?? ''}',
        place: '${m['place'] ?? ''}',
        imageUrl: '${m['image_url'] ?? ''}',
        contactPhone: '${m['contact_phone'] ?? ''}',
        itemDate: DateTime.tryParse('${m['item_date'] ?? ''}'),
        status: '${m['status'] ?? 'open'}',
        createdAt: DateTime.tryParse('${m['created_at'] ?? ''}')?.toLocal(),
      );

  Map<String, dynamic> toRow() => {
        'kind': kind,
        'category': category,
        'title': title.trim(),
        'description': description.trim().isEmpty ? null : description.trim(),
        'place': place.trim().isEmpty ? null : place.trim(),
        'image_url': imageUrl.trim().isEmpty ? null : imageUrl.trim(),
        'contact_phone': contactPhone.trim().isEmpty ? null : contactPhone.trim(),
        'item_date': itemDate == null
            ? null
            : '${itemDate!.year.toString().padLeft(4, '0')}-${itemDate!.month.toString().padLeft(2, '0')}-${itemDate!.day.toString().padLeft(2, '0')}',
        'status': status,
      };
}

/// پۆلەکان: کلیل ← ناوی کوردی
const Map<String, String> lostCategories = {
  'documents': 'بەڵگەنامە',
  'phone': 'مۆبایل',
  'keys': 'کلیل',
  'wallet': 'جزدان',
  'bag': 'جانتا',
  'jewelry': 'زێڕ و خشڵ',
  'animal': 'ئاژەڵ',
  'other': 'شتی تر',
};

class LostFoundService {
  LostFoundService._();

  static SupabaseClient get _db => Supabase.instance.client;

  static Future<List<LostItem>> list() async {
    final rows = await _db.from('lost_items').select().order('created_at', ascending: false).limit(200) as List;
    return [for (final r in rows) LostItem.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  /// ئەدمین یان بەڕێوەبەری بەشەکە؟
  static Future<bool> canManage() async {
    try {
      return await _db.rpc('app_can_manage_lost_found') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> save(LostItem item) async {
    final row = item.toRow();
    if (item.id == null) {
      await _db.from('lost_items').insert(row);
    } else {
      expectChanged(await _db.from('lost_items').update(row).eq('id', item.id!).select('id'));
    }
  }

  static Future<void> delete(int id) async =>
      expectChanged(await _db.from('lost_items').delete().eq('id', id).select('id'));
}
