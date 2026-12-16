import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/models/gallery/gallery_album.dart';
import 'package:kalar_guide_new/models/gallery/gallery_image.dart';

void main() {
  test('GalleryAlbum.fromMap reads all fields and defaults', () {
    final a = GalleryAlbum.fromMap(const {
      'id': 7,
      'title': 'فێستیڤاڵی نەورۆز',
      'description': 'ئاهەنگی ساڵانە',
      'category': 'events',
      'cover_url': 'https://x/c.jpg',
      'created_at': '2026-03-21T10:00:00Z',
    });
    expect(a.id, '7');
    expect(a.categoryId, 'events');
    expect(a.coverUrl, 'https://x/c.jpg');
    expect(a.createdAt, DateTime.utc(2026, 3, 21, 10));

    final b = GalleryAlbum.fromMap(const {'id': 1, 'title': 't', 'category': '', 'cover_url': ''});
    expect(b.categoryId, 'general');
    expect(b.coverUrl, isNull);
    expect(b.description, '');
  });

  test('GalleryImage keeps album_id; copyWith can clear it', () {
    final i = GalleryImage.fromMap(const {'id': 3, 'image_url': 'u', 'title': 't', 'album_id': 7});
    expect(i.albumId, '7');
    expect(i.copyWith(views: 5).albumId, '7');
    expect(i.copyWith(clearAlbum: true).albumId, isNull);
    expect(GalleryImage.fromMap(const {'id': 4, 'image_url': 'u', 'title': 't'}).albumId, isNull);
  });
}
