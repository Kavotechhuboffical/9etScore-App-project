// 9etScore Tips: the daily tips engine that runs inside the notify Worker.
//
// Just after midnight (Nigeria time) it looks at the day's matches, reads each team's last 5 results
// and the last meetings from ESPN's match summary, works out a goal estimate for the match, and
// keeps the few best matches as tips. A tip is LOCKED when it is saved: it is
// never changed or deleted, only marked won, lost or void when the match ends.
//
// Markets (the Safe or Bold tier is decided per match by how likely the market is, see MARKETS):
//   result:  home_win, away_win, dc_home (home or draw), dc_away (away or draw), dc_12 (either team wins)
//   goals:   over15, under35, over25, under25
//   scoring: btts (both teams to score), btts_no
// No odds are used or shown anywhere.

import { POPULAR, TIMED, DAY_CAP, goalTimes, pastIds, timedResult, pickTimed, meetingIds, leagueOf } from './early.js';

import { isBig, pickBig, chooseBig, BIG_MARKETS } from './big.js';

const DAY_MS = 86400000;
const MIN_MS = 60000;

export const TZ_OFFSET_MS = 60 * MIN_MS; // Nigeria is UTC+1: a tips day starts at 12:00am Nigeria time
export const MAX_SCANS = 20; // match summaries per pass (free plan: 50 outside calls, a summary may try 2 addresses)
export const PUBLISH_AFTER_MS = 45 * MIN_MS; // publish at the latest 45 minutes after the day's first pass
export const MIN_LEAD_MS = 30 * MIN_MS; // a tip must kick off at least 30 minutes after it is published
export const CAP = { safe: 3, bold: 2 }; // at most this many tips a day
const OLD_MS = 48 * 60 * MIN_MS; // a tip still open 48 h after kick-off is voided
const VOID_NAMES = /POSTPON|CANCEL|ABANDON|SUSPEND|FORFEIT|WALKOVER/;

// ---------- reading the ESPN summary ----------

const num = (v) => {
  const n = parseInt(v, 10);
  return Number.isFinite(n) ? n : null;
};

// Goals of the team the event is about: { own, opp }, or null if unknown.
function ownOpp(e) {
  const away = String(e.atVs || '').trim() === '@';
  const h = num(e.homeTeamScore);
  const a = num(e.awayTeamScore);
  if (h !== null && a !== null) return away ? { own: a, opp: h } : { own: h, opp: a };
  const m = /(\d+)\s*-\s*(\d+)/.exec(String(e.score || ''));
  const r = String(e.gameResult || '').toUpperCase();
  if (m && (r === 'W' || r === 'D' || r === 'L')) {
    const x = +m[1];
    const y = +m[2];
    const hi = Math.max(x, y);
    const lo = Math.min(x, y);
    return r === 'W' ? { own: hi, opp: lo } : r === 'L' ? { own: lo, opp: hi } : { own: x, opp: y };
  }
  return null;
}

// Last 5 results of one team, newest first: [{ gf, ga }].
export function formGames(summary, teamId) {
  // ESPN names it differently in different feeds. Real soccer summaries use lastFiveGames.
  const lists = [summary.lastFiveGames || [], ((summary.boxscore || {}).form) || [], summary.form || []];
  for (const list of lists) {
    for (const f of list) {
      if (String((f.team || {}).id || '') !== String(teamId)) continue;
      const out = [];
      for (const e of f.events || []) {
        const s = ownOpp(e);
        if (s) out.push({ gf: s.own, ga: s.opp, t: Date.parse(e.gameDate) || 0 });
      }
      out.sort((x, y) => y.t - x.t);
      if (out.length) return out.slice(0, 5);
    }
  }
  return [];
}

// Earlier meetings, newest first, from the point of view of THIS fixture:
// [{ hg, ag }] = goals of this fixture's home team and away team.
export function meetingsOf(summary, homeId, awayId) {
  for (const entry of summary.headToHeadGames || []) {
    const entryId = String((entry.team || {}).id || '');
    if (entryId && entryId !== String(homeId) && entryId !== String(awayId)) continue;
    const ownIsHome = !entryId || entryId === String(homeId);
    const out = [];
    for (const e of entry.events || []) {
      const s = ownOpp(e);
      if (!s) continue;
      out.push({ hg: ownIsHome ? s.own : s.opp, ag: ownIsHome ? s.opp : s.own, t: Date.parse(e.gameDate) || 0 });
    }
    out.sort((x, y) => y.t - x.t);
    if (out.length) return out.slice(0, 5);
  }
  return seasonMeetings(summary, homeId, awayId);
}

// Fallback: ESPN's seasonseries lists the meetings of these two teams in this season,
// each with two competitors. Read it carefully, any odd entry is skipped.
function seasonMeetings(summary, homeId, awayId) {
  const out = [];
  const series = Array.isArray(summary.seasonseries) ? summary.seasonseries : [];
  for (const s of series) {
    for (const e of (s && s.events) || []) {
      const cs = (e && e.competitors) || [];
      const score = (c) => num(c && c.score && typeof c.score === 'object' ? c.score.value ?? c.score.displayValue : c && c.score);
      const h = cs.find((c) => String((c.team || {}).id || c.id || '') === String(homeId));
      const a = cs.find((c) => String((c.team || {}).id || c.id || '') === String(awayId));
      if (!h || !a) continue;
      const hg = score(h);
      const ag = score(a);
      if (hg === null || ag === null) continue;
      out.push({ hg, ag, t: Date.parse(e.date) || 0 });
    }
  }
  out.sort((x, y) => y.t - x.t);
  return out.slice(0, 5);
}

