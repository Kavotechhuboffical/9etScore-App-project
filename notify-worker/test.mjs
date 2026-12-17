// Runs the alert logic against made-up ESPN data. `node notify-worker/test.mjs`
import assert from 'node:assert/strict';
import { run, buildMessage, keyEventsOf, saveFeedback } from './worker.js';

const T0 = Date.parse('2026-12-07T20:00:00Z'); // kick-off
let clock = T0 - 20 * 60000;
let store = {};
let ev = null; // current fake ESPN event
let sum = null; // current fake summary

const event = (state, h, a, extra = {}) => ({
  id: '900',
  date: new Date(T0).toISOString(),
  links: [{ href: 'https://www.espn.com/soccer/league/_/name/esp.1' }],
  status: { displayClock: "30'", type: { state, name: extra.name || '', shortDetail: extra.detail || '' } },
  competitions: [{
    competitors: [
      { homeAway: 'home', score: String(h), team: { id: '1', displayName: 'Sevilla', logo: 'https://x/sev.png' } },
      { homeAway: 'away', score: String(a), team: { id: '2', displayName: 'Málaga', logo: 'https://x/mal.png' } },
    ],
  }],
});
const goal = (clock, team, p, as, type = 'Goal') => ({
  type: { text: type }, scoringPlay: true, clock: { displayValue: clock }, team: { id: team },
  participants: [{ athlete: { displayName: p } }, ...(as ? [{ athlete: { displayName: as } }] : [])],
});
const card = (type, clock, team, p) => ({ type: { text: type }, clock: { displayValue: clock }, team: { id: team }, participants: [{ athlete: { displayName: p } }] });
const ros = (f) => ({ formation: f, roster: Array.from({ length: 11 }, () => ({ starter: true })) });

const io = {
  dry: false,
  now: () => clock,
  load: async () => JSON.parse(JSON.stringify(store)),
  save: async (changed, removed) => { Object.assign(store, JSON.parse(JSON.stringify(changed))); for (const id of removed) delete store[id]; },
  scoreboards: async () => ({ events: [ev], leagueNames: { 'esp.1': 'La Liga' } }),
  summary: async () => sum,
  send: async () => ({ ok: true }),
};
const tick = async (mins) => { clock = T0 + mins * 60000; return (await run({}, io)).alerts; };
const types = (a) => a.map((x) => x.type);

// 15 minutes before: reminder; lineups appear.
clock = T0 - 20 * 60000;
ev = event('pre', 0, 0); sum = { rosters: [] };
assert.deepEqual(types(await tick(-20)), []);
sum = { rosters: [{ homeAway: 'home', ...ros('4-3-3') }, { homeAway: 'away', ...ros('4-4-2') }] };
let a = await tick(-14);
assert.deepEqual(types(a).sort(), ['lineups', 'match_reminder']);
assert.match(a.find((x) => x.type === 'lineups').body, /4-3-3.*4-4-2/);
assert.deepEqual(types(await tick(-12)), []); // nothing twice

// Kick-off.
ev = event('in', 0, 0); sum = { keyEvents: [] };
a = await tick(1);
assert.deepEqual(types(a), ['match_start']);
assert.equal(a[0].title, 'Match started');
assert.equal(a[0].body, 'Sevilla vs Málaga');

// Goal with scorer and assist.
ev = event('in', 1, 0); sum = { keyEvents: [goal("8'", '1', 'Rubén Vargas', 'Lucas Stassin')] };
a = await tick(9);
assert.deepEqual(types(a), ['goal']);
assert.equal(a[0].title, "GOAL! 8'");
assert.match(a[0].body, /Rubén Vargas \(assist Lucas Stassin\), Sevilla 1-0 Málaga/);
assert.equal(a[0].image, 'https://x/sev.png');
assert.equal(a[0].condition, `('t_1' in topics || 't_2' in topics || 'm_${a[0].matchId}' in topics) && 'a_goal' in topics`);
assert.deepEqual(types(await tick(10)), []); // not announced again

// Own goal by Málaga counts for Sevilla.
ev = event('in', 2, 0); sum = { keyEvents: [goal("8'", '1', 'Rubén Vargas', 'x'), goal("13'", '2', 'Enrique Salas', '', 'Own Goal')] };
a = await tick(14);
assert.equal(a[0].title, "Own goal! 13'");
assert.equal(a[0].image, 'https://x/sev.png');

// Goal whose scorer is not in the feed yet: plain alert.
ev = event('in', 2, 1); sum = { keyEvents: [] };
a = await tick(30);
assert.equal(a[0].title, 'GOAL!');
assert.equal(a[0].image, 'https://x/mal.png');

// Cards.
sum = { keyEvents: [card('Yellow Card', "27'", '1', 'Rubén Vargas'), card('Red Card', "38'", '2', 'Ángel Recio')] };
a = await tick(39);
assert.deepEqual(types(a).sort(), ['red_card', 'yellow_card']);

// Half time, then full time.
ev = event('in', 2, 1, { name: 'STATUS_HALFTIME', detail: 'HT' });
assert.deepEqual(types(await tick(46)), ['end_of_half']);
assert.deepEqual(types(await tick(47)), []);
ev = event('post', 2, 1);
a = await tick(110);
assert.deepEqual(types(a), ['match_end']);
assert.equal(a[0].title, 'Full time');
assert.equal(a[0].body, 'Sevilla 2-1 Málaga');

// First time seeing a live match: nothing old is announced.
store = {};
ev = event('in', 3, 2); sum = { keyEvents: [goal("8'", '1', 'A', ''), card('Red Card', "5'", '1', 'B')] };
assert.deepEqual(types(await tick(60)), []);

// Message shape for FCM.
const msg = buildMessage({ type: 'goal', title: 't', body: 'b', matchId: '9', league: 'esp.1', condition: 'c', image: 'https://x/i.png' }).message;
assert.equal(msg.android.notification.channel_id, 'goals_v2');
assert.equal(msg.notification.image, 'https://x/i.png');
assert.equal(msg.data.matchId, '9');
assert.equal(keyEventsOf({ keyEvents: [{ type: { text: 'Kickoff' } }] }).length, 0);

// Feedback: saves, rejects empty, limits 5 per hour.
{
  const rows = [];
  const db = { prepare: (sql) => ({ bind: (...a) => ({
    first: async () => ({ n: rows.length }),
    run: async () => { rows.push(a); },
  }) }) };
  const rq = (b) => new Request('https://x/feedback', { method: 'POST', body: JSON.stringify(b), headers: { 'cf-connecting-ip': '1.1.1.1' } });
  assert.equal((await saveFeedback({ DB: db }, rq({ message: 'Nice app' }))).status, 200);
  assert.equal((await saveFeedback({ DB: db }, rq({ message: ' ' }))).status, 400);
  for (let i = 0; i < 4; i++) rows.push([]);
  assert.equal((await saveFeedback({ DB: db }, rq({ message: 'again' }))).status, 429);
}

console.log('notify worker: all checks passed');
