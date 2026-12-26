// The owner's web admin at /admin. Sign in needs the password and a phone code.
import { readConfig } from './app.js';

const json = (d, status = 200) => new Response(JSON.stringify(d), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });
const enc = new TextEncoder();
const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');

async function hmac(keyBytes, data, hash) {
  const key = await crypto.subtle.importKey('raw', keyBytes, { name: 'HMAC', hash }, false, ['sign']);
  return crypto.subtle.sign('HMAC', key, data);
}

function base32(s) {
  let bits = '';
  for (const c of s.toUpperCase().replace(/[^A-Z2-7]/g, '')) bits += 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(c).toString(2).padStart(5, '0');
  return Uint8Array.from(bits.match(/.{8}/g) || [], (b) => parseInt(b, 2));
}

// The 6 digit code an authenticator app shows (changes every 30 seconds).
export async function totp(secret, now) {
  const msg = new DataView(new ArrayBuffer(8));
  msg.setUint32(4, Math.floor(now / 30000));
  const h = new Uint8Array(await hmac(base32(secret), msg.buffer, 'SHA-1'));
  const o = h[19] & 15;
  const n = ((h[o] & 127) << 24) | (h[o + 1] << 16) | (h[o + 2] << 8) | h[o + 3];
  return String(n % 1000000).padStart(6, '0');
}

const ready = (env) => (env.ADMIN_PASSWORD || '').length >= 10 && base32(env.ADMIN_TOTP_SECRET || '').length >= 10;
const sign = async (env, exp) => hex(await hmac(enc.encode(`${env.ADMIN_PASSWORD}|${env.ADMIN_TOTP_SECRET}`), enc.encode(String(exp)), 'SHA-256'));

async function signedIn(env, request) {
  const [exp, mac] = (request.headers.get('authorization') || '').replace('Bearer ', '').split('.');
  return Number(exp) > Date.now() && mac === (await sign(env, exp));
}

async function login(env, request) {
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  const now = Date.now();
  const f = await env.DB.prepare('SELECT COUNT(*) AS all_n, SUM(ip = ?1) AS mine FROM admin_fails WHERE at > ?2').bind(ip, now - 900000).first();
  if ((f?.mine || 0) >= 5 || (f?.all_n || 0) >= 30) return json({ error: 'Too many tries. Wait 15 minutes.' }, 429);
  const b = await request.json().catch(() => ({}));
  const codes = await Promise.all([-30000, 0, 30000].map((d) => totp(env.ADMIN_TOTP_SECRET, now + d)));
  const same = async (x) => hex(await crypto.subtle.digest('SHA-256', enc.encode(x)));
  if ((await same(String(b.password || ''))) !== (await same(env.ADMIN_PASSWORD)) || !codes.includes(String(b.code || '').trim())) {
    await env.DB.prepare('INSERT INTO admin_fails (ip, at) VALUES (?1, ?2)').bind(ip, now).run();
    return json({ error: 'Wrong password or code.' }, 401);
  }
  const exp = now + 2 * 3600000;
  return json({ token: `${exp}.${await sign(env, exp)}` });
}

