# SSP World Instagram aracı servisi

Uygulamanın Instagram sekmesi bu servisten beslenir. Token yalnızca burada durur.

## Kurulum

1. **Instagram hesabı:** `@ssp.world` Business veya Creator olmalı.
2. **Meta uygulaması:** developers.facebook.com → yeni uygulama → "Instagram API with Instagram Login".
   Hesabı test kullanıcısı olarak ekleyip **uzun ömürlü token** üretin (60 gün geçerli).
3. **Cloudflare:**
   ```
   cd instagram-proxy
   npm install
   npx wrangler login
   npx wrangler kv namespace create TOKENS      # çıkan id'yi wrangler.toml'a yazın
   npx wrangler secret put IG_TOKEN             # uzun ömürlü token'ı yapıştırın
   npm run deploy                               # https://ssp-instagram.<hesap>.workers.dev
   ```
4. **Uygulamayı bağlayın:**
   ```
   flutter build appbundle --dart-define=INSTAGRAM_PROXY_URL=https://ssp-instagram.<hesap>.workers.dev/feed
   ```
   Adres verilmezse uygulama örnek veri gösterir.

## Davranış

- `GET /feed` → `{"data":[{id,media_type,media_url,thumbnail_url,permalink,caption,timestamp}]}` (son 24 gönderi).
- Yanıt 15 dakika önbelleğe alınır; Instagram'ın istek sınırını zorlamaz.
- Haftalık cron token'ı yeniler ve KV'ye yazar. Token 60 gün içinde yenilenmezse
  (cron durursa) süresi dolar; o durumda yeni token üretip `wrangler secret put IG_TOKEN`
  yapın ve `wrangler kv key delete ig_token --binding TOKENS` ile eski KV değerini silin.

## Test

```
npm test
```
