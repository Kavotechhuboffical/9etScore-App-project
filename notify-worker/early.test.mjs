import assert from 'node:assert';
import { goalTimes, timedResult, pickTimed } from './early.js';
const sum = (score, keyEvents) => ({ keyEvents, header: { competitions: [{ status: { type: { completed: true } }, competitors: [{ team: { id: '1' }, score }, { team: { id: '2' }, score: '0' }] }] } });
const goal = { scoringPlay: true, team: { id: '1' }, period: { number: 2 }, clock: { displayValue: "70'" } };
assert.equal(goalTimes(sum('2', [goal])), null); // missing goal: not trusted
const g = goalTimes(sum('1', [goal]));
assert.equal(timedResult('early_none', g, '2'), 'won');
assert.equal(timedResult('fh_under15', g, '2'), 'won');
assert.equal(timedResult('sh_goal', g, '2'), 'won');
const m = { home: { name: 'A' }, away: { name: 'B' } };
const five = Array(5).fill(g);
assert.ok(pickTimed(m, { home: 1.1, away: 0.9 }, five, five));
assert.equal(pickTimed(m, { home: 1.1, away: 0.9 }, five, five.slice(1)), null);
const open = [{ team: 'h', half: 1, min: 5 }, { team: 'w', half: 2, min: 60 }];
const mm = { home: { id: 'h', name: 'A' }, away: { id: 'w', name: 'B' } };
assert.equal(pickTimed(mm, { home: 1.1, away: 0.9 }, five, five, [open, open, open])?.market === 'early_none', false);
assert.equal(pickTimed(mm, { home: 1.1, away: 0.9 }, five, five, [null]), null);
console.log('early: all checks passed');
