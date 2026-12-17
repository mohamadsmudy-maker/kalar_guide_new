import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// 🔗 زانیاری پۆستێکی گشتی (og:title / og:description / og:image).
/// لە مۆبایلەوە ڕاستەوخۆ دەخوێنرێتەوە، چونکە فەیسبووک زۆرجار
/// داواکاری سێرڤەرەکان (Supabase) دەگرێت و پەڕەی چوونەژوورەوە دەداتەوە.
class LinkPreview {
  const LinkPreview({this.title = '', this.description = '', this.image = '', this.images = const []});

  final String title;
  final String description;
  final String image;

  /// هەموو وێنەکانی پۆست (ئەگەر دۆزرانەوە)، یەکەمیان = image
  final List<String> images;

  bool get hasImage => image.startsWith('http') || images.isNotEmpty;

  bool get isEmpty => title.isEmpty && description.isEmpty && image.isEmpty;

  /// فەیسبووک کاتێک پۆست نادات، ناونیشانی گشتی دەداتەوە («Facebook»، «Log in»)
  bool get looksLikeLoginWall {
    final t = title.toLowerCase();
    return description.isEmpty && (t == 'facebook' || t.contains('log in') || t.contains('تسجيل الدخول'));
  }
}

class LinkPreviewService {
  LinkPreviewService._();

  static const _agents = [
    'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/126.0 Mobile Safari/537.36',
  ];

