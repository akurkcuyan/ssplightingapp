import assert from 'node:assert/strict';
import { test } from 'node:test';
import { fetchPosts, handle, refreshToken, shape } from '../src/index.js';

const kv = (init = {}) => {
  const store = { ...init };
  return { get: async (k) => store[k] ?? null, put: async (k, v) => (store[k] = v), store };
};
const env = (extra = {}) => ({ TOKENS: kv(), IG_TOKEN: 'secret', ...extra });
const ok = (body) => async () => new Response(JSON.stringify(body), { status: 200 });

test('shape: görseli olmayan videoyu atar, videoda thumbnail yeterlidir', () => {
  const out = shape([
    { id: '1', media_type: 'IMAGE', media_url: 'a', permalink: 'p', timestamp: 't' },
    { id: '2', media_type: 'VIDEO', thumbnail_url: 'th', permalink: 'p', timestamp: 't' },
    { id: '3', media_type: 'VIDEO', permalink: 'p', timestamp: 't' },
  ]);
  assert.deepEqual(out.map((m) => m.id), ['1', '2']);
  assert.equal(out[0].caption, '');
});

test('fetchPosts: KV token secret\'tan önceliklidir', async () => {
  let called;
  await fetchPosts(env({ TOKENS: kv({ ig_token: 'fresh' }) }), async (u) => {
    called = u;
    return new Response(JSON.stringify({ data: [] }));
  });
  assert.match(called, /access_token=fresh/);
});

test('fetchPosts: Instagram hatasında token mesaja sızmaz', async () => {
  await assert.rejects(
    fetchPosts(env(), async () => new Response('', { status: 400 })),
    (e) => e.status === 502 && !e.message.includes('secret'),
  );
});

test('fetchPosts: token yoksa 500', async () => {
  await assert.rejects(fetchPosts(env({ IG_TOKEN: '' })), (e) => e.status === 500);
});

test('refreshToken: yeni token KV\'ye yazılır', async () => {
  const e = env();
  await refreshToken(e, ok({ access_token: 'new', expires_in: 5184000 }));
  assert.equal(e.TOKENS.store.ig_token, 'new');
});

test('handle: yalnızca GET ve / veya /feed', async () => {
  const cache = { match: async () => undefined, put: async () => {} };
  const ctx = { waitUntil() {} };
  const call = (method, path) =>
    handle(new Request(`https://x.dev${path}`, { method }), env(), ctx, { cache, fetch: ok({ data: [] }) });
  assert.equal((await call('POST', '/feed')).status, 405);
  assert.equal((await call('GET', '/baska')).status, 404);
  const res = await call('GET', '/feed');
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { data: [] });
});

test('handle: önbellekte varsa Instagram\'a gitmez', async () => {
  const cached = new Response('{"data":[]}');
  const cache = { match: async () => cached, put: async () => {} };
  const res = await handle(new Request('https://x.dev/feed'), env(), { waitUntil() {} }, {
    cache,
    fetch: async () => assert.fail('çağrılmamalı'),
  });
  assert.equal(res, cached);
});
