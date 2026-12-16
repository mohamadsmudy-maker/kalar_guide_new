import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalar_guide_new/services/youtube_service.dart';

void main() {
  group('videoId', () {
    test('recognises common YouTube link shapes', () {
      const id = 'dQw4w9WgXcQ';
      for (final u in [
        'https://youtu.be/$id',
        'https://youtu.be/$id?si=abc123',
        'https://www.youtube.com/watch?v=$id',
        'https://m.youtube.com/watch?feature=share&v=$id&t=10',
        'https://www.youtube.com/shorts/$id',
        'https://youtube.com/live/$id?feature=share',
        'https://www.youtube.com/embed/$id',
        'Check this out https://youtu.be/$id',
      ]) {
        expect(YoutubeService.videoId(u), id, reason: u);
      }
    });

    test('rejects non-video links', () {
      for (final u in [
        '',
        'https://www.youtube.com/@kalar',
        'https://www.facebook.com/watch?v=123',
        'https://youtu.be/short',
        'https://www.youtube.com/watch?v=dQw4w9WgXcQextra',
      ]) {
        expect(YoutubeService.videoId(u), isNull, reason: u);
      }
      expect(YoutubeService.videoId(null), isNull);
    });
  });

  test('canonicalUrl strips tracking and keeps shorts', () {
    expect(YoutubeService.canonicalUrl('https://youtu.be/dQw4w9WgXcQ?si=xyz'),
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(YoutubeService.canonicalUrl('https://youtube.com/shorts/dQw4w9WgXcQ?feature=share'),
        'https://www.youtube.com/shorts/dQw4w9WgXcQ');
    expect(YoutubeService.canonicalUrl('https://example.com'), isNull);
  });

  test('thumbnail', () {
    expect(YoutubeService.thumbnail('https://youtu.be/dQw4w9WgXcQ'),
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
    expect(YoutubeService.thumbnail('https://example.com'), isNull);
  });

  test('categoryLabel falls back to general', () {
    expect(YoutubeService.categoryLabel('tourism'), 'گەشتیاری');
    expect(YoutubeService.categoryLabel('nope'), 'گشتی');
    expect(YoutubeService.categoryLabel(null), 'گشتی');
  });

  group('fetchMeta', () {
    test('parses oEmbed', () async {
      late Uri asked;
      final client = MockClient((req) async {
        asked = req.url;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'title': 'قەڵای شێروانە',
            'author_name': 'Kalar Guide',
            'author_url': 'https://www.youtube.com/@kalar',
            'thumbnail_url': 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
          })),
          200,
        );
      });
      final m = await YoutubeService.fetchMeta('https://youtu.be/dQw4w9WgXcQ?si=1', client: client);
      expect(m?.title, 'قەڵای شێروانە');
      expect(m?.channel, 'Kalar Guide');
      expect(asked.host, 'www.youtube.com');
      expect(asked.path, '/oembed');
      expect(asked.queryParameters['url'], 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    });

    test('returns null on errors and non-video links', () async {
      final notFound = MockClient((_) async => http.Response('Not Found', 404));
      expect(await YoutubeService.fetchMeta('https://youtu.be/dQw4w9WgXcQ', client: notFound), isNull);
      final boom = MockClient((_) async => throw Exception('offline'));
      expect(await YoutubeService.fetchMeta('https://youtu.be/dQw4w9WgXcQ', client: boom), isNull);
      expect(await YoutubeService.fetchMeta('https://example.com', client: notFound), isNull);
    });
  });
}