// ---------- the numbers: a goal estimate for the match ----------
//
// Counting "4 of the last 5" is not enough on its own: 5 games are a small sample. So every match also
// gets a goal estimate. Each team's last 5 games are pulled toward the average team (SHRINK), the
// attack of one side is set against the defence of the other, and the earlier meetings nudge the result.
// From the two goal estimates we work out how likely every final score is (Poisson, with the usual
// small correction for 0-0 and 1-1), and from that how likely each market is. A tip needs BOTH:
// the form checks pass AND the market is likely enough. Nothing here uses or shows odds.

const AVG_TEAM = 1.32; // goals one team scores in an average match
const AVG_HOME = 1.5; // an average home team
const AVG_AWAY = 1.15; // an average away team
const SHRINK = 8; // the league average counts like this many extra games (tuned so a stated chance matches what happens)
const MEET_WEIGHT = 0.15; // how much the last meetings move the estimate
const GRID = 10; // scores up to 10 goals for one side are counted
const RHO = -0.1; // draw correction (more 0-0 and 1-1 than plain Poisson gives)

const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));

// Expected goals { home, away } for this fixture.
export function estimate(hf, af, ms) {
  const mean = (g, key) => g.reduce((s, x) => s + x[key], 0) / g.length;
  const pull = (g, key) => ((mean(g, key) * g.length) + SHRINK * AVG_TEAM) / (g.length + SHRINK) / AVG_TEAM;
  const hAtt = pull(hf, 'gf');
  const hDef = pull(hf, 'ga');
  const aAtt = pull(af, 'gf');
  const aDef = pull(af, 'ga');
  let home = AVG_HOME * hAtt * aDef;
  let away = AVG_AWAY * aAtt * hDef;
  if (ms.length >= 3) {
    const mh = ms.reduce((s, x) => s + x.hg, 0) / ms.length;
    const ma = ms.reduce((s, x) => s + x.ag, 0) / ms.length;
    home = home * (1 - MEET_WEIGHT) + mh * MEET_WEIGHT;
    away = away * (1 - MEET_WEIGHT) + ma * MEET_WEIGHT;
  }
  return { home: clamp(home, 0.25, 3.5), away: clamp(away, 0.2, 3.2) };
}

const poissonRow = (l) => {
  const p = [Math.exp(-l)];
  for (let k = 1; k <= GRID; k++) p.push((p[k - 1] * l) / k);
  return p;
};

// Every final score with its chance: [{ h, a, p }], adding up to 1.
export function scoreGrid(lh, la) {
  const ph = poissonRow(lh);
  const pa = poissonRow(la);
  const cells = [];
  let sum = 0;
  for (let h = 0; h <= GRID; h++) {
    for (let a = 0; a <= GRID; a++) {
      let p = ph[h] * pa[a];
      if (h === 0 && a === 0) p *= 1 - lh * la * RHO;
      else if (h === 0 && a === 1) p *= 1 + lh * RHO;
      else if (h === 1 && a === 0) p *= 1 + la * RHO;
      else if (h === 1 && a === 1) p *= 1 - RHO;
      cells.push({ h, a, p });
      sum += p;
    }
  }
  for (const c of cells) c.p /= sum;
  return cells;
}

// ---------- the checks ----------

const avgGoals = (g) => (g.reduce((s, x) => s + x.gf + x.ga, 0) / g.length).toFixed(1);
const times = (n, one, many) => `${n} ${n === 1 ? one : many}`;

// Goal-count markets: the same checks, a different rule for what counts as a hit.
const GOAL_RULES = {
  over15: {
    hit: (t) => t >= 2, phrase: '2 or more goals',
    good: 'games are busy', bad: 'games are quiet', mGood: 'They score when they meet', mBad: 'Past meetings were quiet',
  },
  under35: {
    hit: (t) => t <= 3, phrase: '3 goals or fewer',
    good: 'games are tight', bad: 'games are open', mGood: 'Few goals when they meet', mBad: 'Past meetings had many goals',
  },
  over25: {
    hit: (t) => t >= 3, phrase: '3 or more goals',
    good: 'games have goals', bad: 'games are quiet', mGood: 'Goals when they meet', mBad: 'Past meetings were quiet',
  },
  under25: {
    hit: (t) => t <= 2, phrase: '2 goals or fewer',
    good: 'games are tight', bad: 'games have goals', mGood: 'Few goals when they meet', mBad: 'Past meetings had goals',
  },
};

function goalChecks(spec, m, hf, af, ms) {
  const team = (name, g) => {
    const hits = g.filter((x) => spec.hit(x.gf + x.ga)).length;
    const ok = hits >= 4;
    return { ok, w: hits, title: `${name} ${ok ? spec.good : spec.bad}`, text: `${hits} of the last 5 matches had ${spec.phrase}. Average ${avgGoals(g)} goals a match.` };
  };
  const checks = [team(m.home.name, hf), team(m.away.name, af)];
  if (ms.length >= 3) {
    const hits = ms.filter((x) => spec.hit(x.hg + x.ag)).length;
    const ok = hits >= Math.ceil(0.75 * ms.length);
    checks.push({ ok, w: hits, title: ok ? spec.mGood : spec.mBad, text: `${hits} of the last ${ms.length} meetings had ${spec.phrase}.` });
  }
  return checks;
}

function bttsChecks(m, hf, af, ms) {
  const team = (name, g) => {
    const hits = g.filter((x) => x.gf >= 1).length;
    const ok = hits >= 4;
    return { ok, w: hits, title: ok ? `${name} score a lot` : `${name} often fail to score`, text: `Scored in ${hits} of the last 5 matches.` };
  };
  const checks = [team(m.home.name, hf), team(m.away.name, af)];
  if (ms.length >= 3) {
    const hits = ms.filter((x) => x.hg >= 1 && x.ag >= 1).length;
    const ok = hits >= Math.ceil(0.6 * ms.length);
    checks.push({ ok, w: hits, title: ok ? 'Both scored in past meetings' : 'Past meetings are mixed', text: `Both scored in ${hits} of the last ${ms.length} meetings.` });
  }
  return checks;
}

