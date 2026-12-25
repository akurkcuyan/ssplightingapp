# SSP World mobile app

```
sspworld.com (WordPress/WooCommerce)
   │  ~20 requests, sequential, only when sync runs
   ▼
tools/sync/sync.mjs ──► public/data/*.json ──► static host (CDN)
                                                   ▲  1 small request (meta.json) per app launch
                                         app/ (Flutter, Android + iOS)
```

The app never calls the website's API. It reads JSON from a static host, caches it on the device, and falls
back to a copy bundled in the app (`app/assets/data`), so it works offline from the first launch.
Images and PDFs still load from sspworld.com (served by Cloudflare, cached on the device after first view).

## Sync (refresh content)

```
cd tools/sync
WC_KEY=ck_... WC_SECRET=cs_... node sync.mjs   # writes ../../public/data, only changed files are rewritten
```

Products and categories come from the WooCommerce REST API, which needs a **read-only** key:
WordPress admin → WooCommerce → Settings → Advanced → REST API → Add key, permission *Read*.
For the scheduled sync, store it as repository secrets `WC_KEY` and `WC_SECRET`
(GitHub repo → Settings → Secrets and variables → Actions). The public Store API is switched off on the site.

Covers 672 products, 33 categories, news, download center files, About and Contact. Each product includes
the website's tabs: description (with pictures), technical details, user manual, fixtures and media.
The first run fetches every product page (~20 min, polite 0.4 s gaps); later runs only re-fetch products whose
`modified` date changed (~1 min). Keep `public/data` between runs (the CI workflow caches it).
`meta.json` changes only when content changed; the app compares it to decide whether to download.

## Run the app

```
cd app
flutter run                                   # checks https://akurkcuyan.github.io/ssplightingapp/data for updates
flutter run --dart-define=DATA_BASE_URL=      # bundled seed data only
flutter run --dart-define=DATA_BASE_URL=https://HOST/data   # another data host
```

Refresh the bundled seed before a store release: `cp -r public/data/* app/assets/data/`.

## Publish the data (GitHub Pages, free)

`.github/workflows/sync.yml` runs the sync every 6 hours and publishes `public/` to GitHub Pages.

1. Create a GitHub repository and push this folder to its `main` branch.
2. Repo Settings → Pages → Source: **GitHub Actions**.
3. Actions tab → "Sync site content" → Run workflow (first deploy).
4. Data is then at `https://<owner>.github.io/<repo>/data/meta.json`. Build the app with
   `--dart-define=DATA_BASE_URL=https://<owner>.github.io/<repo>/data`.

The sync refuses to publish if fewer than 100 products come back, so a site outage cannot wipe the app's catalogue.

## Instagram feed (News tab)

The News tab shows `@ssp.world` posts, with the website news as a second segment. Instagram has no public
post API, so this needs the official Graph API and a token, which must never ship inside the app:

1. `@ssp.world` must be a Business or Creator account; create a Meta app ("Instagram API with Instagram Login")
   and generate a long-lived token. Full steps: `instagram-proxy/README.md`.
2. Deploy `instagram-proxy` (Cloudflare Worker; it caches 15 min and refreshes the token weekly).
3. Build the app with `--dart-define=INSTAGRAM_PROXY_URL=https://<worker>.workers.dev/feed`.

Until then the segment shows the profile card with a Follow button and a "feed will appear soon" note.

## Status

- Tested on the Android emulator (Pixel-style, API 37): all five tabs, category → product detail, icon, splash.
- Android package / iOS bundle id: `com.sspworld.app`. Logo, app icon and splash all come from `ssp-pro-logo.svg`.
  The app uses `app/assets/icon/ssp-pro-logo.svg`, a copy with the CSS classes inlined as attributes
  (flutter_svg ignores `<style>`); the icon/splash PNGs were rendered from it with headless Chrome.
- Spec sheet button shows for 261 of 672 products (exact name/SKU match); the rest have no file in the Download Center.
- Not done: Play Store / App Store accounts, signing keys, store listings. iOS builds require a Mac with Xcode.
"# ssplighting-app" 
