// Fulltime relay: a small Cloudflare Worker that fetches ESPN's free football
// feeds for the app. The app asks this address first, so it does not matter
// whether the phone can look up ESPN's own address. Answers are cached for a
// short time at Cloudflare, and Cloudflare compresses them for the phone.
//
//   /site/apis/site/v2/sports/soccer/all/scoreboard?dates=20261205
//   /site/apis/site/v2/sports/soccer/all/summary?event=12345
//   /site/apis/v2/sports/soccer/eng.1/standings
//   /core/v2/sports/soccer/leagues/eng.1?lang=en&region=us

const HOSTS = {
  site: 'https://site.api.espn.com',
  core: 'https://sports.core.api.espn.com',
};

// How long (seconds) each kind of answer may be reused.
function ttlFor(path) {
  if (path.includes('/scoreboard')) return 20;
  if (path.includes('/summary')) return 20;
  if (path.includes('/standings')) return 600;
  if (path.includes('/leagues/')) return 86400;
  return 60;
}

const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, OPTIONS',
  'access-control-allow-headers': '*',
};

function reply(body, status, extra) {
  return new Response(body, {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...CORS, ...(extra || {}) },
  });
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    if (request.method !== 'GET') return reply('{"error":"GET only"}', 405);

    const url = new URL(request.url);
    const m = url.pathname.match(/^\/(site|core)(\/.*)$/);
    if (!m) return reply('{"ok":true,"service":"fulltime-relay"}', 200);

    const target = HOSTS[m[1]] + m[2] + url.search;
    const ttl = ttlFor(m[2]);
    const cache = caches.default;
    const key = new Request(target, { method: 'GET' });

    let hit = await cache.match(key);
    if (hit) {
      const r = new Response(hit.body, hit);
      r.headers.set('x-relay-cache', 'hit');
      return r;
    }

    let origin;
    try {
      origin = await fetch(target, {
        headers: {
          accept: 'application/json',
          'user-agent': 'Mozilla/5.0 (compatible; FulltimeRelay/1.0)',
        },
      });
    } catch (e) {
      return reply('{"error":"ESPN did not answer"}', 502);
    }

    const body = await origin.arrayBuffer();
    const out = new Response(body, {
      status: origin.status,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        'cache-control': 'public, max-age=' + ttl,
        'x-relay-cache': 'miss',
        ...CORS,
      },
    });
    // Keep good answers only; errors must not be remembered.
    if (origin.ok) ctx.waitUntil(cache.put(key, out.clone()));
    return out;
  },
};
