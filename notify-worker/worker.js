// 9etScore alerts: a Cloudflare Worker that wakes up every minute, looks at
// ESPN's free football feeds and sends finished push notifications through
// Firebase Cloud Messaging (FCM). The phone just shows what arrives.
//
// Who gets what is decided by FCM topics the app subscribes to:
//   t_<teamId>   a team the person follows        (e.g. t_243)
//   a_<alert>    an alert type switched on        (e.g. a_goal)
// A message goes to: (home team OR away team) AND alert type.
// Alert types: match_reminder, match_start, match_end, goal, lineups,
//              end_of_half, red_card, yellow_card, tips.
//
// Web address (same name as the relay's workers.dev address):
//   /                          health check
//   /config /ping /report      used by the app (public, see app.js)
//   /run?key=KEY&dry=1         one pass, shows what WOULD be sent (nothing sent or saved)
//   /test?key=KEY&topic=test   sends one test notification to a topic
//   /tips                      today's and recent Tips with their record and lock times (public, read by the app)
//   /tips/run?key=KEY&dry=1    one Tips pass, shows what WOULD be saved (dry=0 runs it for real)
//   /tips/reset?key=KEY        starts today's tips again (only if today has no tips yet)
//   /tips/switch?key=KEY&on=0  turns the whole Tips feature OFF (on=1 turns it on, no on= shows the state).
//                              Off: /tips says enabled:false with no tips (the app hides the Tips tab), and no new tips or pushes are made.
//   /tips/run?key=KEY&dry=1&debug=1   the same, and explains why the first matches did or did not pass

import { admin } from './admin.js';
import { appRoutes } from './app.js';
import { tipsTick, d1Store, tipsJson, resetEmptyDay } from './tips.js';

const ESPN = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
const TIPS_CRON = '*/5 * * * *'; // the Tips pass; the every-minute timer does the alerts
const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const TOKEN_URL = 'https://oauth2.googleapis.com/token';

const LOOKAHEAD_MS = 100 * 60 * 1000; // start tracking a match 100 min before kick-off
const KEEP_MS = 36 * 60 * 60 * 1000; // forget a match 36 h after kick-off
const MAX_SUMMARIES = 25; // match-detail lookups per pass (Cloudflare free plan allows 50 calls in total)

const CHANNELS = {
  goal: 'goals_v2',
  match_start: 'kickoff_v2',
  end_of_half: 'halftime_v2',
  match_end: 'fulltime_v2',
  red_card: 'red_v2',
  yellow_card: 'yellow_v2',
  lineups: 'lineups_v2',
  match_reminder: 'reminders_v2',
  tips: 'tips_v2',
};

// ---------- reading ESPN ----------

function leagueCodeOf(e) {
  const re = /\/league\/(?:_\/name\/)?([a-z0-9][a-z0-9._]*)/;
  for (const l of e.links || []) {
    const m = re.exec(String((l && l.href) || ''));
    if (m) return m[1];
  }
  return '';
}

export function parseEvent(e) {
  const comp = (e.competitions || [])[0];
  if (!comp) return null;
  const cs = comp.competitors || [];
  const h = cs.find((c) => c.homeAway === 'home');
  const a = cs.find((c) => c.homeAway === 'away');
  if (!h || !a) return null;
  const side = (c) => ({
    id: String((c.team && c.team.id) || ''),
    name: String((c.team && c.team.displayName) || ''),
    logo: (c.team && c.team.logo) || null,
    score: parseInt(c.score, 10) || 0,
  });
  const status = e.status || {};
  const type = status.type || {};
  return {
    id: String(e.id),
    home: side(h),
    away: side(a),
    state: type.state || 'pre',
    typeName: String(type.name || ''),
    detail: String(type.shortDetail || type.detail || ''),
    clock: String(status.displayClock || ''),
    kick: Date.parse(e.date) || 0,
    league: leagueCodeOf(e),
  };
}

function isHalftime(m) {
  return m.state === 'in' && (m.typeName === 'STATUS_HALFTIME' || /half\s*time|^ht$/i.test(m.detail));
}

