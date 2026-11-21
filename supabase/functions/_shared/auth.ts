// supabase/functions/_shared/auth.ts
//
// ڕۆڵی بانگکەر (admin / vendor / department / customer / guest) بە هەمان
// app_role() ـی RLS. JWT ـی بەکارهێنەر (Authorization) وەک خۆی بۆ PostgREST
// دەنێردرێت، بۆیە کەس ناتوانێت ڕۆڵی خۆی بگۆڕێت. هەر هەڵەیەک = 'guest'.
export async function callerRole(req: Request): Promise<string> {
  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  const auth = req.headers.get('Authorization');
  if (!url || !anon || !auth) return 'guest';
  try {
    const r = await fetch(`${url}/rest/v1/rpc/app_role`, {
      method: 'POST',
      headers: { apikey: anon, Authorization: auth, 'Content-Type': 'application/json' },
      body: '{}',
    });
    if (!r.ok) return 'guest';
    const role = await r.json();
    return typeof role === 'string' ? role : 'guest';
  } catch {
    return 'guest';
  }
}

export async function isAdmin(req: Request): Promise<boolean> {
  return (await callerRole(req)) === 'admin';
}
