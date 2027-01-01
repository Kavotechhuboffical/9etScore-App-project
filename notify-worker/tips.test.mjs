// Checks the Tips engine against made-up ESPN data. `node notify-worker/tips.test.mjs`
import assert from 'node:assert/strict';
import { resetEmptyDay, analyse, explain, chooseDaily, settleResult, formGames, meetingsOf, tipsTick, tipsJson, tipAlert, tipResultAlert, tipsReadyAlert, CAP } from './tips.js';
import worker, { buildMessage, tipsEnabled } from './worker.js';

// ---- fake ESPN pieces ----
const game = (i, h, a, away = false) => ({
  gameDate: new Date(Date.UTC(2026, 10, 30 - i * 7)).toISOString(),
  atVs: away ? '@' : 'vs',
  homeTeamScore: String(h),
  awayTeamScore: String(a),
});
// totals/scores given from the team's own point of view: [goalsFor, goalsAgainst]
const form = (id, pairs) => ({ team: { id }, events: pairs.map(([f, a], i) => game(i, f, a)) });
const meet = (id, pairs) => ({ team: { id }, events: pairs.map(([h, a], i) => game(i + 10, h, a)) });
const summary = (home, away, meetings) => ({ boxscore: { form: [form('1', home), form('2', away)] }, headToHeadGames: [meet('1', meetings)] });
const match = (id, kickMs, extra = {}) => ({
  id, kick: kickMs, state: 'pre', typeName: 'STATUS_SCHEDULED', league: 'esp.1',
  home: { id: '1', name: 'Sevilla', logo: 'https://x/s.png', score: 0 },
  away: { id: '2', name: 'Malaga', logo: 'https://x/m.png', score: 0 },
  ...extra,
});

// ---- reading ----
assert.equal(formGames(summary([[2, 1], [1, 1]], [[0, 0]], []), '1').length, 2);
assert.equal(formGames({ form: [{ team: { id: '9' }, events: [] }] }, '1').length, 0);
// the score text is read from the team's side using the result letter
{
  const s = { form: [{ team: { id: '1' }, events: [{ gameDate: '2026-11-01T00:00:00Z', gameResult: 'L', score: '3-1' }] }] };
  assert.deepEqual(formGames(s, '1').map((g) => [g.gf, g.ga]), [[1, 3]]);
}
// a meeting seen from the away side is turned around
{
  const s = { headToHeadGames: [{ team: { id: '2' }, events: [{ gameDate: '2026-01-01T00:00:00Z', atVs: 'vs', homeTeamScore: '3', awayTeamScore: '0' }] }] };
  const m = meetingsOf(s, '1', '2');
  assert.deepEqual([m[0].hg, m[0].ag], [0, 3]);
}

const T = Date.parse('2026-12-09T15:00:00Z');

// ---- Over 1.5 strong: every game had 2+ goals, meetings too, and the numbers agree ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const c = analyse(match('a', T), summary(busy, busy, [[3, 1], [2, 2], [3, 2], [1, 3], [2, 2]]));
  assert.ok(c);
  assert.equal(c.tier, 'safe');
  assert.equal(c.market, 'over15');
  assert.equal(c.strength, 'strong');
  assert.equal(`${c.passed} of ${c.total}`, '4 of 4'); // 2 team checks, meetings, the numbers
  assert.match(c.reasons[0].text, /^5 of the last 5 matches had 2 or more goals\. Average 4\.6 goals a match\.$/);
  assert.equal(c.reasons[3].title, 'The numbers agree');
  assert.match(c.reasons[3].text, /^Our goal estimate for this match: Sevilla \d\.\d, Malaga \d\.\d\.$/);
  assert.deepEqual(c.goals.home, [5, 4, 5, 4, 5]);
}

