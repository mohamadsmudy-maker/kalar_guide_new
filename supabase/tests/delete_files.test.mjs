// node --experimental-strip-types --test supabase/tests/delete_files.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

const env = { SUPABASE_URL: 'https://db.test', SUPABASE_SERVICE_ROLE_KEY: 'service' };
globalThis.Deno = { env: { get: (k) => env[k] }, serve: () => {} };
let inUse = new Set();
let removed = [];
globalThis.fetch = async (url, init) => {
  const u = new URL(url);
  if (u.pathname === '/rest/v1/rpc/app_storage_in_use') {
    const b = JSON.parse(init.body);
    return new Response(JSON.stringify(inUse.has(`${b.p_bucket}/${b.p_path}`)));
  }
  if (u.pathname.startsWith('/storage/v1/object/') && init.method === 'DELETE') {
    const bucket = u.pathname.split('/').pop();
    removed.push(...JSON.parse(init.body).prefixes.map((p) => `${bucket}/${p}`));
    return new Response('[]');
  }
  throw new Error('unexpected ' + url);
};
const { handle } = await import('../functions/delete-files/index.ts');
const call = (files) => handle(new Request('https://fn.test', { method: 'POST', body: JSON.stringify({ files }) }));

test('deletes only files nothing uses', async () => {
  inUse = new Set(['images/shared.jpg']);
  removed = [];
  const out = await (await call([
    { bucket: 'images', path: 'old.jpg' },
    { bucket: 'images', path: 'shared.jpg' },
    { bucket: 'complaints', path: 'v/1.m4a' },
  ])).json();
  assert.deepEqual(removed.sort(), ['complaints/v/1.m4a', 'images/old.jpg']);
  assert.equal(out.deleted, 2);
});

test('ignores unknown buckets and path tricks', async () => {
  inUse = new Set();
  removed = [];
  await call([{ bucket: 'secret', path: 'x' }, { bucket: 'images', path: '../x' }]);
  assert.deepEqual(removed, []);
});