// Both teams to score: No. One side stays blank when a team scored nothing or kept a clean sheet.
function bttsNoChecks(m, hf, af, ms) {
  const team = (name, g) => {
    const hits = g.filter((x) => x.gf === 0 || x.ga === 0).length;
    const ok = hits >= 4;
    return { ok, w: hits, title: ok ? `${name} games have a blank side` : `${name} games see both score`, text: `In ${hits} of the last 5 matches at least one side did not score.` };
  };
  const checks = [team(m.home.name, hf), team(m.away.name, af)];
  if (ms.length >= 3) {
    const hits = ms.filter((x) => x.hg === 0 || x.ag === 0).length;
    const ok = hits >= Math.ceil(0.6 * ms.length);
    checks.push({ ok, w: hits, title: ok ? 'One side stayed blank when they met' : 'Both scored in past meetings', text: `In ${hits} of the last ${ms.length} meetings at least one side did not score.` });
  }
  return checks;
}

// Double chance: `side` is the team we say will not lose.
function dcChecks(m, hf, af, ms, side) {
  const fav = side === 'home' ? m.home.name : m.away.name;
  const other = side === 'home' ? m.away.name : m.home.name;
  const favGames = side === 'home' ? hf : af;
  const otherGames = side === 'home' ? af : hf;
  const needUnbeaten = side === 'home' ? 4 : 5; // away sides must be unbeaten in all 5
  const unbeaten = favGames.filter((x) => x.gf >= x.ga).length;
  const wins = otherGames.filter((x) => x.gf > x.ga).length;
  const checks = [
    { ok: unbeaten >= needUnbeaten, w: unbeaten, title: unbeaten >= needUnbeaten ? `${fav} are hard to beat` : `${fav} lose too often`, text: `${fav} did not lose in ${unbeaten} of the last 5 matches.` },
    {
      ok: wins <= 1, w: 5 - wins, title: wins <= 1 ? `${other} rarely win` : `${other} win often`,
      text: wins === 0 ? `${other} did not win in the last 5 matches.` : `${other} won ${wins} of the last 5 matches.`,
    },
  ];
  if (ms.length >= 3) {
    const hits = ms.filter((x) => (side === 'home' ? x.hg >= x.ag : x.ag >= x.hg)).length;
    const ok = hits >= Math.ceil(0.75 * ms.length);
    checks.push({ ok, w: hits, title: ok ? 'Good record in past meetings' : 'Past meetings are mixed', text: `${fav} did not lose ${hits} of the last ${ms.length} meetings.` });
  }
  return checks;
}

// One side wins outright: `side` is the team we say will win.
function winChecks(m, hf, af, ms, side) {
  const fav = side === 'home' ? m.home.name : m.away.name;
  const other = side === 'home' ? m.away.name : m.home.name;
  const favGames = side === 'home' ? hf : af;
  const otherGames = side === 'home' ? af : hf;
  const favWins = favGames.filter((x) => x.gf > x.ga).length;
  const otherWins = otherGames.filter((x) => x.gf > x.ga).length;
  const checks = [
    { ok: favWins >= 3, w: favWins, title: favWins >= 3 ? `${fav} are winning` : `${fav} do not win enough`, text: `${fav} won ${favWins} of the last 5 matches.` },
    {
      ok: otherWins <= 1, w: 5 - otherWins, title: otherWins <= 1 ? `${other} rarely win` : `${other} win often`,
      text: otherWins === 0 ? `${other} did not win in the last 5 matches.` : `${other} won ${otherWins} of the last 5 matches.`,
    },
  ];
  if (ms.length >= 3) {
    const hits = ms.filter((x) => (side === 'home' ? x.hg > x.ag : x.ag > x.hg)).length;
    const ok = hits >= Math.ceil(0.6 * ms.length);
    checks.push({ ok, w: hits, title: ok ? `${fav} beat them before` : 'Past meetings are mixed', text: `${fav} won ${hits} of the last ${ms.length} meetings.` });
  }
  return checks;
}

// Either team to win (no draw): neither team draws much.
function noDrawChecks(m, hf, af, ms) {
  const team = (name, g) => {
    const draws = g.filter((x) => x.gf === x.ga).length;
    const ok = draws <= 1;
    return { ok, w: 5 - draws, title: ok ? `${name} rarely draw` : `${name} draw often`, text: draws === 0 ? `${name} did not draw in the last 5 matches.` : `${name} drew ${draws} of the last 5 matches.` };
  };
  const checks = [team(m.home.name, hf), team(m.away.name, af)];
  if (ms.length >= 3) {
    const draws = ms.filter((x) => x.hg === x.ag).length;
    const ok = draws <= Math.floor(0.25 * ms.length);
    checks.push({ ok, w: ms.length - draws, title: ok ? 'They rarely draw when they meet' : 'Past meetings were often level', text: `${times(draws, 'meeting', 'meetings')} of the last ${ms.length} ended level.` });
  }
  return checks;
}