// ---- Over 1.5 needs 5 meetings, all with 2+ goals ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const good = [[3, 1], [2, 2], [3, 2], [1, 3], [2, 2]];
  for (const meetings of [[...good.slice(0, 4), [0, 0]], [...good.slice(0, 4), [1, 0]], good.slice(0, 4), []]) {
    const c = analyse(match('n', T), summary(busy, busy, meetings));
    assert.notEqual(c && c.market, 'over15');
  }
}

// ---- no meeting data: "good" with 2 team checks plus the numbers ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const c = analyse(match('b', T), summary(busy, busy, []));
  assert.equal(c.strength, 'good');
  assert.equal(c.total, 3);
  // one quiet team: the goal tips are gone
  const dull = [[0, 0], [1, 0], [0, 0], [0, 1], [0, 0]];
  const c2 = analyse(match('c', T), summary(busy, dull, [[2, 1], [1, 1], [3, 0]]));
  assert.ok(!c2 || (c2.market !== 'over15' && c2.market !== 'over25' && c2.market !== 'btts'));
}

// ---- ordinary form is NOT enough any more: the numbers must be strong too ----
{
  const mild = [[2, 1], [1, 1], [3, 1], [2, 0], [1, 2]]; // about 2.8 goals a game: Over 1.5 is only likely, not very likely
  assert.equal(analyse(match('d', T), summary(mild, mild, [[2, 1], [1, 1], [3, 0], [0, 2], [2, 2]])), null);
}

// ---- fewer than 5 games means no tip ----
assert.equal(analyse(match('e', T), summary([[2, 1]], [[2, 1]], [])), null);

// ---- a very low scoring game gives Under 3.5 ----
{
  const tight = [[1, 0], [0, 0], [1, 0], [0, 1], [1, 0]];
  const tight2 = [[0, 0], [1, 0], [0, 1], [1, 0], [0, 0]];
  const c = analyse(match('t', T), summary(tight, tight2, [[1, 0], [0, 0], [1, 0]]));
  assert.equal(c.market, 'under35');
}

// ---- double chance for a side that is hard to beat but does not score a lot ----
{
  const grind = [[1, 0], [1, 0], [0, 0], [2, 1], [1, 0]];
  const weak = [[0, 1], [0, 0], [0, 2], [1, 1], [0, 1]];
  const c = analyse(match('f', T), summary(grind, weak, [[1, 0], [2, 0], [1, 1], [1, 0], [0, 0]]));
  assert.ok(c);
  assert.equal(c.market, 'dc_home');
  assert.equal(c.label, 'Sevilla or draw');
}

// ---- when one side is clearly stronger, the tip is that side to WIN (not goals, not double chance) ----
{
  const strong = [[3, 0], [2, 0], [4, 1], [3, 0], [2, 0]];
  const weak = [[0, 2], [0, 1], [1, 3], [0, 2], [0, 1]];
  const c = analyse(match('w', T), summary(strong, weak, [[3, 0], [2, 0], [2, 1], [3, 0], [1, 0]]));
  assert.ok(c);
  assert.equal(c.market, 'home_win');
  assert.equal(c.label, 'Sevilla to win');
  assert.equal(c.tier, 'safe');
  assert.equal(c.strength, 'strong');
  assert.match(c.reasons[0].text, /^Sevilla won 5 of the last 5 matches\.$/);
  // the same story with the sides turned around: the strong team is away, a win is not quite sure enough for Safe, so double chance
  const away = analyse(match('w2', T), summary(weak, strong, [[0, 2], [0, 1], [1, 3], [0, 2], [0, 1]]));
  assert.ok(away);
  assert.ok(['away_win', 'dc_away'].includes(away.market));
  assert.ok(away.label === 'Malaga to win' || away.label === 'Malaga or draw');
}

