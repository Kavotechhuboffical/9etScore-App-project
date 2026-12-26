// What the app itself asks for: the owner's controls, the install count and
// "received" / "opened" notes about notifications. No names, phone numbers or
// IP addresses are saved here, only a random ID the app makes for itself.

const reply = (d, status = 200, cache = 'no-store') =>
  new Response(JSON.stringify(d), { status, headers: { 'content-type': 'application/json', 'cache-control': cache } });

export const DEFAULTS = { adsOn: true, gapMinutes: 1, minBuild: 0 };
const ID = /^[0-9a-f]{32}$/;

export async function readConfig(env) {
  const r = await env.DB.prepare('SELECT ads_on, gap_minutes, min_build FROM app_config WHERE id = 1').first();
  return r ? { adsOn: !!r.ads_on, gapMinutes: r.gap_minutes, minBuild: r.min_build } : { ...DEFAULTS };
}

// Returns a Response, or null when the address is not one of these.
export async function appRoutes(env, request, now = Date.now()) {
  const path = new URL(request.url).pathname;
  if (path === '/config' && request.method === 'GET') return reply(await readConfig(env), 200, 'public, max-age=60');
  if ((path !== '/ping' && path !== '/report') || request.method !== 'POST') return null;
  const b = (await request.json().catch(() => null)) || {};
  const id = String(b.id || '');
  if (!ID.test(id)) return reply({ ok: false }, 400);
  if (path === '/ping') {
    const n = Number(b.build);
    const build = Number.isInteger(n) && n > 0 && n < 100000 ? n : 0;
    await env.DB.prepare('INSERT INTO installs (id, first_at, last_at, build) VALUES (?1, ?2, ?2, ?3) ON CONFLICT(id) DO UPDATE SET last_at = ?2, build = ?3')
      .bind(id, now, build).run();
    return reply({ ok: true });
  }
  const nid = Number(b.nid);
  const kind = String(b.kind || '');
  if (!Number.isInteger(nid) || !['received', 'opened'].includes(kind)) return reply({ ok: false }, 400);
  // Only notifications the owner really sent are counted, once per phone.
  if (!(await env.DB.prepare('SELECT 1 AS y FROM admin_sent WHERE at = ?1').bind(nid).first())) return reply({ ok: false }, 404);
  // Opening it means it arrived, even if the "received" note got lost.
  for (const k of kind === 'opened' ? ['received', 'opened'] : ['received']) {
    await env.DB.prepare('INSERT OR IGNORE INTO app_reports (nid, kind, id) VALUES (?1, ?2, ?3)').bind(nid, k, id).run();
  }
  return reply({ ok: true });
}