// ---------- the markets ----------
//
// win(h, a): does the tip win with this final score? It is used for settling AND for the chance.
// base:  how often this market lands in an average match (used to tell a real signal from a market that
//        almost always lands anyway).
// safe / bold: how likely the market must be (by our estimate) to be a Safe or a Bold tip. null = never.
//        A Home win or Away win is Safe only when one side is clearly stronger, otherwise it is Bold.
// Over 0.5 and Under 4.5 are left out on purpose: nearly every match passes them.
const MARKETS = {
  over15: { label: () => 'Over 1.5 goals', win: (h, a) => GOAL_RULES.over15.hit(h + a), base: 0.77, safe: 0.8, bold: null, checks: (m, hf, af, ms) => goalChecks(GOAL_RULES.over15, m, hf, af, ms) },
  under35: { label: () => 'Under 3.5 goals', win: (h, a) => GOAL_RULES.under35.hit(h + a), base: 0.8, safe: 0.82, bold: null, checks: (m, hf, af, ms) => goalChecks(GOAL_RULES.under35, m, hf, af, ms) },
  over25: { label: () => 'Over 2.5 goals', win: (h, a) => GOAL_RULES.over25.hit(h + a), base: 0.52, safe: null, bold: 0.6, checks: (m, hf, af, ms) => goalChecks(GOAL_RULES.over25, m, hf, af, ms) },
  under25: { label: () => 'Under 2.5 goals', win: (h, a) => GOAL_RULES.under25.hit(h + a), base: 0.48, safe: null, bold: 0.6, checks: (m, hf, af, ms) => goalChecks(GOAL_RULES.under25, m, hf, af, ms) },
  btts: { label: () => 'Both teams to score', win: (h, a) => h >= 1 && a >= 1, base: 0.52, safe: null, bold: 0.6, checks: bttsChecks },
  btts_no: { label: () => 'Both teams to score: No', win: (h, a) => h === 0 || a === 0, base: 0.48, safe: null, bold: 0.6, checks: bttsNoChecks },
  home_win: { label: (m) => `${m.home.name} to win`, win: (h, a) => h > a, base: 0.45, safe: 0.7, bold: 0.55, checks: (m, hf, af, ms) => winChecks(m, hf, af, ms, 'home') },
  away_win: { label: (m) => `${m.away.name} to win`, win: (h, a) => a > h, base: 0.29, safe: 0.7, bold: 0.55, checks: (m, hf, af, ms) => winChecks(m, hf, af, ms, 'away') },
  dc_home: { label: (m) => `${m.home.name} or draw`, win: (h, a) => h >= a, base: 0.71, safe: 0.82, bold: null, checks: (m, hf, af, ms) => dcChecks(m, hf, af, ms, 'home') },
  dc_away: { label: (m) => `${m.away.name} or draw`, win: (h, a) => a >= h, base: 0.55, safe: 0.8, bold: null, checks: (m, hf, af, ms) => dcChecks(m, hf, af, ms, 'away') },
  dc_12: { label: () => 'Either team to win', win: (h, a) => h !== a, base: 0.68, safe: 0.77, bold: null, checks: noDrawChecks },
};

export const MARKET_IDS = Object.keys(MARKETS);

// How far past its own bar a chance is, and which tier it earns.
function tierOf(spec, p) {
  if (spec.safe !== null && p >= spec.safe) return { tier: 'safe', bar: spec.safe };
  if (spec.bold !== null && p >= spec.bold) return { tier: 'bold', bar: spec.bold };
  return null;
}

// All markets with their checks and chance for one match.
function optionsFor(m, hf, af, ms) {
  const est = estimate(hf, af, ms);
  const grid = scoreGrid(est.home, est.away);
  const options = [];
  for (const [market, spec] of Object.entries(MARKETS)) {
    const p = grid.reduce((s, c) => (spec.win(c.h, c.a) ? s + c.p : s), 0);
    options.push({ market, spec, label: spec.label(m), p, checks: spec.checks(m, hf, af, ms) });
  }
  return { est, options };
}

// The tip for one match from its options, or null. Among the markets that qualify, a Safe one beats a
// Bold one; then the market the numbers like MOST compared with an average match (p / base) wins. That
// is what turns a clearly stronger side into "X to win" instead of a goals tip, and a goals-heavy match
// with no clear side into Over / Both teams to score.
function pick(m, est, options, hf, af, ms) {
  const found = [];
  for (const o of options) {
    // Both team checks must pass. The meetings check can make it stronger.
    if (!o.checks[0].ok || !o.checks[1].ok) continue;
    // Over 1.5 also needs proof from the meetings: 5 on record and every one with 2 or more goals.
    if (o.market === 'over15' && !(ms.length >= 5 && ms.every((x) => x.hg + x.ag >= 2))) continue;
    const t = tierOf(o.spec, o.p);
    if (!t) continue;
    const passedEvidence = o.checks.filter((c) => c.ok).length;
    const hasMeetings = o.checks.length === 3;
    const numbers = {
      ok: true,
      w: Math.round(o.p * 10),
      title: 'The numbers agree',
      text: `Our goal estimate for this match: ${m.home.name} ${est.home.toFixed(1)}, ${m.away.name} ${est.away.toFixed(1)}.`,
    };
    const checks = [...o.checks, numbers];
    const passed = passedEvidence + 1;
    found.push({
      market: o.market,
      tier: t.tier,
      label: o.label,
      strength: hasMeetings && passedEvidence === 3 && o.p >= t.bar + 0.03 ? 'strong' : 'good',
      passed,
      total: checks.length,
      score: Math.round((o.p - t.bar) * 1000) + passed * 10, // how far past its own bar, so different markets compare fairly
      chance: Math.round(o.p * 100), // owner debug only, never saved with the tip
      lift: o.p / o.spec.base,
      reasons: checks.map((c) => ({ ok: c.ok, title: c.title, text: c.text })),
      goals: { home: hf.map((x) => x.gf + x.ga), away: af.map((x) => x.gf + x.ga) },
    });
  }
  if (!found.length) return null;
  found.sort((a, b) => (b.tier === 'safe') - (a.tier === 'safe') || b.lift - a.lift || b.score - a.score);
  const { lift, ...best } = found[0];
  return best;
}

// The best tip for one match, or null. `m` is the parsed match, `summary` is ESPN's match summary.
export function analyse(m, summary) {
  const hf = formGames(summary, m.home.id);
  const af = formGames(summary, m.away.id);
  if (hf.length < 5 || af.length < 5) return null;
  const ms = meetingsOf(summary, m.home.id, m.away.id);
  const { est, options } = optionsFor(m, hf, af, ms);
  return pick(m, est, options, hf, af, ms);
}

