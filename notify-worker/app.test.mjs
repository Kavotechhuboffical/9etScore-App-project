// Controls, install count and notification results. `node notify-worker/app.test.mjs`
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { appRoutes } from './app.js';
import { admin, totp } from './admin.js';

const db = new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('./schema.sql', import.meta.url), 'utf8'));
// The small part of Cloudflare D1 these files use.
const stmt = (sql, args = []) => ({
  bind: (...a) => stmt(sql, a),
  first: async () => db.prepare(sql).get(...args) || null,
  all: async () => ({ results: db.prepare(sql).all(...args) }),
  run: async () => db.prepare(sql).run(...args),
});
const env = { DB: { prepare: (s) => stmt(s) }, ADMIN_PASSWORD: 'a-long-test-password', ADMIN_TOTP_SECRET: 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP' };
const req = (path, body, token) => new Request('https://x' + path, { method: body ? 'POST' : 'GET', body: body && JSON.stringify(body), headers: token ? { authorization: 'Bearer ' + token } : {} });
const app = async (path, body) => { const r = await appRoutes(env, req(path, body)); return { status: r.status, ...(await r.json()) }; };

assert.deepEqual(await app('/config'), { status: 200, adsOn: true, gapMinutes: 1, minBuild: 0 });

const one = 'a'.repeat(32);
assert.equal((await app('/ping', { id: 'bad' })).status, 400);
await app('/ping', { id: one, build: 50 });
await app('/ping', { id: one, build: 51 });

let pushed;
const send = async (_, a) => { pushed = a; return { ok: true }; };
const call = async (path, body, token) => { const r = await admin(env, req(path, body, token), send); return { status: r.status, ...(await r.json()) }; };
assert.equal((await call('/admin/api/data')).status, 401);
assert.equal((await call('/admin/api/config', { adsOn: false, gapMinutes: 5, minBuild: 0 })).status, 401);
const { token } = await call('/admin/api/login', { password: env.ADMIN_PASSWORD, code: await totp(env.ADMIN_TOTP_SECRET, Date.now()) });

await call('/admin/api/send', { title: 'Hi', body: 'There' }, token);
assert.equal((await app('/report', { id: one, nid: 5, kind: 'opened' })).status, 404);
await app('/report', { id: one, nid: pushed.nid, kind: 'opened' });
await app('/report', { id: one, nid: pushed.nid, kind: 'received' });

assert.equal((await call('/admin/api/config', { adsOn: false, gapMinutes: 0, minBuild: 0 }, token)).status, 400);
assert.equal((await call('/admin/api/config', { adsOn: false, gapMinutes: 5, minBuild: 52 }, token)).status, 400);
assert.equal((await call('/admin/api/config', { adsOn: false, gapMinutes: 5, minBuild: 51 }, token)).status, 200);
assert.deepEqual(await app('/config'), { status: 200, adsOn: false, gapMinutes: 5, minBuild: 51 });

const d = await call('/admin/api/data', null, token);
assert.deepEqual(d.installs, { total: 1, today: 1, latest: 51 });
assert.equal(d.sent[0].ok, 1);
assert.equal(d.sent[0].received, 1);
assert.equal(d.sent[0].opened, 1);

// What a tap opens.
assert.equal((await call('/admin/api/send', { title: 'a', body: 'b', open: 'nowhere' }, token)).status, 400);
assert.equal((await call('/admin/api/send', { title: 'a', body: 'b', open: 'link', url: 'http://x.com' }, token)).status, 400);
await call('/admin/api/send', { title: 'a', body: 'b', open: 'link', url: 'https://example.com/promo' }, token);
const { buildMessage } = await import('./worker.js');
assert.equal(buildMessage(pushed).message.data.open, 'link');
assert.equal(buildMessage(pushed).message.data.url, 'https://example.com/promo');
await call('/admin/api/send', { title: 'a', body: 'b', open: 'tables', url: 'https://ignored.com' }, token);
assert.equal(pushed.url, '');

// Feedback: unread is counted until it is marked as read.
db.exec("INSERT INTO feedback (at, message) VALUES (1, 'first'), (2, 'second')");
assert.equal((await call('/admin/api/data', null, token)).unread, 2);
assert.equal((await call('/admin/api/read', { id: 2 })).status, 401);
await call('/admin/api/read', { id: 2 }, token);
await call('/admin/api/read', { id: 2 }, token);
const after = await call('/admin/api/data', null, token);
assert.equal(after.unread, 1);
assert.deepEqual(after.feedback.map((f) => [f.id, f.seen]), [[1, 0], [2, 1]]);

// The page's own script must be valid JavaScript.
const html = await (await admin(env, req('/admin'), send)).text();
new Function(html.split('<script>')[1].split('</script>')[0]);
console.log('app: all checks passed');
