// supabase/functions/_shared/rate.ts
//
// 🚦 سنووری ڕۆژانە (مایگرەیشنی ٣٣). JWT ـی بانگکەر دەنێردرێت، بۆیە
// app_rate_hit هەر بەکارهێنەرێک جیا دەژمێرێت. ئەگەر مایگرەیشنەکە هێشتا
// ڕانەکرابێت یان هەڵەیەک ڕووبدات، ڕێگە دەدرێت (ئەپەکە نەوەستێت).
export async function allow(req: Request, fn: string, perUser: number, global: number): Promise<boolean> {
  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  if (!url || !anon) return true;
  try {
    const r = await fetch(`${url}/rest/v1/rpc/app_rate_hit`, {
      method: 'POST',
      headers: {
        apikey: anon,
        Authorization: req.headers.get('Authorization') ?? `Bearer ${anon}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ p_fn: fn, p_per_user: perUser, p_global: global }),
    });
    if (!r.ok) return true;
    return (await r.json()) !== false;
  } catch {
    return true;
  }
}

/// سنوورەکان: Places بە کۆی گشتی لە بڕی بێبەرامبەری مانگانەی Google کەمترە
export const LIMITS = {
  places: { perUser: 40, global: 150 },
  translate: { perUser: 300, global: 4000 },
} as const;