function kindOf(e) {
  const t = String((e.type && e.type.text) || '').toLowerCase();
  if (/kickoff|kick off|start/.test(t)) return null;
  if (t.includes('disallow') || t.includes('no goal')) return null;
  if (t.includes('red card')) return 'red_card';
  if (t.includes('yellow')) return 'yellow_card';
  if (t.includes('substitution')) return null;
  if (e.scoringPlay === true || t.includes('goal') || t === 'penalty - scored') return 'goal';
  return null;
}

// Goals and cards from a match summary, in the order the feed lists them.
export function keyEventsOf(summary) {
  const out = [];
  for (const e of summary.keyEvents || []) {
    const kind = kindOf(e);
    if (!kind) continue;
    const parts = e.participants || [];
    const nameAt = (i) => {
      const a = parts[i] && parts[i].athlete;
      return String((a && (a.displayName || a.shortName)) || '');
    };
    const typeText = String((e.type && e.type.text) || '').toLowerCase();
    out.push({
      kind,
      clock: String((e.clock && e.clock.displayValue) || ''),
      teamId: String((e.team && e.team.id) || ''),
      player: nameAt(0),
      assist: kind === 'goal' ? nameAt(1) : '',
      own: kind === 'goal' && typeText.includes('own'),
    });
  }
  return out;
}

// Starting line-ups, once the feed has them: { home: '4-3-3', away: '4-4-2' }.
export function lineupsOf(summary) {
  const rosters = summary.rosters || [];
  let ready = 0;
  const f = {};
  for (const r of rosters) {
    const starters = (r.roster || []).filter((p) => p.starter === true).length;
    if (starters >= 9) ready++;
    f[r.homeAway] = typeof r.formation === 'string' ? r.formation : '';
  }
  return ready >= 2 ? { home: f.home || '', away: f.away || '' } : null;
}

// ---------- deciding what to send ----------

function makeAlert(type, m, title, body, image) {
  const teams = [m.home.id, m.away.id].filter(Boolean).map((id) => `'t_${id}' in topics`);
  // The bell on one match: phones that tapped it are in topic m_<matchId>.
  if (type !== 'tips') teams.push(`'m_${m.id}' in topics`);
  return {
    type,
    matchId: m.id,
    league: m.league,
    title,
    body,
    image: image || null,
    condition: `(${teams.join(' || ')}) && 'a_${type}' in topics`,
  };
}

// All competitions by default. Set a LEAGUES variable ("eng.1,esp.1") to watch only some.
function allowList(env) {
  const v = (env.LEAGUES || '').trim();
  if (!v || v === '*') return null;
  return new Set(v.split(',').map((x) => x.trim()).filter(Boolean));
}

