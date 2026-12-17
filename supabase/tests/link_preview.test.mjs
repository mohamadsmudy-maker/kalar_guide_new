import { test } from 'node:test';
import assert from 'node:assert/strict';

globalThis.Deno ??= { env: { get: () => undefined }, serve: () => {} };
const m = await import('../functions/link-preview/index.ts');

test('allowedUrl: تەنها https و دۆمەینە ڕێپێدراوەکان', () => {
  assert.ok(m.allowedUrl('https://www.facebook.com/share/p/abc/'));
  assert.ok(m.allowedUrl('https://m.facebook.com/story.php?x=1'));
  assert.equal(m.allowedUrl('http://www.facebook.com/x'), null);
  assert.equal(m.allowedUrl('https://evil-facebook.com/x'), null);
  assert.equal(m.allowedUrl('https://169.254.169.254/'), null);
  assert.equal(m.allowedUrl('not a url'), null);
});

test('parseOg: ناونیشان، دەق و وێنە (هەردوو ڕیزبەندی ئەتریبیوت)', () => {
  const html = `<html><head>
    <meta property="og:title" content="شارەوانی کەلار" />
    <meta content="ئاو بۆ ٣ کاتژمێر دەبڕدرێت &amp; تکایە ئاگادار بن" property="og:description">
    <meta property="og:image" content="https://scontent.xx.fbcdn.net/a.jpg?x=1&amp;y=2"/>
  </head></html>`;
  const og = m.parseOg(html);
  assert.equal(og.title, 'شارەوانی کەلار');
  assert.equal(og.description, 'ئاو بۆ ٣ کاتژمێر دەبڕدرێت & تکایە ئاگادار بن');
  assert.equal(og.image, 'https://scontent.xx.fbcdn.net/a.jpg?x=1&y=2');
});

test('parseOg: بێ تاگ → بەتاڵ', () => {
  assert.deepEqual(m.parseOg('<html></html>'), { title: '', description: '', image: '' });
});

test('fullText + allImages (JSON ـی ناو پەڕە)', () => {
  const html = '"message":{"text":"سڵاو کەلار دەقی تەواو\\nدێڕی دووەم"}' +
    '"image":{"uri":"https:\\/\\/s.x\\/v\\/1.jpg","width":1080,"height":720}' +
    '"image":{"uri":"https:\\/\\/s.x\\/p\\/av.jpg","width":40,"height":40}' +
    '"image":{"uri":"https:\\/\\/s.x\\/v\\/2.jpg","width":900,"height":600}';
  assert.equal(m.fullText(html, 'سڵاو کەلار...'), 'سڵاو کەلار دەقی تەواو\nدێڕی دووەم');
  assert.deepEqual(m.allImages(html, ''), ['https://s.x/v/1.jpg', 'https://s.x/v/2.jpg']);
});