// Goal timelines of past matches, from the cache first. `budget.left` counts outside calls.
async function timelines(io, ids, budget) {
  const got = (io.store.getTimes && (await io.store.getTimes(ids))) || new Map();
  const fresh = [];
  let complete = true;
  for (const id of ids) {
    if (got.has(id)) continue;
    if (budget.left <= 0) { complete = false; break; }
    budget.left--;
    const s = await io.summary({ id, league: '' });
    if (!s) { complete = false; continue; }
    const goals = goalTimes(s);
    // each game keeps its own team's id, so "scored" and "conceded" can be told apart
    got.set(id, goals);
    fresh.push({ id, goals });
  }
  if (!io.dry && fresh.length && io.store.saveTimes) await io.store.saveTimes(fresh);
  return { got, complete };
}

// A strong normal tip stays. Otherwise a big match may get a minute tip instead.
async function choose(io, m, summary, budget, lastChance) {
  if (!m.league) m.league = leagueOf(summary);
  const normal = analyse(m, summary);
  const big = isBig(m);
  if (!big && (!POPULAR.has(m.league) || (normal && normal.strength === 'strong'))) return { c: normal };
  const hf = formGames(summary, m.home.id);
  const af = formGames(summary, m.away.id);
  const ms = meetingsOf(summary, m.home.id, m.away.id);
  if (hf.length < 5 || af.length < 5) return { c: normal, b: big ? pickBig(m, null, hf, af, ms, null) : null };
  const h = pastIds(summary, m.home.id);
  const a = pastIds(summary, m.away.id);
  const { got, complete } = await timelines(io, [...new Set([...h, ...a, ...meetingIds(summary, m.kick)])], budget);
  if (!complete && !lastChance) return { wait: true };
  const own = (ids, team) => ids.map((id) => got.get(id) && Object.assign([...got.get(id)], { team: String(team) }));
  const est = estimate(hf, af, meetingsOf(summary, m.home.id, m.away.id));
  const timed = pickTimed(m, est, own(h, m.home.id), own(a, m.away.id), meetingIds(summary, m.kick).map((id) => got.get(id)));
  const goals = { home: hf.map((x) => x.gf + x.ga), away: af.map((x) => x.gf + x.ga) };
  const b = big ? { ...pickBig(m, est, hf, af, ms, timed), goals } : null;
  const useTimed = timed && POPULAR.has(m.league) && !(normal && normal.strength === 'strong');
  return { c: useTimed ? { ...timed, goals } : normal, b };
}

// For the debug view: why a match did or did not become a tip.
export function explain(m, summary) {
  const hf = formGames(summary, m.home.id);
  const af = formGames(summary, m.away.id);
  const ms = meetingsOf(summary, m.home.id, m.away.id);
  const out = {
    match: `${m.home.name} v ${m.away.name}`,
    homeGames: hf.length,
    awayGames: af.length,
    meetings: ms.length,
    lastFiveGames: !!summary.lastFiveGames,
    boxscoreForm: !!(summary.boxscore && summary.boxscore.form),
    form: !!summary.form,
    headToHead: !!summary.headToHeadGames,
  };
  if (hf.length >= 5 && af.length >= 5) {
    const { est, options } = optionsFor(m, hf, af, ms);
    out.expectedGoals = { home: +est.home.toFixed(2), away: +est.away.toFixed(2) };
    out.chances = Object.fromEntries(options.map((o) => [o.market, Math.round(o.p * 100)]));
    let best = null;
    for (const o of options) {
      const w = o.checks[0].w + o.checks[1].w;
      if (!best || w > best.w) best = { w, text: `${o.label}: ${o.checks[0].w} and ${o.checks[1].w} (need both to pass)` };
    }
    out.closest = best && best.text;
    const c = pick(m, est, options, hf, af, ms);
    out.passes = !!c;
    if (c) out.picked = `${c.label} (${c.tier}, ${c.strength}, about ${c.chance} percent)`;
  } else {
    out.reason = 'fewer than 5 recent games for one team';
  }
  return out;
}

// ---------- choosing the day's tips and settling them ----------

// rows: [{ match_id, kick, m, c }]. Returns the day's tips, earliest kick-off first.
export function chooseDaily(rows) {
  const rank = (a, b) =>
    (b.c.strength === 'strong') - (a.c.strength === 'strong') || POPULAR.has(b.m && b.m.league) - POPULAR.has(a.m && a.m.league) || b.c.score - a.c.score || a.kick - b.kick;
  const out = [];
  let timed = 0;
  for (const tier of ['safe', 'bold']) {
    const list = rows.filter((r) => r.c.tier === tier).sort(rank);
    out.push(...list.filter((r) => !TIMED[r.c.market] || timed++ < DAY_CAP).slice(0, CAP[tier]));
  }
  return out.sort((a, b) => a.kick - b.kick);
}

// 'won' or 'lost' for a finished match.
export function settleResult(market, hg, ag) {
  if (BIG_MARKETS[market]) return BIG_MARKETS[market](hg, ag) ? 'won' : 'lost';
  const spec = MARKETS[market];
  if (!spec) return 'void';
  return spec.win(hg, ag) ? 'won' : 'lost';
}

// ---------- one pass ----------

// The Nigeria calendar date (yyyy-mm-dd) at this moment.
const dayKey = (ms) => new Date(ms + TZ_OFFSET_MS).toISOString().slice(0, 10);

// 12:00am Nigeria time of the current day, as a UTC timestamp.
const windowStart = (now) => Date.parse(`${dayKey(now)}T00:00:00Z`) - TZ_OFFSET_MS;

