// SSP World Instagram aracı servisi (Cloudflare Worker).
//
// Uygulama bu servise GET atar, servis Instagram Graph API'den son gönderileri
// çekip `{"data":[...]}` döndürür. Token yalnızca burada durur; uygulamada yer almaz.
//
// Token: "Instagram API with Instagram Login" ile alınan uzun ömürlü (60 gün)
// token. İlk değer `IG_TOKEN` secret'ıdır; haftalık cron yenileyip KV'ye yazar,
// KV'deki değer secret'tan önceliklidir.

const GRAPH = 'https://graph.instagram.com';
const FIELDS = 'id,caption,media_type,media_url,thumbnail_url,permalink,timestamp';
const KV_KEY = 'ig_token';
const CACHE_SECONDS = 900;
const LIMIT = 24;

export async function getToken(env) {
  return (await env.TOKENS.get(KV_KEY)) || env.IG_TOKEN || '';
}

/** Instagram yanıtını uygulamanın beklediği alanlara indirger. */
export function shape(items) {
  return (items || [])
    // Albümlerde media_url ilk görseldir; videoda küçük resim kullanılır.
    .filter((m) => (m.media_type === 'VIDEO' ? m.thumbnail_url : m.media_url))
    .map((m) => ({
      id: m.id,
      media_type: m.media_type,
      media_url: m.media_url,
      thumbnail_url: m.thumbnail_url,
      permalink: m.permalink,
      caption: m.caption || '',
      timestamp: m.timestamp,
    }));
}

export async function fetchPosts(env, fetchFn = fetch) {
  const token = await getToken(env);
  if (!token) throw new HttpError(500, 'IG_TOKEN tanımlı değil');
  const url = `${GRAPH}/me/media?fields=${FIELDS}&limit=${LIMIT}&access_token=${encodeURIComponent(token)}`;
  const res = await fetchFn(url);
  if (!res.ok) {
    // Token içeren adresi hataya koymuyoruz.
    throw new HttpError(502, `Instagram ${res.status} döndürdü`);
  }
  const body = await res.json();
  return { data: shape(body.data) };
}

/** Uzun ömürlü token'ı yeniler (en az 24 saatlik olmalı, 60 gün geçerli kalır). */
export async function refreshToken(env, fetchFn = fetch) {
  const token = await getToken(env);
  if (!token) return false;
  const res = await fetchFn(
    `${GRAPH}/refresh_access_token?grant_type=ig_refresh_token&access_token=${encodeURIComponent(token)}`,
  );
  if (!res.ok) throw new HttpError(502, `Token yenilenemedi (${res.status})`);
  const { access_token: fresh } = await res.json();
  if (!fresh) throw new HttpError(502, 'Token yanıtı boş');
  await env.TOKENS.put(KV_KEY, fresh);
  return true;
}

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const json = (obj, status = 200, extra = {}) =>
  new Response(JSON.stringify(obj), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...extra },
  });

export async function handle(request, env, ctx, deps = {}) {
  if (request.method !== 'GET') return json({ error: 'method not allowed' }, 405);
  const path = new URL(request.url).pathname;
  if (path !== '/' && path !== '/feed') return json({ error: 'not found' }, 404);

  const cache = deps.cache ?? caches.default;
  const cacheKey = new Request(new URL('/feed', request.url).toString());
  const hit = await cache.match(cacheKey);
  if (hit) return hit;

  try {
    const body = await fetchPosts(env, deps.fetch);
    const res = json(body, 200, { 'cache-control': `public, max-age=${CACHE_SECONDS}` });
    ctx.waitUntil(cache.put(cacheKey, res.clone()));
    return res;
  } catch (e) {
    return json({ error: e.message }, e.status || 500);
  }
}

export default {
  fetch: (request, env, ctx) => handle(request, env, ctx),
  scheduled: (_event, env, ctx) => ctx.waitUntil(refreshToken(env)),
};
