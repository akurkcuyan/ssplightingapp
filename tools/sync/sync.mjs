// SSP World -> static JSON sync.
// Pulls content from the WordPress and WooCommerce REST APIs and writes compact JSON
// files to ../../public/data. The mobile app reads only those files, never the site.
//
// Products and categories come from the WooCommerce REST API (wc/v3), which needs a read-only key:
//   WC_KEY=ck_... WC_SECRET=cs_... node sync.mjs
// (WooCommerce > Settings > Advanced > REST API > Add key, permission "Read").
// The public Store API (wc/store/v1) is switched off on the site, so it is not used.
//
// Usage: node sync.mjs            (writes public/data)
//        node sync.mjs --out dir  (custom output dir)
//
// Politeness: strictly sequential requests, DELAY_MS between them, identifiable UA.

import { createHash } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseProductPage } from './product-page.mjs';

const BASE = 'https://www.sspworld.com';
const DELAY_MS = 400;
const UA = 'SSPWorldAppSync/1.0 (+info@sspworld.com)';
const here = dirname(fileURLToPath(import.meta.url));
const outArg = process.argv.indexOf('--out');
const OUT = resolve(outArg > 0 ? process.argv[outArg + 1] : join(here, '../../public/data'));
const { WC_KEY, WC_SECRET } = process.env;
if (!WC_KEY || !WC_SECRET) {
  console.error('WC_KEY and WC_SECRET must be set (WooCommerce read-only REST API key).');
  process.exit(1);
}
// Keys go in the query string: many hosts (LiteSpeed included) drop the Authorization header before PHP sees it.
// They are removed from every URL that is printed.
const withKey = (url) => `${url}${url.includes('?') ? '&' : '?'}consumer_key=${WC_KEY}&consumer_secret=${WC_SECRET}`;
const redact = (s) => s.replaceAll(WC_KEY, 'ck_***').replaceAll(WC_SECRET, 'cs_***');

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function get(url, { json = true, retries = 3 } = {}) {
  for (let attempt = 1; ; attempt++) {
    try {
      const res = await fetch(url, {
        headers: { 'User-Agent': UA, Accept: json ? 'application/json' : 'text/html' },
        signal: AbortSignal.timeout(45_000), // a hung request must not stall the whole sync
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}${res.status < 500 ? ` ${(await res.text()).slice(0, 200)}` : ''}`);
      const body = json ? await res.json() : await res.text();
      await sleep(DELAY_MS);
      return { body, headers: res.headers };
    } catch (e) {
      // 401/403 will not fix itself: fail at once with the reason the site gave.
      if (attempt >= retries || /^HTTP 40[13]/.test(e.message)) throw new Error(redact(`${url}: ${e.message}`));
      await sleep(2000 * attempt);
    }
  }
}

async function getAllPages(url, { perPage = 100, auth = false } = {}) {
  const sep = url.includes('?') ? '&' : '?';
  const page = (n) => { const u = `${url}${sep}per_page=${perPage}&page=${n}`; return get(auth ? withKey(u) : u); };
  const first = await page(1);
  const totalPages = Number(first.headers.get('x-wp-totalpages') ?? 1);
  let items = first.body;
  for (let p = 2; p <= totalPages; p++) items = items.concat((await page(p)).body);
  return items;
}

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', hellip: '…', ndash: '–', mdash: '—', lsquo: '‘', rsquo: '’', ldquo: '“', rdquo: '”' };
const decode = (s) =>
  s
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&([a-z]+);/gi, (m, n) => entities[n.toLowerCase()] ?? m);
const text = (html = '') =>
  decode(html.replace(/<(script|style)[\s\S]*?<\/\1>/gi, '').replace(/<[^>]+>/g, ' ')).replace(/\s+/g, ' ').trim();

// Keep rich product text but drop scripts/styles/inline attributes the app can't use.
const cleanHtml = (html = '') =>
  html
    .replace(/<(script|style)[\s\S]*?<\/\1>/gi, '')
    .replace(/\s(style|class|id|data-[\w-]+)="[^"]*"/gi, '')
    .replace(/<!--[\s\S]*?-->/g, '')
    .trim();

const stats = { written: 0, unchanged: 0 };
async function save(name, data) {
  const file = join(OUT, name);
  const json = JSON.stringify(data);
  let previous = null;
  try { previous = await readFile(file, 'utf8'); } catch {}
  if (previous === json) { stats.unchanged++; return; }
  await mkdir(dirname(file), { recursive: true });
  await writeFile(file, json);
  stats.written++;
  console.log(`  wrote ${name} (${(json.length / 1024).toFixed(0)} KB)`);
}

// ---- Product page tabs --------------------------------------------------------
// Technical details, manuals, fixtures and media exist only on the rendered product page (~450 KB each),
// so a page is fetched only when the product is new or its `modified` date changed since the last sync.
async function addPageTabs(products) {
  let fetched = 0;
  for (const p of products) {
    let previous = null;
    try { previous = JSON.parse(await readFile(join(OUT, `product/${p.id}.json`), 'utf8')); } catch {}
    const fresh = previous && previous.pageModified === p.modified && previous.specs;
    if (fresh) {
      Object.assign(p, { pageModified: p.modified, specs: previous.specs, manuals: previous.manuals, fixtures: previous.fixtures, media: previous.media });
      continue;
    }
    try {
      const html = (await get(p.url, { json: false })).body;
      Object.assign(p, { pageModified: p.modified }, parseProductPage(html));
      if (++fetched % 50 === 0) console.log(`  ${fetched} product pages fetched...`);
    } catch (e) {
      // Keep whatever we had; pageModified stays unset so the next sync retries this product.
      console.warn(`  page tabs skipped for ${p.name}: ${e.message}`);
      Object.assign(p, { specs: previous?.specs ?? [], manuals: previous?.manuals ?? [], fixtures: previous?.fixtures ?? [], media: previous?.media ?? { images: [], videos: [], note: '' } });
    }
  }
  console.log(`  ${fetched} product pages fetched, ${products.length - fetched} unchanged`);
}

// ---- Products -------------------------------------------------------------
async function syncProducts() {
  console.log('Products...');
  const cats = await getAllPages(`${BASE}/wp-json/wc/v3/products/categories`, { auth: true });
  const categories = cats.map((c) => ({
    id: c.id, name: decode(c.name), slug: c.slug, parent: c.parent, count: c.count,
    image: c.image?.src ?? null,
  }));
  await save('categories.json', categories);

  // wc/v3 also lists drafts, private and hidden products, which the shop (and the old Store API) never showed.
  const raw = (await getAllPages(`${BASE}/wp-json/wc/v3/products?status=publish`, { auth: true }))
    .filter((p) => p.catalog_visibility !== 'hidden');
  // Guard: never publish a near-empty catalogue if the site misbehaves (maintenance page, API off).
  if (raw.length < 100) throw new Error(`Only ${raw.length} products returned, refusing to publish`);
  // The long description (with its pictures) is the post content, which the Store API leaves empty.
  const rest = new Map((await getAllPages(`${BASE}/wp-json/wp/v2/product?_fields=id,modified,content`)).map((r) => [r.id, r]));
  // wc/v3 gives only the full-size image. Keep the thumbnail URL an earlier sync stored for the same image;
  // a new image uses the full size until a thumbnail is known.
  const knownThumbs = new Map();
  for (const p of raw) {
    try {
      for (const i of JSON.parse(await readFile(join(OUT, `product/${p.id}.json`), 'utf8')).images) knownThumbs.set(i.full, i.thumb);
    } catch {}
  }
  const products = raw.map((p) => ({
    id: p.id,
    name: decode(p.name),
    slug: p.slug,
    url: p.permalink,
    sku: p.sku || null,
    summary: cleanHtml(p.short_description),
    description: cleanHtml(rest.get(p.id)?.content?.rendered ?? '') || cleanHtml(p.description),
    modified: rest.get(p.id)?.modified ?? null,
    images: p.images.map((i) => ({ full: i.src, thumb: knownThumbs.get(i.src) ?? i.src })),
    categories: p.categories.map((c) => c.id),
    // Only attributes shown on the product page, as the Store API returned them.
    attributes: p.attributes.filter((a) => a.visible).map((a) => ({ name: decode(a.name), terms: a.options.map(decode) })),
  }));
  await addPageTabs(products);
  // Split: light list for browsing/search + per-product detail so the app downloads detail on demand.
  await save('products.json', products.map((p) => ({
    id: p.id, name: p.name, slug: p.slug, sku: p.sku,
    summary: text(p.summary).slice(0, 220),
    thumb: p.images[0]?.thumb ?? null,
    categories: p.categories,
  })));
  for (const p of products) await save(`product/${p.id}.json`, p);
  console.log(`  ${products.length} products, ${categories.length} categories`);
  return products;
}

// ---- Home (hero slider, featured products, applications) ---------------------
async function syncHome(products) {
  console.log('Home...');
  const idBySlug = Object.fromEntries(products.map((p) => [p.slug, p.id]));

  // Hero slides live in Smart Slider's cache folder; the hashed URL changes when slides are edited,
  // so it is read from the rendered front page on every sync (one extra request).
  const front = (await get(`${BASE}/`, { json: false })).body;
  const slides = [...new Set([...front.matchAll(/(?:https?:)?\/\/www\.sspworld\.com\/wp-content\/uploads\/slider\/cache\/[^"'\s>]+\.(?:jpe?g|png|webp)/g)]
    .map((m) => (m[0].startsWith('//') ? `https:${m[0]}` : m[0])))]
    // The cover slide has the SSP logo baked into the photo; the app draws its own logo over the hero.
    .filter((u) => !/cover/i.test(u));

  const page = (await get(`${BASE}/wp-json/wp/v2/pages/55?_fields=content`)).body.content.rendered;
  const featStart = page.search(/featured products/i);
  const featEnd = page.search(/ENDLESS/i);
  const featured = [];
  for (const m of page.matchAll(/href="https:\/\/www\.sspworld\.com\/product\/([^/"]+)\/?"/g)) {
    if (m.index < featStart || m.index > featEnd) continue;
    const id = idBySlug[m[1]];
    if (id && !featured.includes(id)) featured.push(id);
  }

  const applications = [...page.matchAll(/<img[^>]+src="([^"]*application_slider[^"]*)"[\s\S]*?<h4[^>]*>([\s\S]*?)<\/h4>/g)]
    .map((m) => ({ image: m[1], title: text(m[2]) }));

  await save('home.json', { slides, featured, applications });
  console.log(`  ${slides.length} slides, ${featured.length} featured, ${applications.length} applications`);
}

// ---- News -----------------------------------------------------------------
async function syncNews() {
  console.log('News...');
  const posts = await getAllPages(`${BASE}/wp-json/wp/v2/posts?_embed=wp:featuredmedia`);
  await save('news.json', posts.map((p) => ({
    id: p.id, date: p.date, title: text(p.title.rendered), url: p.link,
    excerpt: text(p.excerpt.rendered),
    content: cleanHtml(p.content.rendered),
    image: p._embedded?.['wp:featuredmedia']?.[0]?.source_url ?? null,
  })));
  console.log(`  ${posts.length} posts`);
}

// ---- Download center (spec sheets, manuals, catalogues, ...) ---------------
async function syncDownloads() {
  console.log('Downloads...');
  const root = (await get(`${BASE}/download-center/`, { json: false })).body;
  const drawers = [...new Set([...root.matchAll(/drawer=downloads\*([^"'&<]+)/g)].map((m) => decode(m[1])))].sort();
  const groups = [];
  for (const drawer of drawers) {
    const html = (await get(`${BASE}/download-center/?drawer=${encodeURIComponent('downloads*' + drawer).replace(/%2A/g, '*')}`, { json: false })).body;
    const prefix = `${BASE}/wp-content/uploads/categories/downloads/${encodeURIComponent(drawer)}/`;
    const files = [...new Set([...html.matchAll(/href="([^"]+)"/g)].map((m) => m[1]))]
      .filter((u) => u.startsWith(prefix) && !u.endsWith('/'))
      .map((url) => ({ name: decodeURIComponent(url.slice(prefix.length)).replace(/\.[^.]+$/, ''), ext: url.split('.').pop().toLowerCase(), url }))
      .sort((a, b) => a.name.localeCompare(b.name, 'en', { numeric: true }));
    groups.push({ id: drawer, title: drawer.replace(/^\d+_/, ''), files });
    console.log(`  ${drawer}: ${files.length} files`);
  }
  await save('downloads.json', groups);
}

// ---- Pages: about + contact ------------------------------------------------
async function syncPages() {
  console.log('Pages...');
  const pages = (await get(`${BASE}/wp-json/wp/v2/pages?per_page=100&_fields=slug,content,modified`)).body;
  const bySlug = Object.fromEntries(pages.map((p) => [p.slug, p]));

  if (bySlug['about-us']) await save('about.json', { html: cleanHtml(bySlug['about-us'].content.rendered), text: text(bySlug['about-us'].content.rendered) });

  const c = text(bySlug.contact?.content.rendered ?? '');
  const start = c.indexOf('Italy Turkey');
  const end = c.indexOf('Frequently Asked Questions');
  const offices = [];
  if (start >= 0 && end > start) {
    const block = c.slice(start + 'Italy Turkey'.length, end);
    for (const m of block.matchAll(/\s*(.+?)\s*Phone:\s*([+\d][\d\s\-+]*\d)\s*Mail:\s*(\S+@\S+)/g)) {
      offices.push({ address: m[1].trim(), phone: m[2].trim(), email: m[3].trim() });
    }
  }
  const hours = c.match(/We[’']re open (.+?)(?= Phone:)/)?.[1] ?? null;
  await save('contact.json', { generalEmail: 'info@sspworld.com', hours, website: BASE, offices });
  console.log(`  ${offices.length} offices`);
}

// ---- Run -------------------------------------------------------------------
const t0 = Date.now();
const products = await syncProducts();
await syncHome(products);
await syncNews();
await syncDownloads();
await syncPages();
// Only bump the version stamp when content changed, so apps can skip re-downloading.
if (stats.written > 0) await save('meta.json', { version: new Date().toISOString() });
console.log(`Done in ${((Date.now() - t0) / 1000).toFixed(0)}s: ${stats.written} written, ${stats.unchanged} unchanged -> ${OUT}`);