const metaOf = (m, leagueNames) => ({
  league: m.league,
  leagueName: leagueNames[m.league] || m.leagueName || '',
  home: { id: m.home.id, name: m.home.name, logo: m.home.logo },
  away: { id: m.away.id, name: m.away.name, logo: m.away.logo },
});

// The push for one published tip: goes to people who follow either team AND have Tips alert on.
export function tipAlert(t) {
  const teams = [t.home_id, t.away_id].filter(Boolean).map((id) => `'t_${id}' in topics`);
  return {
    type: 'tips',
    matchId: t.id,
    league: t.league,
    title: `New tip: ${t.home_name} v ${t.away_name}`,
    body: `${t.label}. Tap to see why.`,
    image: t.home_logo || null,
    condition: `(${teams.join(' || ')}) && 'a_tips' in topics`,
  };
}

// The push when a tip is settled: Won, Lost, or (when the match was called off) Void.
// Same audience as the new-tip push: followers of either team who have Tips alert on.
// A different tag, so it never replaces the earlier "New tip" notification.
export function tipResultAlert(t, status, hg, ag) {
  const teams = [t.home_id, t.away_id].filter(Boolean).map((id) => `'t_${id}' in topics`);
  const names = `${t.home_name} v ${t.away_name}`;
  const line = `${t.home_name} ${hg}-${ag} ${t.away_name}`;
  const label = t.label || 'Tip';
  let title;
  let body;
  if (status === 'won') {
    title = `Won: ${label}`;
    body = `${line}. Full time.`;
  } else if (status === 'lost') {
    title = `Lost: ${label}`;
    body = `${line}. Full time. Every result stays in the track record.`;
  } else {
    title = `Tip void: ${names}`;
    body = 'The match did not finish, so this tip does not count.';
  }
  return {
    type: 'tips',
    matchId: t.id,
    league: t.league || '',
    tag: `${t.id}_result`,
    title,
    body,
    image: t.home_logo || null,
    condition: `(${teams.join(' || ')}) && 'a_tips' in topics`,
  };
}

// The "tips are ready" push, sent once when the day's tips are published: goes to everyone who has Tips alert on.
export function tipsReadyAlert(tips, day) {
  const count = (tier) => tips.filter((t) => t.tier === tier).length;
  const part = (n, name) => `${n} ${name} ${n === 1 ? 'tip' : 'tips'}`;
  const parts = [];
  if (count('safe')) parts.push(part(count('safe'), 'Safe'));
  if (count('bold')) parts.push(part(count('bold'), 'Bold'));
  return {
    type: 'tips',
    matchId: '',
    league: '',
    tag: `ready_${day}`,
    title: "Today's tips are ready",
    body: `${parts.join(' and ')}. Tap to see them.`,
    image: null,
    topic: 'a_tips',
  };
}