// One pass. `io` supplies the clock, ESPN, saved state and sending, so the
// same code runs for real and in tests.
export async function run(env, io) {
  const now = io.now();
  const state = { m: (await io.load()) || {} };
  const snap = {};
  for (const id of Object.keys(state.m)) snap[id] = JSON.stringify(state.m[id]);

  const { events, leagueNames } = await io.scoreboards(now);
  const allow = allowList(env);
  const alerts = [];
  const seenLeagues = {};
  let used = 0;
  const summary = async (m) => (used >= MAX_SUMMARIES ? null : (used++, io.summary(m)));

  for (const raw of events) {
    const m = parseEvent(raw);
    if (!m || !m.kick) continue;
    if (m.league) seenLeagues[m.league] = (seenLeagues[m.league] || 0) + 1;
    // A match whose league code cannot be read is let through, not dropped.
    if (allow && m.league && !allow.has(m.league)) continue;

    let st = state.m[m.id];
    if (!st) {
      if (m.state === 'post') continue;
      if (m.state === 'pre' && m.kick - now > LOOKAHEAD_MS) continue;
      // First sight: remember where things stand, announce nothing old.
      st = state.m[m.id] = {
        k: m.kick,
        s: m.state,
        h: m.home.score,
        a: m.away.score,
        ga: m.home.score + m.away.score,
        r: m.state === 'pre' ? 0 : null,
        y: m.state === 'pre' ? 0 : null,
        ht: isHalftime(m) ? 1 : 0,
        rem: 0,
        lu: 0,
      };
    }

    const H = m.home.name;
    const A = m.away.name;
    const line = `${H} ${m.home.score}-${m.away.score} ${A}`;
    const league = leagueNames[m.league] || '';
    const mk = (type, title, body, image) => alerts.push(makeAlert(type, m, title, body, image));
    const teamName = (id) => (id === m.home.id ? H : id === m.away.id ? A : '');
    const prev = st.s;

    if (m.state === 'pre') {
      const mins = (m.kick - now) / 60000;
      if (!st.rem && mins <= 15 && mins > -10) {
        st.rem = 1;
        mk('match_reminder', 'Match starting soon', `${H} vs ${A}`, m.home.logo);
      }
      if (!st.lu && mins <= 90 && Math.floor(now / 60000) % 2 === 0) {
        const s = await summary(m);
        const lu = s && lineupsOf(s);
        if (lu) {
          st.lu = 1;
          const body = lu.home && lu.away ? `${H} (${lu.home}) vs ${A} (${lu.away})` : `${H} vs ${A}`;
          mk('lineups', 'Lineups are out', body, m.home.logo);
        }
      }
    }

    if (m.state === 'in' && prev === 'pre') {
      mk('match_start', 'Match started', `${H} vs ${A}`, m.home.logo);
    }

    const wasLive = prev === 'in';
    if (m.state === 'in' || (m.state === 'post' && wasLive)) {
      const s = await summary(m);
      const evs = s ? keyEventsOf(s) : null;

      // Goals: the score is the truth; the summary only adds who scored.
      const goalsNow = m.home.score + m.away.score;
      if (goalsNow < st.ga) st.ga = goalsNow; // a goal was taken back
      if (goalsNow > st.ga) {
        const n = goalsNow - st.ga;
        const named = (evs || []).filter((e) => e.kind === 'goal').slice(-n);
        for (let i = 0; i < n - named.length; i++) {
          const homeUp = m.home.score > st.h;
          mk('goal', 'GOAL!', line, homeUp ? m.home.logo : m.away.logo);
        }
        for (const e of named) {
          let scorerSide = e.teamId === m.home.id ? m.home : e.teamId === m.away.id ? m.away : null;
          if (scorerSide && e.own) scorerSide = scorerSide === m.home ? m.away : m.home;
          const who = e.player
            ? e.own
              ? `${e.player} (${teamName(e.teamId)}), ${line}`
              : `${e.player}${e.assist ? ` (assist ${e.assist})` : ''}, ${line}`
            : line;
          const title = `${e.own ? 'Own goal!' : 'GOAL!'} ${e.clock}`.trim();
          mk('goal', title, who, (scorerSide || m.home).logo);
        }
        st.ga = goalsNow;
      }

      // Cards.
      if (evs) {
        const reds = evs.filter((e) => e.kind === 'red_card');
        const yels = evs.filter((e) => e.kind === 'yellow_card');
        if (st.r === null || st.y === null) {
          st.r = reds.length;
          st.y = yels.length;
        } else {
          for (const e of reds.slice(st.r)) {
            mk('red_card', `Red card · ${line}`, `${e.player || 'A player'} (${teamName(e.teamId)}) was sent off${e.clock ? ` at ${e.clock}` : ''}`, null);
          }
          for (const e of yels.slice(st.y)) {
            mk('yellow_card', `Yellow card ${e.clock}`.trim(), `${e.player || 'A player'} (${teamName(e.teamId)}), ${line}`, null);
          }
          st.r = Math.max(st.r, reds.length);
          st.y = Math.max(st.y, yels.length);
        }
      }

      if (m.state === 'in') {
        const ht = isHalftime(m);
        if (ht && !st.ht) mk('end_of_half', 'Half time', line, m.home.logo);
        st.ht = ht ? 1 : 0;
      } else {
        mk('match_end', 'Full time', line, m.home.logo);
      }
    }

    st.s = m.state;
    st.h = m.home.score;
    st.a = m.away.score;
  }

  for (const id of Object.keys(state.m)) {
    if (now - state.m[id].k > KEEP_MS) delete state.m[id];
  }

  // Save only the matches that changed (D1 counts every row written).
  const changed = {};
  for (const id of Object.keys(state.m)) if (snap[id] !== JSON.stringify(state.m[id])) changed[id] = state.m[id];
  const removed = Object.keys(snap).filter((id) => !(id in state.m));
  if (!io.dry && (Object.keys(changed).length || removed.length)) await io.save(changed, removed);

  const results = [];
  if (!io.dry) {
    for (const a of alerts) {
      try {
        results.push(await io.send(a));
      } catch (err) {
        results.push({ ok: false, error: String(err) });
      }
    }
  }
  return { tracked: Object.keys(state.m).length, alerts, results, leaguesSeen: seenLeagues };
}

