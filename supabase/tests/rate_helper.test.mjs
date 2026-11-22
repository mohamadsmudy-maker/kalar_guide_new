// node --experimental-strip-types --test supabase/tests/rate_helper.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

const env = { SUPABASE_URL: 'https://db.test', SUPABASE_ANON_KEY: 'anon' };
globalThis.Deno = { env: { get: (k) => env[k] } };
let reply;
let body;
globalThis.fetch = async (url, init) => {
  body = JSON.parse(init.body);
  if (reply instanceof Error) throw reply;
  return new Response(JSON.stringify(reply.body), { status: reply.status ?? 200 });
};
const { allow, LIMITS } = await import('../functions/_shared/rate.ts');
const req = new Request('https://fn.test', { method: 'POST', headers: { Authorization: 'Bearer u' } });

test('blocks when the database says the limit is reached', async () => {
  reply = { body: false };
  assert.equal(await allow(req, 'places', 40, 150), false);
  assert.deepEqual(body, { p_fn: 'places', p_per_user: 40, p_global: 150 });
});

test('allows under the limit, and fails open if the migration is missing', async () => {
  reply = { body: true };
  assert.equal(await allow(req, 'translate', 1, 1), true);
  reply = { status: 404, body: { message: 'function not found' } };
  assert.equal(await allow(req, 'translate', 1, 1), true);
  reply = new Error('network');
  assert.equal(await allow(req, 'translate', 1, 1), true);
});

test('Places stays under the monthly free amount', () => {
  assert.ok(LIMITS.places.global * 31 < 5000);
});
