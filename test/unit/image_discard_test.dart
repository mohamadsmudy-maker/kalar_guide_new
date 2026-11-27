import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/services/image_service.dart';

void main() {
  test('storageRef: لینکی گشتی → bucket و path', () {
    expect(
      ImageCompressionService.storageRef(
          'https://x.supabase.co/storage/v1/object/public/images/img_1.jpg?t=1'),
      {'bucket': 'images', 'path': 'img_1.jpg'},
    );
    expect(
      ImageCompressionService.storageRef(
          'https://x.supabase.co/storage/v1/object/public/gallery_images/a/b.jpg'),
      {'bucket': 'gallery_images', 'path': 'a/b.jpg'},
    );
  });

  test('storageRef: لینکی دەرەکی → null', () {
    expect(ImageCompressionService.storageRef('https://example.com/a.jpg'), isNull);
    expect(ImageCompressionService.storageRef(''), isNull);
  });
}
