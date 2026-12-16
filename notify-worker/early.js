// Minute markets. Used only for big competitions, and only when the last 5 goal
// timelines of BOTH teams are complete and clearly support the tip.
export const POPULAR = new Set(['eng.1', 'esp.1', 'ita.1', 'ger.1', 'fra.1', 'uefa.champions', 'uefa.europa', 'uefa.wchampions', 'eng.league_cup', 'eng.fa', 'uefa.europa.conf', 'esp.copa_del_rey', 'ita.coppa_italia', 'ger.dfb_pokal', 'fra.coupe_de_france']);

const NUMBERS = { 700: 'eng.1', 740: 'esp.1', 730: 'ita.1', 720: 'ger.1', 710: 'fra.1', 775: 'uefa.champions', 776: 'uefa.europa' };

// The all-leagues list often names no competition, but the match summary does.
export function leagueOf(summary) {
  const l = ((summary || {}).header || {}).league || {};
  return String(l.slug || NUMBERS[l.id] || '');
}
export const DAY_CAP = 2; // minute tips a day, so they never fill the whole list

export const TIMED = {
  early_none: { label: 'No goal in first 10 minutes', tier: 'safe', bar: 0.8, base: 0.78 },
  away_no_early: { label: 'Away team no goal in first 10 minutes', tier: 'safe', bar: 0.91, base: 0.89 },
  sh_goal: { label: 'A goal in the second half', tier: 'safe', bar: 0.82, base: 0.79 },
  fh_under15: { label: 'First half under 1.5 goals', tier: 'bold', bar: 0.7, base: 0.65 },
};

// Goals of one match as [{ team, half, min }], or null if the timeline does not
// add up to the final score (then we trust nothing from it).
export function goalTimes(summary) {
  const comp = (((summary || {}).header || {}).competitions || [])[0];
  if (!comp || !((comp.status || {}).type || {}).completed || !(summary.keyEvents || []).length) return null;
  const goals = [];
  for (const e of summary.keyEvents) {
    if (!e.scoringPlay || e.shootout) continue;
    const min = parseInt((e.clock || {}).displayValue, 10);
    const half = (e.period || {}).number;
    if (!Number.isFinite(min) || !half) return null;
    goals.push({ team: String((e.team || {}).id || ''), half, min });
  }
  for (const c of comp.competitors || []) {
    const id = String((c.team || {}).id || c.id || '');
    if (goals.filter((g) => g.team === id).length !== parseInt(c.score, 10)) return null;
  }
  return (comp.competitors || []).length === 2 ? goals : null;
}

export function pastIds(summary, teamId) {
  const list = summary.lastFiveGames || (summary.boxscore || {}).form || summary.form || [];
  const f = list.find((x) => String((x.team || {}).id) === String(teamId));
  return [...((f && f.events) || [])]
    .sort((a, b) => Date.parse(b.gameDate) - Date.parse(a.gameDate))
    .slice(0, 5).map((e) => String(e.id || '')).filter(Boolean);
}

// Last meetings of the two teams, newest first, only from the past 3 years.
export function meetingIds(summary, kick) {
  const events = (summary.headToHeadGames || []).flatMap((x) => x.events || []);
  const recent = events.filter((e) => e.id && kick - Date.parse(e.gameDate) < 3 * 365 * 86400000);
  recent.sort((a, b) => Date.parse(b.gameDate) - Date.parse(a.gameDate));
  return [...new Set(recent.map((e) => String(e.id)))].slice(0, 5);
}

// Do the recent meetings agree with this minute tip? A missing timeline means no.
export function meetingsAgree(market, meets, homeId, awayId) {
  if (meets.some((g) => !g)) return false;
  if (!meets.length) return true;
  const n = meets.length;
  const scored = (g, id) => g.some((x) => x.team === String(id));
  const bothScored = meets.filter((g) => scored(g, homeId) && scored(g, awayId)).length;
  // Often both scoring means an open fixture: no "slow start" tips.
  if (market !== 'sh_goal' && n >= 2 && bothScored / n > 0.6) return false;
  const won = meets.filter((g) => timedResult(market, g, awayId) === 'won').length;
  return won >= n - Math.floor(n / 4);
}

const early = (g) => g.half === 1 && g.min <= 10;

export function timedResult(market, goals, awayId) {
  const won = {
    early_none: () => !goals.some(early),
    away_no_early: () => !goals.some((g) => early(g) && g.team === String(awayId)),
    fh_under15: () => goals.filter((g) => g.half === 1).length <= 1,
    sh_goal: () => goals.some((g) => g.half === 2),
  }[market];
  return won ? (won() ? 'won' : 'lost') : 'void';
}

// hg / ag: 5 goal timelines for the home and away team. est: expected goals.
export function pickTimed(m, est, hg, ag, meets = []) {
  if (hg.length < 5 || ag.length < 5 || [...hg, ...ag].some((g) => !g)) return null;
  const count = (games, f) => games.filter(f).length;
  const total = est.home + est.away;
  const sh = 1 - Math.exp(-total * 0.55);
  const fhMean = total * 0.45;
  const rules = {
    early_none: { p: Math.exp(-total * 0.09), f: () => (x) => !x.some(early), need: 5, max: 2.5, what: 'had no goal in the first 10 minutes' },
    away_no_early: {
      p: Math.exp(-est.away * 0.09), need: 5, max: 2.8,
      f: (side) => (x) => !x.some((g) => early(g) && (side === 'away') === (g.team === x.team)),
      what: 'fit (away side did not score early, home side did not concede early)',
    },
    sh_goal: { p: sh, f: () => (x) => x.some((g) => g.half === 2), need: 5, max: 9, what: 'had a goal in the second half' },
    fh_under15: { p: Math.exp(-fhMean) * (1 + fhMean), f: () => (x) => count(x, (g) => g.half === 1) <= 1, need: 4, max: 2.5, what: 'had 0 or 1 goal in the first half' },
  };
  const found = [];
  for (const [market, r] of Object.entries(rules)) {
    const spec = TIMED[market];
    const h = count(hg, r.f('home'));
    const a = count(ag, r.f('away'));
    if (h < r.need || a < r.need || r.p < spec.bar || total > r.max) continue;
    if (!meetingsAgree(market, meets, m.home.id, m.away.id)) continue;
    const reasons = [[m.home.name, h], [m.away.name, a]].map(([name, n]) => ({ ok: true, title: `${name} pattern fits`, text: `${n} of the last 5 matches ${r.what}.` }));
    reasons.push({ ok: true, title: 'The numbers agree', text: `We expect about ${total.toFixed(1)} goals in this match.` });
    if (meets.length) reasons.push({ ok: true, title: 'Past meetings agree', text: `Checked the goal minutes of the last ${meets.length} meetings.` });
    found.push({ market, tier: spec.tier, label: spec.label, strength: 'good', passed: reasons.length, total: reasons.length, score: Math.round((r.p - spec.bar) * 1000) + 30, chance: Math.round(r.p * 100), lift: r.p / spec.base, reasons });
  }
  found.sort((a, b) => b.lift - a.lift);
  if (!found.length) return null;
  const { lift, ...best } = found[0];
  return best;
}
