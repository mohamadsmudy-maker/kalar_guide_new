// supabase/functions/link-preview/index.ts
//
// 🔗 لینکی پۆستێکی گشتی (Facebook، Instagram، Telegram، YouTube) → ناونیشان،
// دەق و وێنە، بۆ پڕکردنەوەی فۆرمی هەواڵ کاتێک ئەدمین پۆستێک Share دەکات.
// فەیسبووک لە Share تەنها لینک دەنێرێت؛ ئەم فەنکشنە تاگەکانی og: دەخوێنێتەوە.
//
// پاراستن: تەنها ئەدمین؛ تەنها ئەو دۆمەینانەی خوارەوە (بەرگری لە SSRF)؛
// وێنە دەگوازرێتەوە بۆ Storage ـی خۆمان (لینکی fbcdn بەسەردەچێت).
//
// Request:  { "url": "https://www.facebook.com/share/p/..." }
// Response: { "title": "...", "description": "...", "image": "https://.../images/share_....jpg" | null }
import { isAdmin } from '../_shared/auth.ts';

const ALLOWED = [
  'facebook.com', 'fb.watch', 'fb.me', 'instagram.com', 't.me', 'telegram.me', 'youtube.com', 'youtu.be',
];
const MAX_HTML = 1_500_000;
const MAX_IMAGE = 5_000_000;
const UA = 'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

export function allowedUrl(raw: string): URL | null {
  try {
    const u = new URL(raw);
    if (u.protocol !== 'https:') return null;
    const host = u.hostname.toLowerCase();
    return ALLOWED.some((d) => host === d || host.endsWith('.' + d)) ? u : null;
  } catch {
    return null;
  }
}

function decode(s: string): string {
  return s
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&quot;/g, '"').replace(/&#039;|&apos;/g, "'")
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .trim();
}

/** تاگەکانی og:title / og:description / og:image لە HTML */
function jsonStr(raw: string): string {
  try { return JSON.parse(`"${raw}"`); } catch { return ''; }
}

/** دەقی تەواو لە JSON ـی پەڕەکە (فەیسبووک og:description کورت دەکاتەوە) */
export function fullText(html: string, og: string): string {
  const short = og.replace(/(\.\.\.|…)$/, '').trim();
  const head = short.slice(0, 40);
  let best = og;
  for (const m of html.matchAll(/"message":\{"text":"((?:[^"\\]|\\.)*)"/g)) {
    const t = jsonStr(m[1]).trim();
    if (t.length > best.length && (!head || t.startsWith(head))) best = t;
  }
  return best;
}

/** تا ٤ وێنەی گەورە، بێ دووبارە */
export function allImages(html: string, ogImage: string): string[] {
  const out: string[] = [];
  const seen = new Set<string>();
  const add = (u: string) => {
    if (!u.startsWith('https://')) return;
    let key = u;
    try { key = new URL(u).pathname; } catch { /* keep */ }
    if (!seen.has(key)) { seen.add(key); out.push(u); }
  };
  if (ogImage) add(ogImage);
  for (const m of html.matchAll(/"(?:image|viewer_image|photo_image|full_image|large_image)":\{"uri":"((?:[^"\\]|\\.)*)","(width|height)":(\d+),"(?:width|height)":(\d+)/g)) {
    const a = Number(m[3]), b = Number(m[4]);
    const w = m[2] === 'width' ? a : b, h = m[2] === 'width' ? b : a;
    if (w < 400 || h < 300) continue;
    add(jsonStr(m[1]));
    if (out.length >= 4) break;
  }
  return out;
}

export function parseOg(html: string): { title: string; description: string; image: string } {
  const get = (prop: string) => {
    const re = new RegExp(
      `<meta[^>]+(?:property|name)=["']${prop}["'][^>]*content=["']([^"']*)["']` +
        `|<meta[^>]+content=["']([^"']*)["'][^>]*(?:property|name)=["']${prop}["']`,
      'i',
    );
    const m = html.match(re);
    return m ? decode(m[1] ?? m[2] ?? '') : '';
  };
  return {
    title: get('og:title') || get('twitter:title'),
    description: get('og:description') || get('twitter:description') || get('description'),
    image: get('og:image') || get('twitter:image'),
  };
}

async function readLimited(r: Response, max: number): Promise<Uint8Array | null> {
  const reader = r.body?.getReader();
  if (!reader) return null;
  const chunks: Uint8Array[] = [];
  let n = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    n += value.length;
    if (n > max) { await reader.cancel(); return null; }
    chunks.push(value);
  }
  const out = new Uint8Array(n);
  let o = 0;
  for (const c of chunks) { out.set(c, o); o += c.length; }
  return out;
}

async function copyImage(src: string): Promise<string | null> {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key || !src.startsWith('https://')) return null;
  try {
    const r = await fetch(src, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(8000) });
    const type = r.headers.get('content-type') ?? '';
    if (!r.ok || !type.startsWith('image/')) return null;
    const bytes = await readLimited(r, MAX_IMAGE);
    if (!bytes) return null;
    const ext = type.includes('png') ? 'png' : type.includes('webp') ? 'webp' : 'jpg';
    const name = `share_${Date.now()}_${crypto.randomUUID().slice(0, 8)}.${ext}`;
    const up = await fetch(`${url}/storage/v1/object/images/${name}`, {
      method: 'POST',
      headers: { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': type },
      body: bytes,
    });
    return up.ok ? `${url}/storage/v1/object/public/images/${name}` : null;
  } catch {
    return null;
  }
}

export async function handle(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (!(await isAdmin(req))) return json({ error: 'admin only' }, 403);

  let target: URL | null = null;
  try {
    target = allowedUrl(String((await req.json())?.url ?? ''));
  } catch { /* bad body */ }
  if (!target) return json({ error: 'unsupported url' }, 400);

  try {
    const r = await fetch(target, {
      headers: { 'User-Agent': UA, 'Accept-Language': 'ku,ar;q=0.8,en;q=0.6' },
      redirect: 'follow',
      signal: AbortSignal.timeout(8000),
    });
    // دوای redirect یش هەر دەبێت لە دۆمەینە ڕێپێدراوەکان بێت
    if (!r.ok || !allowedUrl(r.url)) return json({ error: 'fetch failed' }, 502);
    const bytes = await readLimited(r, MAX_HTML);
    if (!bytes) return json({ error: 'too large' }, 502);
    const html = new TextDecoder().decode(bytes);
    const og = parseOg(html);
    const images: string[] = [];
    for (const src of allImages(html, og.image)) {
      const copied = await copyImage(src);
      if (copied) images.push(copied);
    }
    return json({
      title: og.title,
      description: fullText(html, og.description),
      image: images[0] ?? null,
      images,
    });
  } catch {
    return json({ error: 'fetch failed' }, 502);
  }
}

Deno.serve(handle);