export async function admin(env, request, send) {
  const path = new URL(request.url).pathname;
  if (path === '/admin') {
    return new Response(PAGE, { headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-frame-options': 'DENY' } });
  }
  if (!ready(env)) return json({ error: 'Add ADMIN_PASSWORD and ADMIN_TOTP_SECRET, then deploy again.' }, 503);
  if (path === '/admin/api/login' && request.method === 'POST') return login(env, request);
  if (!(await signedIn(env, request))) return json({ error: 'Please sign in again.' }, 401);
  if (path === '/admin/api/data') {
    // New (unread) ones first.
    const fb = await env.DB.prepare('SELECT f.id, at, message, contact, version, r.id IS NOT NULL AS seen FROM feedback f LEFT JOIN feedback_read r ON r.id = f.id ORDER BY seen, f.id DESC LIMIT 100').all();
    const unread = await env.DB.prepare('SELECT COUNT(*) AS n FROM feedback WHERE id NOT IN (SELECT id FROM feedback_read)').first();
    const sent = await env.DB.prepare(`SELECT at, title, body, ok,
      (SELECT COUNT(*) FROM app_reports r WHERE r.nid = s.at AND r.kind = 'received') AS received,
      (SELECT COUNT(*) FROM app_reports r WHERE r.nid = s.at AND r.kind = 'opened') AS opened
      FROM admin_sent s ORDER BY id DESC LIMIT 20`).all();
    // "Today" starts at midnight in Nigeria (UTC+1).
    const day = Math.floor((Date.now() + 3600000) / 86400000) * 86400000 - 3600000;
    const n = await env.DB.prepare('SELECT COUNT(*) AS total, SUM(first_at >= ?1) AS today, MAX(build) AS latest FROM installs').bind(day).first();
    return json({ feedback: fb.results, unread: unread.n, sent: sent.results, installs: { total: n.total, today: n.today || 0, latest: n.latest || 0 }, config: await readConfig(env) });
  }
  if (path === '/admin/api/read' && request.method === 'POST') {
    const b = await request.json().catch(() => ({}));
    if (!Number.isInteger(b.id)) return json({ error: 'Which feedback?' }, 400);
    await env.DB.prepare('INSERT OR IGNORE INTO feedback_read (id) VALUES (?1)').bind(b.id).run();
    return json({ ok: true });
  }
  if (path === '/admin/api/config' && request.method === 'POST') {
    const b = await request.json().catch(() => ({}));
    const gap = Number(b.gapMinutes);
    const min = Number(b.minBuild);
    if (typeof b.adsOn !== 'boolean' || !Number.isInteger(gap) || gap < 1 || gap > 60) return json({ error: 'Minutes must be a whole number from 1 to 60.' }, 400);
    const n = await env.DB.prepare('SELECT MAX(build) AS latest FROM installs').first();
    // Never higher than a version that exists, or everyone would be locked out.
    if (!Number.isInteger(min) || min < 0 || min > (n.latest || 0)) return json({ error: `The oldest allowed build must be from 0 to ${n.latest || 0}.` }, 400);
    await env.DB.prepare('INSERT INTO app_config (id, ads_on, gap_minutes, min_build) VALUES (1, ?1, ?2, ?3) ON CONFLICT(id) DO UPDATE SET ads_on = ?1, gap_minutes = ?2, min_build = ?3')
      .bind(b.adsOn ? 1 : 0, gap, min).run();
    return json({ ok: true });
  }
  if (path === '/admin/api/send' && request.method === 'POST') {
    const b = await request.json().catch(() => ({}));
    const title = String(b.title || '').trim().slice(0, 60);
    const body = String(b.body || '').trim().slice(0, 180);
    if (!title || !body) return json({ error: 'Write a title and a message.' }, 400);
    // What a tap opens: just the app, one of its pages, Google Play or a web link.
    const open = String(b.open || '');
    if (!['', 'scores', 'tables', 'tips', 'highlights', 'favorites', 'play', 'link'].includes(open)) return json({ error: 'Choose what a tap opens.' }, 400);
    const url = open === 'link' ? String(b.url || '').trim() : '';
    if (open === 'link' && !(url.length <= 500 && /^https:\/\/[^\s/]+\.[^\s]+$/i.test(url))) return json({ error: 'Write a full link that starts with https://' }, 400);
    // Saved before sending, so a fast "received" note is not turned away.
    const nid = Date.now();
    await env.DB.prepare('INSERT INTO admin_sent (at, title, body, ok) VALUES (?1, ?2, ?3, 0)').bind(nid, title, body).run();
    const r = await send(env, { type: 'system', topic: 'system', title, body, nid, open, url });
    if (r.ok) await env.DB.prepare('UPDATE admin_sent SET ok = 1 WHERE at = ?1').bind(nid).run();
    return r.ok ? json({ ok: true }) : json({ error: 'Google did not accept it. ' + (r.error || r.text || '') }, 502);
  }
  return json({ error: 'not found' }, 404);
}

const PAGE = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>9etScore Admin</title><style>
:root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;background:#0B0F14;color:#EEF2F6;font:16px Roboto,system-ui,sans-serif}
main{max-width:480px;margin:auto;padding:20px 20px 96px}h1{font-size:22px;font-weight:500}p,small{color:#A9B4C2}
input,textarea,select{width:100%;margin:6px 0 14px;padding:16px;border:0;border-bottom:2px solid #4FD8C4;border-radius:8px 8px 0 0;background:#151B22;color:inherit;font:inherit}
button{font:500 15px inherit;border:0;cursor:pointer}.go{width:100%;min-height:48px;border-radius:24px;background:#4FD8C4;color:#00201C}
.card{background:#151B22;border-radius:12px;padding:16px;margin:10px 0;overflow-wrap:anywhere}.big{font-size:40px}.read{margin-top:12px;min-height:40px;padding:0 20px;border-radius:20px;background:#4FD8C4;color:#00201C}.seen{opacity:.55}
nav{position:fixed;left:0;right:0;bottom:0;display:flex;background:#151B22}nav button{flex:1;min-height:64px;background:none;color:#A9B4C2}nav button.on{color:#4FD8C4}[hidden]{display:none!important}
</style></head><body><main>
<section id="in"><h1>9etScore Admin</h1><p>Sign in to manage your app</p><label>Password<input id="pw" type="password" autocomplete="current-password"></label><label>6 digit code<input id="code" inputmode="numeric" maxlength="6" autocomplete="one-time-code"></label><button class="go" id="login">Sign in</button></section>
<section id="home" hidden><h1>Overview</h1><div class="card"><small>Total installs</small><div class="big" id="total">0</div><small id="today"></small></div><div class="card"><small>Ads</small><div id="adstate"></div></div><div class="card"><small>Latest version</small><div id="latest"></div></div><div class="card"><small>New feedback</small><div class="big" id="nfb">0</div></div><div class="card"><small>Last notification</small><div id="last">None yet</div></div></section>
<section id="fb" hidden><h1>Feedback</h1><div id="list"></div></section>
<section id="msg" hidden><h1>Send notification</h1><label>Title<input id="title" maxlength="60"></label><label>Message<textarea id="body" rows="3" maxlength="180"></textarea></label><label>When people tap it<select id="open"><option value="">Open the app</option><option value="scores">Open Scores</option><option value="tables">Open Tables</option><option value="tips">Open Tips</option><option value="highlights">Open Highlights</option><option value="favorites">Open Favorites</option><option value="play">Open Google Play (for updates)</option><option value="link">Open a web link</option></select></label><label id="urlbox" hidden>Link<input id="url" type="url" maxlength="500" placeholder="https://"></label><button class="go" id="send">Send to everyone</button><h1>Sent before</h1><div id="sent"></div></section>
<section id="ctl" hidden><h1>Controls</h1><div class="card"><label><input id="ads" type="checkbox" style="width:auto"> Show ads</label></div><label>Minutes between full screen ads (at least)<input id="gap" type="number" min="1" max="60"></label><div class="card"><label><input id="force" type="checkbox" style="width:auto"> Force update</label></div><div id="forcebox" hidden><label>Oldest build allowed<input id="min" type="number" min="1"></label><p>Phones below this build must update before they can use the app.</p></div><p>Turn force update on only after the app is on Google Play.</p><button class="go" id="save">Save changes</button></section>
<p id="note" role="status"></p></main>
<nav id="nav" hidden><button data-t="home">Home</button><button data-t="fb">Feedback</button><button data-t="msg">Message</button><button data-t="ctl">Controls</button></nav>
<script>
const $=(i)=>document.getElementById(i);let token=sessionStorage.getItem('t')||'';
const note=(t)=>{$('note').textContent=t};
function show(t){for(const s of ['in','home','fb','msg','ctl'])$(s).hidden=s!==t;$('nav').hidden=t==='in';for(const b of $('nav').children)b.className=b.dataset.t===t?'on':''}
async function api(p,body){const r=await fetch('/admin/api/'+p,{method:body?'POST':'GET',headers:{authorization:'Bearer '+token},body:body&&JSON.stringify(body)});const d=await r.json();if(!r.ok){if(r.status===401&&p!=='login')show('in');throw new Error(d.error)}return d}
function card(box,lines){const c=document.createElement('div');c.className='card';lines.forEach((t,i)=>{const e=document.createElement(i?'small':'div');e.style.display='block';e.textContent=t;c.append(e)});box.append(c);return c}
async function load(){const d=await api('data');$('nfb').textContent=d.unread;const i=d.installs,c=d.config;$('total').textContent=i.total;$('today').textContent='New today: '+i.today;$('adstate').textContent=c.adsOn?'On':'Off';$('latest').textContent=i.latest?'Build '+i.latest:'Not known yet';$('ads').checked=c.adsOn;$('gap').value=c.gapMinutes;$('force').checked=c.minBuild>0;$('forcebox').hidden=!c.minBuild;$('min').value=c.minBuild||i.latest;$('last').textContent=d.sent[0]?d.sent[0].title+' · opened '+d.sent[0].opened:'None yet';$('list').textContent='';$('sent').textContent='';
if(!d.feedback.length)card($('list'),['No feedback yet']);
for(const f of d.feedback){const c=card($('list'),[f.message,new Date(f.at).toLocaleString()+(f.contact?' · '+f.contact:'')+(f.version?' · v'+f.version:'')+(f.seen?' · Read':'')]);
if(f.seen)c.className='card seen';else{const k=document.createElement('button');k.className='read';k.textContent='Mark as read';k.onclick=async()=>{k.disabled=true;try{await api('read',{id:f.id});await load()}catch(e){note(e.message);k.disabled=false}};c.append(k)}}
for(const s of d.sent)card($('sent'),[s.title,s.body,new Date(s.at).toLocaleString(),s.ok?'Sent · Received '+s.received+' · Opened '+s.opened:'Failed'])}
$('login').onclick=async()=>{try{note('');token=(await api('login',{password:$('pw').value,code:$('code').value})).token;sessionStorage.setItem('t',token);$('pw').value=$('code').value='';await load();show('home')}catch(e){note(e.message)}};
$('open').onchange=()=>{$('urlbox').hidden=$('open').value!=='link'};
$('send').onclick=async()=>{const title=$('title').value.trim(),body=$('body').value.trim();if(!title||!body)return note('Write a title and a message.');const open=$('open').value,url=$('url').value.trim();if(open==='link'&&!url.startsWith('https://'))return note('Write a full link that starts with https://');if(!confirm('Send this to everyone now?\\nTap: '+$('open').selectedOptions[0].text+(open==='link'?'\\n'+url:'')))return;$('send').disabled=true;try{await api('send',{title,body,open,url});note('Sent.');$('title').value=$('body').value=$('url').value=$('open').value='';$('urlbox').hidden=true;await load()}catch(e){note(e.message)}$('send').disabled=false};
$('force').onchange=()=>{$('forcebox').hidden=!$('force').checked};
$('save').onclick=async()=>{const adsOn=$('ads').checked,gapMinutes=Number($('gap').value),minBuild=$('force').checked?Number($('min').value):0;if($('force').checked&&!(minBuild>0))return note('Open the new app on a phone first, then turn force update on.');if(!confirm('Change the app for everyone?\\nAds: '+(adsOn?'on':'off')+'\\nMinutes between ads: '+gapMinutes+'\\nForce update: '+(minBuild?'on, below build '+minBuild:'off')))return;$('save').disabled=true;try{await api('config',{adsOn,gapMinutes,minBuild});await load();note('Saved. Phones pick it up when they next open the app.')}catch(e){note(e.message)}$('save').disabled=false};
for(const b of $('nav').children)b.onclick=()=>{note('');show(b.dataset.t);load().catch((e)=>note(e.message))};
if(token)load().then(()=>show('home')).catch(()=>show('in'));
</script></body></html>`;