// ---- a side that is better but not by enough for Safe is a BOLD win tip ----
{
  const decent = [[3, 2], [2, 1], [3, 2], [1, 2], [0, 3]];
  const poor = [[0, 2], [1, 3], [0, 1], [1, 0], [0, 3]];
  const c = analyse(match('bw', T), summary(decent, poor, [[2, 1], [3, 1], [1, 1]]));
  assert.ok(c);
  assert.equal(c.market, 'home_win');
  assert.equal(c.tier, 'bold');
}

// ---- every market can be picked and settled ----
assert.equal(settleResult('home_win', 2, 1), 'won');
assert.equal(settleResult('home_win', 1, 1), 'lost');
assert.equal(settleResult('away_win', 0, 1), 'won');
assert.equal(settleResult('away_win', 1, 1), 'lost');
assert.equal(settleResult('dc_12', 2, 2), 'lost');
assert.equal(settleResult('dc_12', 1, 0), 'won');
assert.equal(settleResult('dc_12', 0, 3), 'won');
assert.equal(settleResult('under25', 1, 1), 'won');
assert.equal(settleResult('under25', 2, 1), 'lost');
assert.equal(settleResult('btts_no', 2, 0), 'won');
assert.equal(settleResult('btts_no', 0, 0), 'won');
assert.equal(settleResult('btts_no', 1, 1), 'lost');
assert.equal(settleResult('something_new', 1, 1), 'void');

// ---- the daily choice: at most 3 safe and 2 bold, best first ----
{
  const row = (id, tier, strength, score, kick) => ({ match_id: id, kick, m: {}, c: { tier, strength, score } });
  const rows = [
    row('s1', 'safe', 'good', 30, 5), row('s2', 'safe', 'strong', 40, 4), row('s3', 'safe', 'strong', 50, 3),
    row('s4', 'safe', 'good', 90, 2), row('s5', 'safe', 'strong', 20, 1),
    row('b1', 'bold', 'good', 10, 9), row('b2', 'bold', 'strong', 5, 8), row('b3', 'bold', 'good', 60, 7),
  ];
  const picked = chooseDaily(rows);
  assert.equal(picked.filter((r) => r.c.tier === 'safe').length, CAP.safe);
  assert.equal(picked.filter((r) => r.c.tier === 'bold').length, CAP.bold);
  assert.deepEqual(picked.filter((r) => r.c.tier === 'safe').map((r) => r.match_id).sort(), ['s2', 's3', 's5']);
  assert.deepEqual(picked.filter((r) => r.c.tier === 'bold').map((r) => r.match_id).sort(), ['b2', 'b3']);
  assert.deepEqual(picked.map((r) => r.kick), [...picked.map((r) => r.kick)].sort((a, b) => a - b));
}

// ---- settling ----
assert.equal(settleResult('over15', 1, 0), 'lost');
assert.equal(settleResult('over15', 1, 1), 'won');
assert.equal(settleResult('under35', 2, 1), 'won');
assert.equal(settleResult('under35', 3, 1), 'lost');
assert.equal(settleResult('over25', 2, 1), 'won');
assert.equal(settleResult('btts', 2, 0), 'lost');
assert.equal(settleResult('btts', 1, 1), 'won');
assert.equal(settleResult('dc_home', 1, 1), 'won');
assert.equal(settleResult('dc_home', 0, 1), 'lost');
assert.equal(settleResult('dc_away', 0, 1), 'won');
assert.equal(settleResult('dc_away', 2, 1), 'lost');

