// Extracts the product tabs (technical details, user manual, fixtures, media) from a product page.
// These tabs come from the "yikes" custom-tabs plugin and the file-manager plugin and have no REST
// endpoint, so the rendered page is the only source.

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', hellip: '…', ndash: '–', mdash: '—', times: '×', deg: '°', plusmn: '±' };
const decode = (s) =>
  s
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&([a-z]+);/gi, (m, n) => entities[n.toLowerCase()] ?? m);
const text = (html = '') =>
  decode(html.replace(/<(script|style)[\s\S]*?<\/\1>/gi, '').replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]+>/g, ' ')).replace(/\s+/g, ' ').trim();

const TABS = ['description', 'technical-details', 'user-manual', 'fixtures', 'media'];
// Where the last tab panel ends and the rest of the page (related products etc.) begins.
const AFTER_TABS = ['<div id="gap-', 'class="up-sells', 'class="related', 'product-footer', '<footer'];

function panels(html) {
  const starts = [];
  for (const m of html.matchAll(/<div[^>]+id="tab-([a-z\-]+)"[^>]*role="tabpanel"[^>]*>/g)) {
    if (TABS.includes(m[1])) starts.push({ name: m[1], from: m.index + m[0].length });
  }
  const out = {};
  starts.forEach((s, i) => {
    let end = i + 1 < starts.length ? starts[i + 1].from : html.length;
    if (i + 1 >= starts.length) {
      for (const marker of AFTER_TABS) {
        const at = html.indexOf(marker, s.from);
        if (at > 0 && at < end) end = at;
      }
    }
    out[s.name] = html.slice(s.from, end);
  });
  return out;
}

function files(segment = '') {
  const seen = new Set();
  const list = [];
  for (const m of segment.matchAll(/<a[^>]+href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g)) {
    const url = decode(m[1]);
    if (!url.includes('/wp-content/uploads/') || seen.has(url)) continue;
    seen.add(url);
    const file = decodeURIComponent(url.split('/').pop().split('?')[0]);
    // The link text is just a file-type icon, so the name comes from the file name.
    list.push({ name: file.replace(/\.[^.]+$/, ''), ext: file.split('.').pop().toLowerCase(), url });
  }
  return list;
}

function specs(segment = '') {
  const rows = [];
  for (const table of segment.matchAll(/<table[\s\S]*?<\/table>/g)) {
    for (const tr of table[0].matchAll(/<tr[\s\S]*?<\/tr>/g)) {
      const cells = [...tr[0].matchAll(/<t[dh][^>]*>([\s\S]*?)<\/t[dh]>/g)].map((c) => text(c[1]));
      if (cells.every((c) => !c)) continue;
      if (cells.length >= 2 && /^specification$/i.test(cells[0]) && /^value$/i.test(cells[1])) continue;
      rows.push(cells.length === 1 ? [cells[0], ''] : [cells[0], cells.slice(1).join(' ')]);
    }
  }
  return rows;
}

function media(segment = '') {
  const images = [...new Set([...segment.matchAll(/<img[^>]+src="([^"]+)"/g)].map((m) => decode(m[1])).filter((u) => !u.startsWith('data:')))];
  const videos = [...new Set([...segment.matchAll(/(?:<iframe[^>]+src|<video[^>]+src|<source[^>]+src)="([^"]+)"/g)].map((m) => decode(m[1])))];
  const body = text(segment.replace(/<h2[\s\S]*?<\/h2>/, ''));
  const placeholder = /will be added soon/i.test(body) && !images.length && !videos.length;
  return { images, videos, note: placeholder ? '' : images.length || videos.length ? '' : body };
}

/** Returns { specs, manuals, fixtures, media } for one product page; empty parts are empty arrays. */
export function parseProductPage(html) {
  const p = panels(html);
  return {
    specs: specs(p['technical-details']),
    manuals: files(p['user-manual']),
    fixtures: files(p.fixtures),
    media: media(p.media),
  };
}