  static String _decode(String s) => s
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)))
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)))
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .trim();

  /// تاگەکانی og لە HTML (هەردوو ڕیزبەندی property/content)
  @visibleForTesting
  static LinkPreview parse(String html) {
    String get(String prop) {
      final p = RegExp.escape(prop);
      final re = RegExp(
        '<meta[^>]+(?:property|name)=["\']$p["\'][^>]*content=["\']([^"\']*)["\']'
        '|<meta[^>]+content=["\']([^"\']*)["\'][^>]*(?:property|name)=["\']$p["\']',
        caseSensitive: false,
      );
      final m = re.firstMatch(html);
      return m == null ? '' : _decode(m.group(1) ?? m.group(2) ?? '');
    }

    final ogDesc = get('og:description').isNotEmpty ? get('og:description') : get('description');
    final ogImage = get('og:image').isNotEmpty ? get('og:image') : get('twitter:image');
    return LinkPreview(
      title: get('og:title').isNotEmpty ? get('og:title') : get('twitter:title'),
      description: _fullText(html, ogDesc),
      image: ogImage,
      images: _allImages(html, ogImage),
    );
  }

  static String _jsonString(String raw) {
    try {
      return jsonDecode('"$raw"') as String;
    } catch (_) {
      return '';
    }
  }

  /// فەیسبووک og:description کورت دەکاتەوە («...»)؛ ئەگەر دەقی تەواو لە ناو
  /// JSON ـی پەڕەکەدا هەبوو (`"message":{"text":"..."}`)، ئەوە بەکاربهێنە.
  static String _fullText(String html, String og) {
    final short = og.replaceAll(RegExp(r'(\.\.\.|…)$'), '').trim();
    var best = og;
    for (final m in RegExp(r'"message":\{"text":"((?:[^"\\]|\\.)*)"').allMatches(html)) {
      final t = _jsonString(m.group(1)!).trim();
      final head = short.length > 40 ? short.substring(0, 40) : short;
      if (t.length > best.length && (head.isEmpty || t.startsWith(head))) best = t;
    }
    return best;
  }

  /// وێنە گەورەکانی پۆست لە JSON ـی پەڕەکە (`"image":{"uri":"...","width":W`)
  /// — تا ٤ وێنە، بێ دووبارە؛ وێنە بچووکەکان (پرۆفایل، ئایکۆن) پشتگوێ دەخرێن.
  static List<String> _allImages(String html, String ogImage) {
    final out = <String>[];
    final seen = <String>{};
    void add(String u) {
      if (!u.startsWith('https://')) return;
      final key = Uri.tryParse(u)?.path ?? u;
      if (seen.add(key)) out.add(u);
    }

    if (ogImage.isNotEmpty) add(ogImage);
    final re = RegExp(r'"(?:image|viewer_image|photo_image|full_image|large_image)":\{"uri":"((?:[^"\\]|\\.)*)","(width|height)":(\d+),"(?:width|height)":(\d+)');
    for (final m in re.allMatches(html)) {
      final a = int.parse(m.group(3)!), b = int.parse(m.group(4)!);
      final w = m.group(2) == 'width' ? a : b, h = m.group(2) == 'width' ? b : a;
      if (w < 400 || h < 300) continue;
      add(_jsonString(m.group(1)!));
      if (out.length >= 4) break;
    }
    return out;
  }

  /// لینکی کورتی فەیسبووک (share/p/...) → لینکی ڕاستەقینەی پۆست (redirect)
  static Future<String> _resolve(String url) async {
    var current = Uri.parse(url);
    final client = http.Client();
    try {
      for (var i = 0; i < 5; i++) {
        final req = http.Request('GET', current)
          ..followRedirects = false
          ..headers['User-Agent'] = _agents.first;
        final res = await client.send(req).timeout(const Duration(seconds: 8));
        await res.stream.drain<void>();
        final loc = res.headers['location'];
        if (res.isRedirect && loc != null) {
          current = current.resolve(loc);
          continue;
        }
        break;
      }
    } catch (e) {
      debugPrint('⚠️ link resolve: $e');
    } finally {
      client.close();
    }
    return current.toString();
  }

  /// هەمان پۆست بە دۆمەینی جیاواز (www / m / mbasic) — یەکێکیان زۆرجار کار دەکات
  static List<String> _variants(String url) {
    final u = Uri.tryParse(url);
    if (u == null || !u.host.contains('facebook.com')) return [url];
    // پەڕەی چوونەژوورەوە نەک پۆست → لینکی ئەسڵی بەکاربهێنە
    if (u.path.startsWith('/login')) return [url];
    return [
      for (final h in ['www.facebook.com', 'm.facebook.com', 'mbasic.facebook.com']) u.replace(host: h).toString(),
    ];
  }

  /// لە مۆبایلەوە (نەک وێب؛ CORS ڕێگە نادات). null = سەرکەوتوو نەبوو
  static Future<LinkPreview?> fromDevice(String url) async {
    if (kIsWeb) return null;
    final resolved = await _resolve(url);
    final urls = {..._variants(resolved), url}.toList();
    // ئەنجامێکی بێ وێنە هەڵدەگرین و بەردەوام دەبین — هەندێک جار (بەتایبەت
    // پۆستی ناو پەڕە) یەکەم وەڵام تەنها دەقی تێدایە و وێنە لە ڕێگایەکی تردا دێت
    LinkPreview? best;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0) await Future<void>.delayed(const Duration(milliseconds: 1500));
      for (final u in urls) {
        for (final ua in _agents) {
          try {
            final r = await http
                .get(Uri.parse(u), headers: {'User-Agent': ua, 'Accept-Language': 'ku,ar;q=0.8,en;q=0.6'})
                .timeout(const Duration(seconds: 10));
            if (r.statusCode != 200) continue;
            final p = parse(utf8.decode(r.bodyBytes, allowMalformed: true));
            if (p.isEmpty || p.looksLikeLoginWall) continue;
            if (p.hasImage) {
              // دەقی درێژتر لە وەڵامی پێشوو مەفەوتێنە
              final b = best;
              return b != null && b.description.length > p.description.length
                  ? LinkPreview(title: p.title.isNotEmpty ? p.title : b.title, description: b.description, image: p.image, images: p.images)
                  : p;
            }
            if (best == null || p.description.length > best.description.length) best = p;
          } catch (e) {
            debugPrint('⚠️ link preview ($u): $e');
          }
        }
      }
      if (best != null) break; // دەقمان هەیە؛ دووبارەکردنەوەی تەواو پێویست نییە
    }
    return best;
  }

  /// داگرتنی وێنەی پۆست (بۆ ئەوەی وەک وێنەی هەڵبژێردراو بار بکرێت)
  static Future<Uint8List?> downloadImage(String url) async {
    try {
      for (final ua in _agents.reversed) {
        final r = await http.get(Uri.parse(url), headers: {'User-Agent': ua}).timeout(const Duration(seconds: 15));
        final type = r.headers['content-type'] ?? '';
        if (r.statusCode == 200 && type.startsWith('image/') && r.bodyBytes.length < 8000000) return r.bodyBytes;
      }
    } catch (e) {
      debugPrint('⚠️ link preview image: $e');
    }
    return null;
  }

  /// وێنەکە دادەبەزێنێت بۆ فایلێکی کاتی (پێشبینین و بارکردن وەک وێنەی هەڵبژێردراو)
  static Future<String?> downloadImageToFile(String url) async {
    if (kIsWeb) return null;
    final bytes = await downloadImage(url);
    if (bytes == null) return null;
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/share_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await f.writeAsBytes(bytes);
      return f.path;
    } catch (e) {
      debugPrint('⚠️ link preview temp file: $e');
      return null;
    }
  }

  /// چەند وێنەیەک (تا [max]) → فایلی کاتی
  static Future<List<String>> downloadImagesToFiles(List<String> urls, {int max = 4}) async {
    final paths = <String>[];
    for (final u in urls.take(max)) {
      final p = await downloadImageToFile(u);
      if (p != null) paths.add(p);
    }
    return paths;
  }
}