// ---- a whole day: scan, publish once, lock, settle ----
{
  const db = { scan: {}, days: {}, tips: {} };
  const store = {
    openTips: async () => Object.values(db.tips).filter((t) => t.status === 'pending').map((t) => ({ ...t })),
    getDay: async (d) => db.days[d] || null,
    startDay: async (d, now) => { db.days[d] = db.days[d] || { published: false, started: now }; },
    markPublished: async (d) => { db.days[d].published = true; },
    scanned: async (d) => new Set(Object.values(db.scan).filter((r) => r.day === d).map((r) => r.match_id)),
    saveScan: async (rows) => { for (const r of rows) db.scan[r.match_id] ||= r; },
    candidates: async (d) => Object.values(db.scan).filter((r) => r.day === d && r.data),
    insertTips: async (tips) => { for (const t of tips) db.tips[t.id] ||= { ...t, status: 'pending', hg: null, ag: null }; },
    settle: async (id, status, hg, ag) => { if (db.tips[id].status !== 'pending') return false; Object.assign(db.tips[id], { status, hg, ag, created: 1796800000000 }); return true; },
    cleanup: async () => {},
    recent: async () => Object.values(db.tips).sort((a, b) => b.kick - a.kick),
  };
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  let now = Date.parse('2026-12-09T07:02:00Z');
  const evs = [];
  for (let i = 0; i < 30; i++) evs.push(match(`m${i}`, Date.parse('2026-12-09T15:00:00Z') + i * 60000));
  const sent = [];
  const io = {
    dry: false,
    now: () => now,
    store,
    send: async (a) => { sent.push(a); return { ok: true }; },
    scoreboards: async () => ({ matches: evs, leagueNames: { 'esp.1': 'La Liga' } }),
    summary: async () => summary(busy, busy, [[2, 1], [1, 1], [3, 0], [0, 2], [2, 2]]),
  };

  // first pass scans 20 of 30 matches and does not publish yet
  let r = await tipsTick(io);
  assert.equal(r.scanned, 20);
  assert.equal(r.published.length, 0);
  // second pass scans the other 10, then publishes: 3 safe + 2 bold at most (all fit over 1.5 here, so 3)
  now += 5 * 60000;
  r = await tipsTick(io);
  assert.equal(r.scanned, 10);
  assert.ok(r.published.length >= 1 && r.published.length <= 5);
  const firstIds = r.published.map((t) => t.id).sort();
  // first the morning push to everyone with Tips alert on, then one push per tip to followers of either team
  assert.equal(sent.length, r.published.length + 1);
  assert.equal(r.sent.length, r.published.length);
  assert.equal(sent[0].title, "Today's tips are ready");
  assert.equal(sent[0].topic, 'a_tips');
  assert.match(sent[0].body, /^3 Safe tips\. Tap to see them\.$/);
  assert.equal(buildMessage(sent[0]).message.topic, 'a_tips');
  assert.equal(buildMessage(sent[0]).message.data.matchId, '');
  assert.equal(sent[1].type, 'tips');
  assert.equal(sent[1].condition, "('t_1' in topics || 't_2' in topics) && 'a_tips' in topics");
  assert.match(sent[1].title, /^New tip: Sevilla v Malaga$/);
  assert.match(sent[1].body, /Tap to see why\.$/);
  assert.equal(buildMessage(sent[1]).message.android.notification.channel_id, 'tips_v2');
  // the day is published once; later passes change nothing and fetch nothing
  now += 5 * 60000;
  let calls = 0;
  io.scoreboards = async () => { calls++; return { matches: evs, leagueNames: {} }; };
  r = await tipsTick(io);
  assert.equal(r.published.length, 0);
  assert.equal(r.scanned, 0);
  assert.equal(sent.length, firstIds.length + 1); // the morning push is NOT sent again
  // matches finish: the tip is settled from the final score
  now = Date.parse('2026-12-09T19:00:00Z');
  const done = evs.map((m) => ({ ...m, state: 'post', typeName: 'STATUS_FULL_TIME', home: { ...m.home, score: 1 }, away: { ...m.away, score: 0 } }));
  io.scoreboards = async () => ({ matches: done, leagueNames: {} });
  r = await tipsTick(io);
  assert.equal(r.settled.length, firstIds.length);
  assert.ok(r.settled.every((s) => s.status === 'lost' || s.status === 'won'));
  // one result push per settled tip, with a different tag from the new-tip push
  const before = firstIds.length + 1;
  assert.equal(sent.length, before + firstIds.length);
  assert.equal(r.resultSent.length, firstIds.length);
  const res = sent[before];
  assert.equal(res.type, 'tips');
  assert.match(res.title, /^(Won|Lost): Over 1\.5 goals$/);
  assert.match(res.body, /^Sevilla 1-0 Malaga\. Full time\./);
  assert.equal(res.condition, "('t_1' in topics || 't_2' in topics) && 'a_tips' in topics");
  assert.equal(buildMessage(res).message.android.notification.channel_id, 'tips_v2');
  assert.equal(buildMessage(res).message.android.notification.tag, `${res.matchId}_result`);
  assert.notEqual(buildMessage(res).message.android.notification.tag, buildMessage(sent[1]).message.android.notification.tag);
  // locked: a settled tip is never changed again and nothing is left to do
  const again = await tipsTick(io);
  assert.equal(again.settled.length, 0);
  assert.equal(sent.length, before + firstIds.length); // no second result push
  // postponed matches are void
  db.tips[firstIds[0]].status = 'pending';
  io.scoreboards = async () => ({ matches: done.map((m) => ({ ...m, typeName: 'STATUS_POSTPONED' })), leagueNames: {} });
  const beforeVoid = sent.length;
  r = await tipsTick(io);
  assert.equal(r.settled[0].status, 'void');
  assert.match(sent[beforeVoid].title, /^Tip void: Sevilla v Malaga$/);
  // a tip that is simply too old is voided quietly, no push
  db.tips[firstIds[1]].status = 'pending';
  const quiet = sent.length;
  now = Date.parse('2026-12-12T19:00:00Z');
  io.scoreboards = async () => ({ matches: [], leagueNames: {} });
  r = await tipsTick(io);
  assert.equal(r.settled.find((x) => x.id === firstIds[1]).status, 'void');
  assert.equal(sent.length, quiet);
  now = Date.parse('2026-12-09T19:00:00Z');

  // the public JSON
  const j = await tipsJson(store, now);
  assert.equal(j.today.published, true);
  assert.equal(j.tips.length, firstIds.length);
  assert.ok(j.tips[0].reasons);
  assert.equal(j.tips[0].home.name, 'Sevilla');
  assert.equal(j.tips[0].locked, 1796800000000); // the lock time is public
}