// ---------- sending through FCM ----------

let tokenCache = { token: '', exp: 0 };

function b64u(bytes) {
  let s = '';
  for (const b of new Uint8Array(bytes)) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function accessToken(sa) {
  const nowS = Math.floor(Date.now() / 1000);
  if (tokenCache.token && tokenCache.exp - 60 > nowS) return tokenCache.token;
  const enc = new TextEncoder();
  const head = b64u(enc.encode(JSON.stringify({ alg: 'RS256', typ: 'JWT' })));
  const claims = b64u(
    enc.encode(JSON.stringify({ iss: sa.client_email, scope: FCM_SCOPE, aud: TOKEN_URL, iat: nowS, exp: nowS + 3600 })),
  );
  const der = Uint8Array.from(atob(sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '')), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, enc.encode(`${head}.${claims}`));
  const res = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${head}.${claims}.${b64u(sig)}`,
    }),
  });
  const j = await res.json();
  if (!res.ok || !j.access_token) throw new Error('Google sign-in failed: ' + JSON.stringify(j));
  tokenCache = { token: j.access_token, exp: nowS + (j.expires_in || 3600) };
  return tokenCache.token;
}

export function buildMessage(a) {
  const noTag = a.type === 'goal' || a.type === 'red_card' || a.type === 'yellow_card';
  const message = {
    notification: { title: a.title, body: a.body || '', ...(a.image ? { image: a.image } : {}) },
    data: { type: String(a.type), matchId: String(a.matchId || ''), leagueCode: String(a.league || ''), ...(a.nid ? { nid: String(a.nid) } : {}), ...(a.open ? { open: String(a.open) } : {}), ...(a.url ? { url: String(a.url) } : {}) },
    android: {
      priority: 'HIGH',
      notification: {
        channel_id: CHANNELS[a.type] || 'general_v2',
        ...(a.tag ? { tag: String(a.tag) } : noTag || !a.matchId ? {} : { tag: `${a.matchId}_${a.type}` }),
      },
    },
  };
  if (a.topic) message.topic = a.topic;
  else message.condition = a.condition;
  return { message };
}

async function sendFcm(env, a) {
  if (!env.FCM_SERVICE_ACCOUNT) return { ok: false, error: 'FCM_SERVICE_ACCOUNT is not set' };
  const sa = JSON.parse(env.FCM_SERVICE_ACCOUNT);
  const token = await accessToken(sa);
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify(buildMessage(a)),
  });
  return { ok: res.ok, status: res.status, text: res.ok ? '' : (await res.text()).slice(0, 300) };
}

// ---------- the real world ----------

async function getJson(url) {
  try {
    const res = await fetch(url, {
      headers: { accept: 'application/json', 'user-agent': 'Mozilla/5.0 (compatible; 9etScoreNotify/1.0)' },
      cf: { cacheTtl: 15, cacheEverything: true },
    });
    return res.ok ? await res.json() : null;
  } catch (_) {
    return null;
  }
}

function ymd(ms) {
  const d = new Date(ms);
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getUTCFullYear()}${p(d.getUTCMonth() + 1)}${p(d.getUTCDate())}`;
}

