import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/services/link_preview_service.dart';

void main() {
  test('parse: og tags, both attribute orders + entities', () {
    final p = LinkPreviewService.parse('''
      <meta property="og:title" content="شارەوانی کەلار" />
      <meta content="ئاو دەبڕدرێت &amp; ئاگادار بن" property="og:description">
      <meta property="og:image" content="https://scontent.fbcdn.net/a.jpg?x=1&amp;y=2"/>''');
    expect(p.title, 'شارەوانی کەلار');
    expect(p.description, 'ئاو دەبڕدرێت & ئاگادار بن');
    expect(p.image, 'https://scontent.fbcdn.net/a.jpg?x=1&y=2');
    expect(p.looksLikeLoginWall, isFalse);
  });

  test('login wall is detected', () {
    final p = LinkPreviewService.parse('<meta property="og:title" content="Facebook">');
    expect(p.looksLikeLoginWall, isTrue);
  });

  test('full text from embedded JSON replaces truncated og:description', () {
    final p = LinkPreviewService.parse(r"""
      <meta property="og:description" content="بەشی دووەمی ڕاستە شەقامی شەهید سەرکەوت لە شاری کەلار سەوزکرا لە درێژەی هەڵمەتی..." />
      <script>{"message":{"text":"بەشی دووەمی ڕاستە شەقامی شەهید سەرکەوت لە شاری کەلار سەوزکرا لە درێژەی هەڵمەتی سەوزکردنی شەقامەکان.\nدەقی تەواو."}}</script>""");
    expect(p.description, endsWith('دەقی تەواو.'));
    expect(p.description, contains('\n'));
  });

  test('up to 4 large images, deduped, small ones skipped', () {
    final html = StringBuffer('<meta property="og:image" content="https://scontent.x/v/a1.jpg?s=1"/>');
    html.write(r'"image":{"uri":"https:\/\/scontent.x\/v\/a1.jpg?s=2","width":1080,"height":720}');
    html.write(r'"image":{"uri":"https:\/\/scontent.x\/p\/avatar.jpg","width":40,"height":40}');
    for (var i = 2; i <= 6; i++) {
      html.write('"image":{"uri":"https:\\/\\/scontent.x\\/v\\/a$i.jpg","width":1080,"height":810}');
    }
    final p = LinkPreviewService.parse(html.toString());
    expect(p.images, hasLength(4));
    expect(p.images.first, contains('a1.jpg'));
    expect(p.images.any((u) => u.contains('avatar')), isFalse);
  });

  test('images with height before width (page posts) are found', () {
    final p = LinkPreviewService.parse(
        r'"photo_image":{"uri":"https:\/\/scontent.x\/v\/rain.jpg","height":1350,"width":1080}');
    expect(p.images, ['https://scontent.x/v/rain.jpg']);
    expect(p.hasImage, isTrue);
  });
}
