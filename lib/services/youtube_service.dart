// lib/services/youtube_service.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// زانیاری ڤیدیۆیەکی یوتیووب (لە oEmbed)
@immutable
class YoutubeMeta {
  const YoutubeMeta({required this.title, this.channel = '', this.channelUrl = '', this.thumbnail = ''});

  final String title;
  final String channel;
  final String channelUrl;
  final String thumbnail;

  factory YoutubeMeta.fromOembed(Map<String, dynamic> j) => YoutubeMeta(
        title: '${j['title'] ?? ''}'.trim(),
        channel: '${j['author_name'] ?? ''}'.trim(),
        channelUrl: '${j['author_url'] ?? ''}'.trim(),
        thumbnail: '${j['thumbnail_url'] ?? ''}'.trim(),
      );
}

/// 🎬 یارمەتیدەرەکانی یوتیووب: ناسینەوەی لینک، وێنۆچکە، و هێنانی ناونیشان
///
/// ڤیدیۆکان لەسەر کەناڵی یوتیووب دەمێننەوە؛ ئەپەکە تەنها لینک و وێنۆچکە
/// هەڵدەگرێت (هیچ فایلێکی ڤیدیۆ لە سێرڤەری خۆمان نییە).
class YoutubeService {
  YoutubeService._();

  static final RegExp _id = RegExp(
    r'(?:youtu\.be/|youtube(?:-nocookie)?\.com/(?:watch\?(?:.*&)?v=|shorts/|embed/|live/|v/))([\w-]{11})(?![\w-])',
  );

  /// ناسنامەی ١١ پیتی ڤیدیۆ، یان null ئەگەر لینکی ڤیدیۆی یوتیووب نەبێت
  static String? videoId(String? url) {
    if (url == null) return null;
    return _id.firstMatch(url.trim())?.group(1);
  }

  static bool isVideoUrl(String? url) => videoId(url) != null;

  /// Shorts (ستوونی) — بۆ نیشاندانی نیشانەیەکی جیا
  static bool isShort(String? url) => (url ?? '').contains('/shorts/');

  /// لینکی ستاندارد (پارامەتری بەدواداچوونی وەک ?si= لادەبات)
  static String? canonicalUrl(String url) {
    final id = videoId(url);
    if (id == null) return null;
    return isShort(url) ? 'https://www.youtube.com/shorts/$id' : 'https://www.youtube.com/watch?v=$id';
  }

  /// hqdefault هەمیشە هەیە (480×360)؛ maxresdefault هەندێک جار نییە
  static String? thumbnail(String? url) {
    final id = videoId(url);
    return id == null ? null : 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }

  /// ناونیشان و ناوی کەناڵ بێ کلیلی API (oEmbed). null = سەرکەوتوو نەبوو
  static Future<YoutubeMeta?> fetchMeta(String url, {http.Client? client}) async {
    final canonical = canonicalUrl(url);
    if (canonical == null) return null;
    final c = client ?? http.Client();
    try {
      final uri = Uri.https('www.youtube.com', '/oembed', {'url': canonical, 'format': 'json'});
      final r = await c.get(uri).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (j is! Map<String, dynamic>) return null;
      final meta = YoutubeMeta.fromOembed(j);
      return meta.title.isEmpty ? null : meta;
    } catch (e) {
      debugPrint('⚠️ youtube oembed: $e');
      return null;
    } finally {
      if (client == null) c.close();
    }
  }

  /// پۆلەکانی ڤیدیۆ (کلیل لە داتابەیس → ناوی کوردی)
  static const Map<String, String> categories = {
    'general': 'گشتی',
    'guide': 'ڕێنمایی',
    'news': 'هەواڵ',
    'tourism': 'گەشتیاری',
    'events': 'بۆنەکان',
    'culture': 'کەلتوور',
    'sport': 'وەرزش',
  };

  static String categoryLabel(String? key) => categories[key] ?? categories['general']!;
}