// ---- the push texts ----
{
  const t = { id: '9', league: 'esp.1', label: 'Over 1.5 goals', home_id: '1', home_name: 'Sevilla', away_id: '2', away_name: 'Malaga', home_logo: 'https://x/s.png' };
  const won = tipResultAlert(t, 'won', 3, 1);
  assert.equal(won.title, 'Won: Over 1.5 goals');
  assert.equal(won.body, 'Sevilla 3-1 Malaga. Full time.');
  assert.equal(tipResultAlert(t, 'lost', 0, 1).title, 'Lost: Over 1.5 goals');
  assert.match(tipResultAlert(t, 'lost', 0, 1).body, /Every result stays in the track record/);
  assert.match(tipResultAlert(t, 'void', null, null).title, /^Tip void: Sevilla v Malaga$/);
  const one = tipsReadyAlert([{ tier: 'bold' }], '2026-12-09');
  assert.equal(one.body, '1 Bold tip. Tap to see them.');
  assert.equal(tipsReadyAlert([{ tier: 'safe' }, { tier: 'bold' }, { tier: 'bold' }], 'd').body, '1 Safe tip and 2 Bold tips. Tap to see them.');
  // push texts are plain: no dashes and no emoji
  for (const a of [won, one]) assert.ok(!/[\u2013\u2014]/.test(a.title + a.body) && !/\p{Extended_Pictographic}/u.test(a.title + a.body));
}

