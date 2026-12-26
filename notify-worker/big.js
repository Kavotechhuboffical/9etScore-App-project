// The Big Teams tab: known clubs only, at most 5 a day, saved apart from Safe and Bold.
import { TIMED } from './early.js';

export const BIG_MAX = 5;
const NAMES = `arsenal|liverpool|manchester city|manchester united|chelsea|tottenham hotspur|newcastle united|aston villa|everton|brighton & hove albion|
real madrid|barcelona|atlético madrid|athletic club|real betis|sevilla|valencia|internazionale|ac milan|juventus|napoli|as roma|lazio|atalanta|
bayern munich|borussia dortmund|bayer leverkusen|rb leipzig|paris saint-germain|marseille|lyon|as monaco|benfica|fc porto|sporting cp|ajax amsterdam|
psv eindhoven|feyenoord rotterdam|celtic|rangers|al hilal|al nassr|galatasaray|fenerbahce`.split('|').map((s) => s.trim());
const SET = new Set(NAMES);
const known = (t, league) => SET.has(String(t.name).toLowerCase()) && !/\.w|nga\./.test(league || '');
export const isBig = (m) => known(m.home, m.league) || known(m.away, m.league);

export const BIG_MARKETS = {
  b_score_h: (h) => h > 0, b_score_a: (h, a) => a > 0,
  b_dc_h: (h, a) => h >= a, b_dc_a: (h, a) => a >= h,
  b_win_h: (h, a) => h > a, b_win_a: (h, a) => a > h,
  b_either: (h, a) => h !== a, b_under45: (h, a) => h + a <= 4,
};

function chanceOf(win, est) {
  const pois = (l) => { const out = [Math.exp(-l)]; for (let k = 1; k <= 10; k++) out.push((out[k - 1] * l) / k); return out; };
  const hp = pois(est.home);
  const ap = pois(est.away);
  let yes = 0;
  let all = 0;
  hp.forEach((x, h) => ap.forEach((y, a) => { all += x * y; if (win(h, a)) yes += x * y; }));
  return yes / all;
}

// hf / af: last 5 games {gf, ga}. ms: meetings {hg, ag} seen from today's home side. timed: a minute pick or null.
export function pickBig(m, est, hf, af, ms, timed) {
  if (hf.length < 5 || af.length < 5) return none('Not enough recent matches to judge this one.');
  const n = (g, f) => g.filter(f).length;
  const won = (x) => x.gf > x.ga;
  const lost = (x) => x.gf < x.ga;
  const list = [];
  const add = (market, label, bar, base, form) => {
    const win = BIG_MARKETS[market];
    const p = chanceOf(win, est);
    const meets = ms.length < 3 || n(ms, (x) => win(x.hg, x.ag)) * 2 >= ms.length;
    if (p >= bar && form.every(([ok]) => ok) && meets) list.push({ market, label, p, bar, lift: p / base, form });
  };
  for (const [side, team, mine, other] of [['h', m.home, hf, af], ['a', m.away, af, hf]]) {
    if (!known(team, m.league)) continue;
    const s = n(mine, (x) => x.gf > 0);
    const l = n(mine, lost);
    const w = n(mine, won);
    add(`b_score_${side}`, `${team.name} to score`, 0.85, 0.74, [[s >= 4, `${team.name} scored in ${s} of the last 5.`]]);
    add(`b_dc_${side}`, `${team.name} or draw`, 0.82, 0.68, [[l <= 1, `${team.name} lost ${l} of the last 5.`]]);
    add(`b_win_${side}`, `${team.name} to win`, 0.8, 0.43, [[w >= 3, `${team.name} won ${w} of the last 5.`], [n(other, won) <= 2, `The other side won ${n(other, won)} of the last 5.`]]);
  }
  const draws = [n(hf, (x) => x.gf === x.ga), n(af, (x) => x.gf === x.ga)];
  add('b_either', `${m.home.name} or ${m.away.name} to win`, 0.83, 0.75, [[draws[0] <= 1 && draws[1] <= 1, `Draws in the last 5: ${draws[0]} and ${draws[1]}.`]]);
  const low = [n(hf, (x) => x.gf + x.ga <= 4), n(af, (x) => x.gf + x.ga <= 4)];
  add('b_under45', 'Under 4.5 goals', 0.88, 0.84, [[low[0] >= 4 && low[1] >= 4, `4 goals or less in ${low[0]} and ${low[1]} of their last 5.`]]);
  list.sort((a, b) => b.lift - a.lift);
  const best = list[0];
  if (timed && (!best || timed.chance / 100 / TIMED[timed.market].base > best.lift)) return { ...timed, tier: 'big' };
  if (!best) return risky(m, est, ms);
  const strong = best.p >= best.bar + 0.05 && ms.length >= 3;
  return {
    market: best.market, tier: 'big', label: best.label, strength: strong ? 'strong' : 'good',
    passed: best.form.length, total: best.form.length, chance: Math.round(best.p * 100), lift: best.lift,
    reasons: best.form.map(([ok, text]) => ({ ok, title: 'Recent form', text })),
  };
}

// Hard to call: still give the best choice, marked Risky. Model chance and past meetings count equally.
function risky(m, est, ms) {
  const picks = [['b_dc_h', `${m.home.name} or draw`], ['b_dc_a', `${m.away.name} or draw`], ['b_either', `${m.home.name} or ${m.away.name} to win`]]
    .map(([market, label]) => {
      const win = BIG_MARKETS[market];
      const p = chanceOf(win, est);
      const hit = ms.filter((x) => win(x.hg, x.ag)).length;
      return { market, label, p, hit, score: ms.length < 3 ? p : (p + hit / ms.length) / 2 };
    }).sort((a, b) => b.score - a.score);
  const best = picks[0];
  const text = ms.length < 3 ? 'This match is hard to call. This is the best choice from recent games.'
    : `This match is hard to call. This choice came true in ${best.hit} of the last ${ms.length} meetings.`;
  return {
    market: best.market, tier: 'big', label: best.label, strength: 'risky', passed: 0, total: 0,
    chance: Math.round(best.p * 100), lift: 0, reasons: [{ ok: false, title: 'Risky match', text }],
  };
}

function none(text) {
  return { market: 'none', tier: 'big', label: 'No tip, too risky', strength: 'none', passed: 0, total: 0, chance: 0, reasons: [{ ok: false, title: 'Better to skip', text }] };
}

export function chooseBig(rows) {
  const rank = (r) => (r.b.market === 'none' ? 0 : (r.b.strength === 'risky' ? 100 : 200) + r.b.chance);
  let timed = 0;
  return rows.filter((r) => r.b).sort((a, b) => rank(b) - rank(a) || a.kick - b.kick)
    .filter((r) => !TIMED[r.b.market] || timed++ < 2).slice(0, BIG_MAX);
}
