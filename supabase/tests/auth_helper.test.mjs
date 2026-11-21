// node --experimental-strip-types --test supabase/tests/auth_helper.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';

const env = { SUPABASE_URL: 'https://db.test', SUPABASE_ANON_KEY: 'anon' };
globalThis.Deno = { env: { get: (k) => env[k] } };
let reply = { ok: true, body: 'admin' };
let seen;
globalThis.fetch = async (url, init) => {
  seen = { url: String(url), init };
  return new Response(JSON.stringify(reply.body), { status: reply.ok ? 200 : 401 });
};

const { callerRole, isAdmin } = await import('../functions/_shared/auth.ts');
const req = (auth) => new Request('https://fn.test', { method: 'POST', headers: auth ? { Authorization: auth } : {} });

test('forwards the caller JWT to app_role', async () => {
  reply = { ok: true, body: 'admin' };
  assert.equal(await isAdmin(req('Bearer user-jwt')), true);
  assert.equal(seen.url, 'https://db.test/rest/v1/rpc/app_role');
  assert.equal(seen.init.headers.Authorization, 'Bearer user-jwt');
});

test('non-admin, missing header and errors are not admin', async () => {
  reply = { ok: true, body: 'customer' };
  assert.equal(await isAdmin(req('Bearer x')), false);
  assert.equal(await callerRole(req()), 'guest');
  reply = { ok: false, body: { message: 'bad jwt' } };
  assert.equal(await callerRole(req('Bearer x')), 'guest');
});