// ---- late first pass: publishes after 45 minutes even if matches are still unscanned ----
{
  const db = { scan: {}, days: {}, tips: {} };
  const store = {
    openTips: async () => [],
    getDay: async (d) => db.days[d] || null,
    startDay: async (d, now) => { db.days[d] = db.days[d] || { published: false, started: now }; },
    markPublished: async (d) => { db.days[d].published = true; },
    scanned: async (d) => new Set(Object.values(db.scan).filter((r) => r.day === d).map((r) => r.match_id)),
    saveScan: async (rows) => { for (const r of rows) db.scan[r.match_id] ||= r; },
    candidates: async (d) => Object.values(db.scan).filter((r) => r.day === d && r.data),
    insertTips: async (tips) => { for (const t of tips) db.tips[t.id] ||= t; },
    settle: async () => {}, cleanup: async () => {}, recent: async () => [],
  };
  let now = Date.parse('2026-12-09T12:00:00Z');
  const evs = [];
  for (let i = 0; i < 90; i++) evs.push(match(`n${i}`, Date.parse('2026-12-09T20:00:00Z') + i * 1000));
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const io = { dry: false, now: () => now, store, scoreboards: async () => ({ matches: evs, leagueNames: {} }), summary: async () => summary(busy, busy, []) };
  let r = await tipsTick(io);
  assert.equal(r.published.length, 0); // 70 still waiting
  now += 50 * 60000; // past the 45 minute limit
  r = await tipsTick(io);
  assert.ok(r.published.length > 0);
}

// ---- real ESPN soccer summaries keep the form under lastFiveGames ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const real = { lastFiveGames: [form('1', busy), form('2', busy)] }; // no meetings at all
  const c = analyse(match('r', T), real);
  assert.ok(c);
  assert.equal(c.strength, 'good');
  assert.equal(c.total, 3);
  assert.equal(explain(match('r', T), real).homeGames, 5);
}

// ---- the debug view says why ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const e = explain(match('x', T), summary(busy, busy, [[2, 1], [1, 1], [3, 0]]));
  assert.equal(e.homeGames, 5);
  assert.equal(e.meetings, 3);
  assert.equal(e.passes, true);
  const e2 = explain(match('y', T), { somethingElse: 1 });
  assert.equal(e2.homeGames, 0);
  assert.match(e2.reason, /fewer than 5/);
  assert.equal(e2.boxscoreForm, false);
}

// ---- reset only works when today has no tips ----
{
  const ran = [];
  const mk = (n) => ({ prepare: (sql) => ({ bind: () => ({ first: async () => ({ n }), run: async () => { ran.push(sql.slice(0, 20)); } }) }) });
  const bad = await resetEmptyDay(mk(2), Date.parse('2026-12-09T10:00:00Z'));
  assert.equal(bad.ok, false);
  assert.equal(ran.length, 0);
  const good = await resetEmptyDay(mk(0), Date.parse('2026-12-09T10:00:00Z'));
  assert.equal(good.ok, true);
  assert.equal(good.day, '2026-12-09');
  assert.equal(ran.length, 2);
}

// ---- a dry run looks again even after the day was published ----
{
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const store = {
    openTips: async () => [], getDay: async () => ({ published: true, started: 0 }),
    scanned: async () => new Set(['q']), candidates: async () => [],
  };
  const io = {
    dry: true, debug: true, now: () => Date.parse('2026-12-09T09:00:00Z'), store,
    scoreboards: async () => ({ matches: [match('q', Date.parse('2026-12-09T15:00:00Z'))], leagueNames: {} }),
    summary: async () => ({ lastFiveGames: [form('1', busy), form('2', busy)] }),
  };
  const r = await tipsTick(io);
  assert.equal(r.scanned, 1);
  assert.equal(r.preview.length, 1);
  assert.equal(r.debug[0].homeGames, 5);
}