function realIO(env, dry) {
  return {
    dry,
    now: () => Date.now(),
    async load() {
      const { results } = await env.DB.prepare('SELECT id, data FROM matches').all();
      const m = {};
      for (const r of results || []) {
        try {
          m[r.id] = JSON.parse(r.data);
        } catch (_) {}
      }
      return m;
    },
    async save(changed, removed) {
      const up = Object.entries(changed).map(([id, st]) =>
        env.DB.prepare('INSERT INTO matches (id, k, data) VALUES (?1, ?2, ?3) ON CONFLICT(id) DO UPDATE SET k = ?2, data = ?3')
          .bind(id, st.k, JSON.stringify(st)),
      );
      const del = removed.map((id) => env.DB.prepare('DELETE FROM matches WHERE id = ?1').bind(id));
      const all = [...up, ...del];
      for (let i = 0; i < all.length; i += 50) await env.DB.batch(all.slice(i, i + 50));
    },
    async scoreboards(now) {
      const days = [-1, 0, 1].map((d) => ymd(now + d * 86400000));
      const all = await Promise.all(days.map((d) => getJson(`${ESPN}/all/scoreboard?dates=${d}`)));
      const seen = new Map();
      const leagueNames = {};
      const leagueIds = {};
      for (const j of all) {
        if (!j) continue;
        for (const l of j.leagues || []) {
          if (l.slug && l.name) leagueNames[l.slug] = l.name;
          if (l.id) leagueIds[String(l.id)] = { slug: l.slug || '', name: l.name || '' };
        }
        for (const e of j.events || []) seen.set(String(e.id), e);
      }
      return { events: [...seen.values()], leagueNames, leagueIds };
    },
    async summary(m) {
      const urls = [...(m.league ? [`${ESPN}/${m.league}/summary?event=${m.id}`] : []), `${ESPN}/all/summary?event=${m.id}`];
      for (const u of urls) {
        const j = await getJson(u);
        if (j) return j;
      }
      return null;
    },
    send: (a) => sendFcm(env, a),
  };
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body, null, 2), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8' },
  });
}

// ---------- feedback from the app ----------

const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type' };

export async function saveFeedback(env, request) {
  let body;
  try { body = await request.json(); } catch { return json({ ok: false }, 400); }
  const msg = String(body.message || '').trim().slice(0, 2000);
  const contact = String(body.contact || '').trim().slice(0, 200);
  const ver = String(body.version || '').slice(0, 20);
  if (msg.length < 3) return json({ ok: false, error: 'empty' }, 400);
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  const now = Date.now();
  const recent = await env.DB.prepare('SELECT COUNT(*) AS n FROM feedback WHERE ip = ? AND at > ?')
    .bind(ip, now - 3600000).first();
  if ((recent?.n || 0) >= 5) return json({ ok: false, error: 'slow down' }, 429);
  await env.DB.prepare('INSERT INTO feedback (at, message, contact, ip, version) VALUES (?, ?, ?, ?, ?)')
    .bind(now, msg, contact, ip, ver).run();
  return json({ ok: true });
}

// The Tips pass reads the same ESPN feeds as the alerts, plus D1 for what it has saved.
function tipsIO(env, dry) {
  const base = realIO(env, dry);
  return {
    dry,
    now: base.now,
    store: d1Store(env.DB),
    summary: base.summary,
    send: base.send,
    async scoreboards(now) {
      const { events, leagueNames, leagueIds } = await base.scoreboards(now);
      const matches = [];
      for (const e of events) {
        const m = parseEvent(e);
        if (!m) continue;
        // The "all" scoreboard often has no league link. Use the league id inside the event uid (l:700) instead.
        if (!m.league) {
          const comp = (e.competitions || [])[0] || {};
          const id = (/l:(\d+)/.exec(`${e.uid || ''} ${comp.uid || ''}`) || [])[1];
          const info = id && (leagueIds || {})[id];
          if (info) {
            m.league = info.slug || '';
            if (info.slug && info.name) leagueNames[info.slug] = info.name;
            else if (info.name) m.leagueName = info.name;
          }
        }
        matches.push(m);
      }
      return { matches, leagueNames };
    },
  };
}

// The owner's switch for the whole Tips feature (a Play Store safety valve).
// Off when the TIPS_ENABLED variable is 0 or when /tips/switch turned it off. Any doubt means on.
export async function tipsEnabled(env) {
  if (['0', 'false', 'off'].includes(String(env.TIPS_ENABLED || '').trim().toLowerCase())) return false;
  try {
    const row = await env.DB.prepare('SELECT enabled FROM tips_switch WHERE id = 1').first();
    return !row || !!row.enabled;
  } catch (_) {
    return true;
  }
}

