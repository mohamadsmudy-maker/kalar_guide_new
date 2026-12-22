// lib/services/ticker_service.dart
import '../utils/db_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NewsTicker {
  final int id;
  final String textKu;
  final String textAr;
  final String textEn;
  final String textFa;
  final bool isActive;
  final int displayOrder;

  /// null = بێ کۆتایی
  final DateTime? expiresAt;

  const NewsTicker({
    required this.id,
    required this.textKu,
    required this.textAr,
    required this.textEn,
    required this.textFa,
    required this.isActive,
    required this.displayOrder,
    this.expiresAt,
  });

  factory NewsTicker.fromMap(Map<String, dynamic> m) => NewsTicker(
        id: m['id'] as int,
        textKu: (m['text_ku'] as String?) ?? '',
        textAr: (m['text_ar'] as String?) ?? '',
        textEn: (m['text_en'] as String?) ?? '',
        textFa: (m['text_fa'] as String?) ?? '',
        isActive: (m['is_active'] as bool?) ?? true,
        displayOrder: (m['display_order'] as int?) ?? 0,
        expiresAt: DateTime.tryParse('${m['expires_at']}')?.toLocal(),
      );

  bool isExpired([DateTime? now]) {
    final end = expiresAt;
    return end != null && !end.isAfter(now ?? DateTime.now());
  }

  String textFor(String lang) {
    switch (lang) {
      case 'ar':
        return textAr.isNotEmpty ? textAr : textKu;
      case 'en':
        return textEn.isNotEmpty ? textEn : textKu;
      case 'fa':
        return textFa.isNotEmpty ? textFa : textKu;
      default:
        return textKu;
    }
  }
}

class TickerService {
  static final _db = Supabase.instance.client;

  /// هەڵەی تۆڕ فڕێ دەدات (نەک لیستی بەتاڵ)، تاکو توڵەکە لە کاتی
  /// پچڕانی ئینتەرنێتدا ون نەبێت
  static Future<List<NewsTicker>> fetchActive() async {
    final res = await _db
        .from('news_tickers')
        .select()
        .eq('is_active', true)
        .order('display_order')
        .order('created_at');
    return (res as List)
        .map((e) => NewsTicker.fromMap(e as Map<String, dynamic>))
        // ئەدمین هەواڵی بەسەرچووش دەخوێنێتەوە، بەڵام نابێت لە بارەکەدا بێت
        .where((t) => !t.isExpired())
        .toList();
  }

  static Future<List<NewsTicker>> fetchAll() async {
    final res = await _db
        .from('news_tickers')
        .select()
        .order('display_order')
        .order('created_at');
    return (res as List)
        .map((e) => NewsTicker.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> upsert(Map<String, dynamic> data) async {
    if (data.containsKey('id')) {
      final id = data['id'] as int;
      final payload = Map<String, dynamic>.from(data)..remove('id');
      expectChanged(await _db.from('news_tickers').update(payload).eq('id', id).select('id'));
    } else {
      await _db.from('news_tickers').insert(data);
    }
  }

  static Future<void> delete(int id) async {
    expectChanged(await _db.from('news_tickers').delete().eq('id', id).select('id'));
  }

  static Future<void> setActive(int id, {required bool active}) async {
    expectChanged(await _db
        .from('news_tickers')
        .update({'is_active': active})
        .eq('id', id).select('id'));
  }
}