// ---- dry run saves nothing ----
{
  const writes = [];
  const store = {
    openTips: async () => [], getDay: async () => null, startDay: async () => writes.push('startDay'),
    markPublished: async () => writes.push('pub'), scanned: async () => new Set(), saveScan: async () => writes.push('scan'),
    candidates: async () => [], insertTips: async () => writes.push('tips'), settle: async () => writes.push('settle'),
    cleanup: async () => {}, recent: async () => [],
  };
  const busy = [[3, 2], [2, 2], [4, 1], [3, 1], [2, 3]];
  const io = {
    dry: true, now: () => Date.parse('2026-12-09T07:05:00Z'), store,
    scoreboards: async () => ({ matches: [match('z', Date.parse('2026-12-09T15:00:00Z'))], leagueNames: {} }),
    summary: async () => summary(busy, busy, [[2, 1], [1, 1], [3, 0]]),
  };
  io.send = async () => { writes.push('send'); return { ok: true }; };
  const r = await tipsTick(io);
  assert.equal(writes.length, 0);
  assert.equal(r.preview.length, 1);
}

// ---- meetings from seasonseries when headToHeadGames is missing ----
{
  const ev = (d, h, a) => ({ date: d, competitors: [{ homeAway: 'home', team: { id: '1' }, score: String(h) }, { homeAway: 'away', team: { id: '2' }, score: String(a) }] });
  const s = { seasonseries: [{ events: [ev('2026-10-01T00:00:00Z', 2, 1), ev('2026-03-01T00:00:00Z', 0, 3), { date: 'x', competitors: [] }] }] };
  assert.deepEqual(meetingsOf(s, '1', '2').map((x) => [x.hg, x.ag]), [[2, 1], [0, 3]]);
  assert.equal(meetingsOf({}, '1', '2').length, 0);
}

// ---- the owner's switch for the whole Tips feature ----
{
  let row = null;
  const writes = [];
  const DB = {
    prepare: (sql) => ({
      bind: (...a) => ({
        first: async () => (/tips_switch/.test(sql) ? row : null),
        all: async () => ({ results: [] }),
        run: async () => { writes.push(a); row = { enabled: a[0] }; },
      }),
      first: async () => (/tips_switch/.test(sql) ? row : null),
      all: async () => ({ results: [] }),
    }),
  };
  const env = { DB, ADMIN_KEY: 'k' };
  const ask = async (path) => worker.fetch(new Request('https://x' + path), env);
  assert.equal(await tipsEnabled(env), true); // no row means on
  assert.equal((await (await ask('/tips')).json()).enabled, undefined); // on: normal answer
  assert.equal((await ask('/tips/switch?on=0')).status, 401); // needs the key
  const off = await (await ask('/tips/switch?key=k&on=0')).json();
  assert.equal(off.tipsEnabled, false);
  const hidden = await (await ask('/tips')).json();
  assert.equal(hidden.enabled, false);
  assert.equal(hidden.tips.length, 0);
  assert.equal((await (await ask('/tips/switch?key=k')).json()).tipsEnabled, false); // no on= only shows
  assert.equal((await (await ask('/tips/switch?key=k&on=1')).json()).tipsEnabled, true);
  assert.equal(await tipsEnabled({ DB, TIPS_ENABLED: '0' }), false); // the variable also works
  assert.equal(await tipsEnabled({ DB: { prepare: () => { throw new Error('no table yet'); } } }), true); // any doubt means on
}

console.log('tips: all checks passed');

// ---- a new tips day starts at 12:00am Nigeria time (23:00 UTC) ----
{
  const store = { recent: async () => [], getDay: async () => null };
  const { tipsJson } = await import('./tips.js');
  assert.equal((await tipsJson(store, Date.parse('2026-12-09T22:59:00Z'))).today.day, '2026-12-09');
  assert.equal((await tipsJson(store, Date.parse('2026-12-09T23:00:00Z'))).today.day, '2026-12-10');
  assert.equal((await tipsJson(store, Date.parse('2026-12-10T05:19:00Z'))).today.day, '2026-12-10');
}
