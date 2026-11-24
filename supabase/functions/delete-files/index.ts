// supabase/functions/delete-files/index.ts
//
// 🧹 فایلە بێخاوەنەکان لە Storage دەسڕێتەوە. trigger ـی app_cleanup_files
// (مایگرەیشنی ٣٦) دوای سڕینەوەی ڕیزێک بانگی دەکات.
// پاراستن: هەر فایلێک دووبارە بە app_storage_in_use دەپشکنرێت، بۆیە تەنانەت
// ئەگەر کەسێک ڕاستەوخۆ بانگی بکات، تەنها فایلی بێخاوەن دەسڕێتەوە.
//
// Request: { "files": [{ "bucket": "images", "path": "a.jpg" }, ...] }
export const BUCKETS = new Set(['images', 'complaints', 'gallery_images']);
const MAX = 50;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

export async function handle(req: Request): Promise<Response> {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) return json({ error: 'supabase env missing' }, 500);

  let files: { bucket: string; path: string }[] = [];
  try {
    const body = await req.json();
    files = Array.isArray(body?.files) ? body.files : [];
  } catch {
    return json({ error: 'bad body' }, 400);
  }
  files = files
    .filter((f) => f && typeof f.bucket === 'string' && typeof f.path === 'string')
    .filter((f) => BUCKETS.has(f.bucket) && f.path.length > 0 && f.path.length < 300 && !f.path.includes('..'))
    .slice(0, MAX);
  if (files.length === 0) return json({ deleted: 0 });

  const headers = { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' };
  const byBucket = new Map<string, string[]>();
  for (const f of files) {
    const r = await fetch(`${url}/rest/v1/rpc/app_storage_in_use`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ p_bucket: f.bucket, p_path: f.path }),
    });
    if (!r.ok || (await r.json()) !== false) continue; // هێشتا بەکاردێت، یان نازانرێت → ناسڕێتەوە
    byBucket.set(f.bucket, [...(byBucket.get(f.bucket) ?? []), decodeURIComponent(f.path)]);
  }

  let deleted = 0;
  for (const [bucket, paths] of byBucket) {
    const r = await fetch(`${url}/storage/v1/object/${bucket}`, {
      method: 'DELETE',
      headers,
      body: JSON.stringify({ prefixes: paths }),
    });
    if (r.ok) deleted += paths.length;
    else console.error('delete-files', bucket, r.status, (await r.text()).slice(0, 200));
  }
  return json({ deleted });
}

Deno.serve(handle);