export default {
  async scheduled(event, env, ctx) {
    if (event.cron === TIPS_CRON) {
      ctx.waitUntil((async () => {
        if (!(await tipsEnabled(env))) return;
        await tipsTick(tipsIO(env, false));
      })().catch((e) => console.log('tips pass failed', String(e))));
      return;
    }
    ctx.waitUntil(run(env, realIO(env, false)).catch((e) => console.log('pass failed', String(e))));
  },

  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/') return json({ ok: true, service: '9etscore-notify' });
    if (url.pathname === '/feedback' && request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    if (url.pathname === '/feedback' && request.method === 'POST') {
      try { return await saveFeedback(env, request); } catch (e) { return json({ ok: false }, 500); }
    }
    if (url.pathname === '/tips' && request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    if (url.pathname === '/tips' && request.method === 'GET') {
      try {
        if (!(await tipsEnabled(env))) {
          const off = { enabled: false, generated: Date.now(), today: { day: '', published: false }, record: { safe: { won: 0, lost: 0 }, bold: { won: 0, lost: 0 } }, tips: [] };
          return new Response(JSON.stringify(off), {
            headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'public, max-age=60', ...CORS },
          });
        }
        const body = await tipsJson(d1Store(env.DB), Date.now());
        return new Response(JSON.stringify(body), {
          headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'public, max-age=60', ...CORS },
        });
      } catch (e) { return json({ ok: false }, 500); }
    }
    if (url.pathname === '/admin' || url.pathname.startsWith('/admin/')) {
      try { return await admin(env, request, sendFcm); } catch (e) { return json({ error: 'Server error. Try again.' }, 500); }
    }
    if (['/config', '/ping', '/report'].includes(url.pathname)) {
      try {
        const res = await appRoutes(env, request);
        if (res) return res;
      } catch (e) { return json({ ok: false }, 500); }
    }
    const authed = env.ADMIN_KEY && url.searchParams.get('key') === env.ADMIN_KEY;
    if (!authed) return json({ error: 'key missing or wrong' }, 401);

    if (url.pathname === '/feedback') {
      const { results } = await env.DB.prepare('SELECT id, at, message, contact, version FROM feedback ORDER BY id DESC LIMIT 50').all();
      return json({ count: results.length, newestFirst: results.map((r) => ({ ...r, at: new Date(r.at).toISOString() })) });
    }
    if (url.pathname === '/run') {
      const dry = url.searchParams.get('dry') !== '0';
      return json(await run(env, realIO(env, dry)));
    }
    if (url.pathname === '/tips/switch') {
      const on = url.searchParams.get('on');
      if (on === '0' || on === '1') {
        await env.DB.prepare('INSERT INTO tips_switch (id, enabled, changed) VALUES (1, ?1, ?2) ON CONFLICT(id) DO UPDATE SET enabled = ?1, changed = ?2')
          .bind(Number(on), Date.now()).run();
      }
      const now = await tipsEnabled(env);
      return json({ ok: true, tipsEnabled: now, note: now ? 'Tips are ON' : 'Tips are OFF. The app hides the Tips tab the next time it loads.' });
    }
    if (url.pathname === '/tips/reset') return json(await resetEmptyDay(env.DB, Date.now()));
    if (url.pathname === '/tips/run') {
      const dry = url.searchParams.get('dry') !== '0';
      const io = tipsIO(env, dry);
      io.debug = dry && url.searchParams.get('debug') === '1'; // &debug=1 explains why matches did or did not pass
      return json(await tipsTick(io));
    }
    if (url.pathname === '/test') {
      const a = {
        type: 'goal',
        topic: url.searchParams.get('topic') || 'test',
        title: url.searchParams.get('title') || 'GOAL! 30\'',
        body: url.searchParams.get('body') || 'Gabriel Suazo (assist Juan Iglesias), Sevilla 2-1 Málaga',
        matchId: 'test',
      };
      return json(await sendFcm(env, a));
    }
    return json({ error: 'not found' }, 404);
  },
};