// io: { dry, now(), scoreboards(now) -> { matches, leagueNames }, summary(m), store, send?(alert) }
export async function tipsTick(io) {
  const now = io.now();
  const start = windowStart(now);
  const day = dayKey(start);
  const out = { day, settled: [], resultSent: [], scanned: 0, published: [], sent: [], preview: [] };
  if (io.debug) out.debug = [];

  const open = await io.store.openTips();
  const dayRow = await io.store.getDay(day);
  // A dry run always looks again, so the debug view works even after the day was published.
  const needPublish = io.dry || !dayRow || !dayRow.published;
  if (!open.length && !needPublish) return out;

  const { matches, leagueNames } = await io.scoreboards(now);
  const byId = new Map(matches.map((m) => [m.id, m]));

  const budget = { left: MAX_SCANS };

  // 1. Settle finished tips, then tell the followers how it ended.
  for (const t of open) {
    const m = byId.get(t.id);
    let status = null;
    let hg = null;
    let ag = null;
    let tell = false; // a match that really finished (or was called off) gets a push; the 48 hour clean-up does not
    if (m && m.state === 'post') {
      tell = true;
      if (VOID_NAMES.test(m.typeName)) status = 'void';
      else {
        hg = m.home.score;
        ag = m.away.score;
        if (!TIMED[t.market]) status = settleResult(t.market, hg, ag);
        else if (budget.left > 0) {
          budget.left--;
          const s = await io.summary(m);
          const goals = s && goalTimes(s);
          if (goals) status = timedResult(t.market, goals, t.away_id);
          else if (now - t.kick > OLD_MS) status = 'void';
        }
      }
    } else if (now - t.kick > OLD_MS) {
      status = 'void';
    }
    if (!status) continue;
    out.settled.push({ id: t.id, status, hg, ag });
    if (io.dry) continue;
    // Only the pass that really changed the row sends the push, so nobody gets it twice.
    const changed = await io.store.settle(t.id, status, hg, ag, now, t.big);
    if (changed === false || !tell || !io.send || t.big) continue; // Big Teams sends no alerts
    const alert = tipResultAlert(t, status, hg, ag);
    try {
      out.resultSent.push({ id: t.id, title: alert.title, ...(await io.send(alert)) });
    } catch (err) {
      out.resultSent.push({ id: t.id, ok: false, error: String(err) });
    }
  }

  // 2. Scan the day's matches and publish once.
  if (needPublish) {
    if (!dayRow && !io.dry) await io.store.startDay(day, now);
    const started = dayRow ? dayRow.started : now;
    const lo = Math.max(start, now + MIN_LEAD_MS);
    const hi = start + DAY_MS;
    const eligible = matches.filter((m) => m.state === 'pre' && m.kick >= lo && m.kick < hi);
    const done = io.dry ? new Set() : await io.store.scanned(day);
    const todo = eligible.filter((m) => !done.has(m.id)).sort((a, b) => isBig(b) - isBig(a) || POPULAR.has(b.league) - POPULAR.has(a.league));

    const rows = [];
    for (const m of todo) {
      if (budget.left <= 0) break;
      budget.left--;
      const s = await io.summary(m);
      if (!s) continue; // try again next pass
      const { c, b, wait } = await choose(io, m, s, budget, now - started >= PUBLISH_AFTER_MS - 5 * MIN_MS);
      if (wait) continue;
      if (io.debug && out.debug.length < 8) {
        const info = explain(m, s);
        if (!out.debug.length) {
          // the first match also shows which fields ESPN sent, to spot different names
          info.fields = Object.keys(s).slice(0, 25);
          const f0 = (s.lastFiveGames || (s.boxscore || {}).form || s.form || [])[0];
          info.formEntryKeys = f0 ? Object.keys(f0) : null;
          info.sampleFormGame = f0 && f0.events && f0.events[0] ? JSON.stringify(f0.events[0]).slice(0, 400) : null;
          info.seasonSeries = s.seasonseries ? JSON.stringify(s.seasonseries).slice(0, 300) : null;
        }
        out.debug.push(info);
      }
      rows.push({ match_id: m.id, day, kick: m.kick, data: c || b ? JSON.stringify({ m: metaOf(m, leagueNames), c, b }) : '' });
    }
    out.scanned = rows.length;
    if (!io.dry) await io.store.saveScan(rows);

    const remaining = todo.length - rows.length;
    const ready = remaining === 0 || now - started >= PUBLISH_AFTER_MS;
    const saved = (await io.store.candidates(day)).map((r) => ({ ...r, ...JSON.parse(r.data) }));
    const fresh = rows.filter((r) => r.data).map((r) => ({ ...r, ...JSON.parse(r.data) }));
    const pool = io.dry ? [...saved, ...fresh.filter((f) => !saved.some((s) => s.match_id === f.match_id))] : saved;
    const open2 = pool.filter((r) => r.kick >= now + MIN_LEAD_MS);
    const chosen = chooseDaily(open2.filter((r) => r.c));
    const bigOnes = chooseBig(open2);

    if (io.dry) {
      out.preview = chosen.map((r) => ({ match: `${r.m.home.name} v ${r.m.away.name}`, tier: r.c.tier, tip: r.c.label, chance: r.c.chance, strength: r.c.strength, passed: `${r.c.passed} of ${r.c.total}` }));
      out.big = bigOnes.map((r) => `${r.m.home.name} v ${r.m.away.name}: ${r.b.label}`);
      out.wouldPublish = ready;
    } else if (ready) {
      const tips = chosen.map((r) => ({
        id: r.match_id,
        day,
        kick: r.kick,
        league: r.m.league,
        league_name: r.m.leagueName,
        home_id: r.m.home.id,
        home_name: r.m.home.name,
        home_logo: r.m.home.logo || '',
        away_id: r.m.away.id,
        away_name: r.m.away.name,
        away_logo: r.m.away.logo || '',
        market: r.c.market,
        tier: r.c.tier,
        label: r.c.label,
        strength: r.c.strength,
        passed: r.c.passed,
        total: r.c.total,
        reasons: JSON.stringify(r.c.reasons),
        goals: JSON.stringify(r.c.goals),
        created: now,
      }));
      await io.store.insertTips(tips);
      if (io.store.insertBig) {
        await io.store.insertBig(bigOnes.map((r) => ({
          id: r.match_id, day, kick: r.kick, league: r.m.league, league_name: r.m.leagueName,
          home_id: r.m.home.id, home_name: r.m.home.name, home_logo: r.m.home.logo || '',
          away_id: r.m.away.id, away_name: r.m.away.name, away_logo: r.m.away.logo || '',
          market: r.b.market, tier: 'big', label: r.b.label, strength: r.b.strength, passed: r.b.passed, total: r.b.total,
          reasons: JSON.stringify(r.b.reasons), goals: JSON.stringify(r.b.goals || { home: [], away: [] }), created: now,
        })));
      }
      await io.store.markPublished(day, now);
      await io.store.cleanup(now - 3 * DAY_MS);
      out.published = tips;
      // Tell people. Sent once, right after the tips are saved and locked.
      if (io.send) {
        if (tips.length) {
          try {
            out.ready = await io.send(tipsReadyAlert(tips, day));
          } catch (err) {
            out.ready = { ok: false, error: String(err) };
          }
        }
        for (const t of tips) {
          try {
            out.sent.push(await io.send(tipAlert(t)));
          } catch (err) {
            out.sent.push({ ok: false, error: String(err) });
          }
        }
      }
    }
  }
  return out;
}

// Owner tool: start today's tips again, but ONLY when today has no tips yet (a tip is never taken back).
export async function resetEmptyDay(db, now) {
  const day = dayKey(windowStart(now));
  const row = await db.prepare('SELECT COUNT(*) AS n FROM tips WHERE day = ?1').bind(day).first();
  if (row && row.n > 0) return { ok: false, day, error: 'today already has tips and they are locked' };
  await db.prepare('DELETE FROM tip_scan WHERE day = ?1').bind(day).run();
  await db.prepare('DELETE FROM tip_days WHERE day = ?1').bind(day).run();
  return { ok: true, day, note: 'today will be read again within 5 minutes' };
}

// ---------- storage (Cloudflare D1) ----------

export function d1Store(db) {
  const batch = async (stmts) => {
    for (let i = 0; i < stmts.length; i += 50) await db.batch(stmts.slice(i, i + 50));
  };
  return {
    async getTimes(ids) {
      if (!ids.length) return new Map();
      const { results } = await db.prepare(`SELECT event_id, data FROM goal_times WHERE event_id IN (${ids.map(() => '?').join(',')})`).bind(...ids).all();
      return new Map((results || []).map((r) => [r.event_id, JSON.parse(r.data)]));
    },
    async saveTimes(rows) {
      await batch(rows.map((r) => db.prepare('INSERT OR REPLACE INTO goal_times (event_id, data) VALUES (?1, ?2)').bind(r.id, JSON.stringify(r.goals))));
    },
    async openTips() {
      const { results } = await db.prepare("SELECT id, kick, market, label, league, home_id, home_name, home_logo, away_id, away_name, 0 AS big FROM tips WHERE status = 'pending' UNION ALL SELECT id, kick, market, label, league, home_id, home_name, home_logo, away_id, away_name, 1 AS big FROM big_tips WHERE status = 'pending'").all();
      return results || [];
    },
    async getDay(day) {
      const r = await db.prepare('SELECT published, started FROM tip_days WHERE day = ?1').bind(day).first();
      return r ? { published: !!r.published, started: r.started } : null;
    },
    async startDay(day, now) {
      await db.prepare('INSERT OR IGNORE INTO tip_days (day, published, started) VALUES (?1, 0, ?2)').bind(day, now).run();
    },
    async markPublished(day, now) {
      await db.prepare('UPDATE tip_days SET published = 1, published_at = ?2 WHERE day = ?1').bind(day, now).run();
    },
    async scanned(day) {
      const { results } = await db.prepare('SELECT match_id FROM tip_scan WHERE day = ?1').bind(day).all();
      return new Set((results || []).map((r) => r.match_id));
    },
    async saveScan(rows) {
      await batch(rows.map((r) =>
        db.prepare('INSERT OR IGNORE INTO tip_scan (match_id, day, kick, data) VALUES (?1, ?2, ?3, ?4)').bind(r.match_id, r.day, r.kick, r.data)));
    },
    async candidates(day) {
      const { results } = await db.prepare("SELECT match_id, kick, data FROM tip_scan WHERE day = ?1 AND data != ''").bind(day).all();
      return results || [];
    },
    async insertTips(tips) {
      await batch(tips.map((t) =>
        db.prepare(
          `INSERT OR IGNORE INTO tips (id, day, kick, league, league_name, home_id, home_name, home_logo, away_id, away_name, away_logo,
            market, tier, label, strength, passed, total, reasons, goals, status, created)
           VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?18, ?19, 'pending', ?20)`,
        ).bind(t.id, t.day, t.kick, t.league, t.league_name, t.home_id, t.home_name, t.home_logo, t.away_id, t.away_name, t.away_logo,
          t.market, t.tier, t.label, t.strength, t.passed, t.total, t.reasons, t.goals, t.created)));
    },
    async insertBig(tips) {
      await batch(tips.map((t) =>
        db.prepare(
          `INSERT OR IGNORE INTO big_tips (id, day, kick, league, league_name, home_id, home_name, home_logo, away_id, away_name, away_logo,
            market, tier, label, strength, passed, total, reasons, goals, status, created)
           VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?18, ?19, 'pending', ?20)`,
        ).bind(t.id, t.day, t.kick, t.league, t.league_name, t.home_id, t.home_name, t.home_logo, t.away_id, t.away_name, t.away_logo,
          t.market, t.tier, t.label, t.strength, t.passed, t.total, t.reasons, t.goals, t.created)));
    },
    async settle(id, status, hg, ag, now, big) {
      const r = await db.prepare(`UPDATE ${big ? 'big_tips' : 'tips'} SET status = ?2, hg = ?3, ag = ?4, settled = ?5 WHERE id = ?1 AND status = 'pending'`)
        .bind(id, status, hg, ag, now).run();
      return !(r && r.meta && r.meta.changes === 0);
    },
    async cleanup(before) {
      await db.prepare('DELETE FROM tip_scan WHERE kick < ?1').bind(before).run();
    },
    async recent(since) {
      const { results } = await db.prepare('SELECT * FROM tips WHERE kick >= ?1 ORDER BY kick DESC LIMIT 300').bind(since).all();
      const more = await db.prepare('SELECT * FROM big_tips WHERE kick >= ?1 ORDER BY kick DESC LIMIT 200').bind(since).all();
      return [...(results || []), ...(more.results || [])];
    },
  };
}

// ---------- what the app reads: GET /tips ----------

export async function tipsJson(store, now) {
  const rows = await store.recent(now - 30 * DAY_MS);
  const day = dayKey(windowStart(now));
  const dayRow = await store.getDay(day);
  const record = { safe: { won: 0, lost: 0 }, bold: { won: 0, lost: 0 }, big: { won: 0, lost: 0 } };
  const parse = (s) => {
    try { return JSON.parse(s); } catch (_) { return null; }
  };
  const tips = rows.map((r) => {
    // Risky tips show their result but stay out of the 30 days record.
    if (r.strength !== 'risky' && (r.status === 'won' || r.status === 'lost')) record[r.tier][r.status]++;
    const recentRow = r.kick >= now - 2 * DAY_MS;
    return {
      id: r.id,
      kick: r.kick,
      locked: r.created, // when the tip was saved: always before kick-off, and never changed
      day: r.day,
      league: r.league,
      leagueName: r.league_name,
      home: { id: r.home_id, name: r.home_name, logo: r.home_logo || null },
      away: { id: r.away_id, name: r.away_name, logo: r.away_logo || null },
      market: r.market,
      tier: r.tier,
      label: r.label,
      strength: r.strength,
      passed: r.passed,
      total: r.total,
      status: r.status,
      score: r.hg === null || r.hg === undefined ? null : { h: r.hg, a: r.ag },
      reasons: recentRow ? parse(r.reasons) : null,
      goals: recentRow ? parse(r.goals) : null,
    };
  });
  return { generated: now, today: { day, published: !!(dayRow && dayRow.published) }, record, tips: tips.filter((t) => t.tier !== 'big'), big: tips.filter((t) => t.tier === 'big') };
}
