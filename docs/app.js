'use strict';
const $ = (id) => document.getElementById(id);
const el = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); kids.forEach((k) => e.append(k)); return e; };

let me = null, today = null, selected = null, boardData = null, boardKey = 'byStreak', authMode = 'login';

// Server-Adresse: leer = gleicher Server (node server.js), sonst z. B. der Cloudflare Worker (config.js)
const CFG = window.DM_CONFIG || {};
const API_BASE = String(CFG.apiUrl || '').trim().replace(/\/+$/, '');
// Demo-Modus (demo.js): Frage aus fragen.txt, Daten nur im Browser – statt Server und Datenbank.
// An: config.js → demo: true, oder ?demo=1 in der Adresse. Aus: ?demo=0.
const DEMO_PARAM = new URLSearchParams(location.search).get('demo');
const DEMO = !!window.DM_DEMO && (DEMO_PARAM === '1' || (DEMO_PARAM !== '0' && CFG.demo === true));
const NO_BACKEND = !DEMO && !API_BASE && location.hostname.endsWith('github.io');
// Login und Gast-Kennung liegen im Browser (localStorage) und gehen als Header mit,
// damit es auch funktioniert, wenn Seite und Server auf verschiedenen Adressen liegen.
const store = {
  get: (k) => { try { return localStorage.getItem(k); } catch { return null; } },
  set: (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch {} },
};
async function api(path, body) {
  if (NO_BACKEND) throw new Error('Der Server ist noch nicht eingerichtet (config.js → apiUrl).');
  const headers = {};
  const tok = store.get('dmToken'), gid = store.get('dmGuest');
  if (tok) headers.Authorization = 'Bearer ' + tok;
  if (gid) headers['X-Guest-Id'] = gid;
  if (body) headers['Content-Type'] = 'application/json';
  if (DEMO) {
    const data = await window.DM_DEMO.request(path, body, { token: tok, guestId: gid });
    if (data.token !== undefined) store.set('dmToken', data.token);
    if (data.guestId) store.set('dmGuest', data.guestId);
    return data;
  }
  let res;
  try { res = await fetch(API_BASE + '/api/' + path, body ? { method: 'POST', headers, body: JSON.stringify(body) } : { headers }); }
  catch { throw new Error('Keine Verbindung zum Server.'); }
  const data = await res.json().catch(() => ({}));
  if (data.token !== undefined) store.set('dmToken', data.token);
  if (data.guestId) store.set('dmGuest', data.guestId);
  if (!res.ok) throw new Error(data.error || 'Fehler');
  return data;
}
const svgIcon = (name, cls = 'ic') => { const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'); s.setAttribute('class', cls); s.setAttribute('aria-hidden', 'true'); const u = document.createElementNS('http://www.w3.org/2000/svg', 'use'); u.setAttribute('href', '#i-' + name); s.append(u); return s; };
// Farbpunkt für Farbfragen aus den Design-Tokens (--dot-blau usw.), unbekannte Antwort = kein Punkt
const dotColor = (answer) => getComputedStyle(document.documentElement).getPropertyValue('--dot-' + answer.toLowerCase().replace(/\s+/g, '')).trim();
const fmt = (n) => Number(n).toLocaleString('de-AT');
function toast(msg) { const t = $('toast'); t.textContent = msg; t.classList.add('show'); setTimeout(() => t.classList.remove('show'), 3500); }

// ---------- Demo-Hinweis ----------
if (DEMO) $('demo-note').classList.remove('hidden');

// ---------- Tabs ----------
document.querySelectorAll('.tabs button').forEach((b) => b.onclick = () => showTab(b.dataset.tab));
function showTab(name) {
  document.querySelectorAll('.tabs button').forEach((b) => { const on = b.dataset.tab === name; b.classList.toggle('active', on); if (on) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current'); });
  window.scrollTo(0, 0);
  document.querySelectorAll('.tab').forEach((t) => t.classList.toggle('active', t.id === 'tab-' + name));
  if (name === 'leaderboard') loadBoard();
  if (name === 'profile') renderProfile();
}

// ---------- Header ----------
function renderUserbox() {
  const box = $('userbox'); box.textContent = '';
  if (me) {
    const st = el('span', { className: 'pill streak', title: 'Streak' }, svgIcon('flame'), String(me.streak)); st.setAttribute('aria-label', `Streak ${me.streak} ${me.streak === 1 ? 'Tag' : 'Tage'}`);
    const pt = el('span', { className: 'pill', title: 'Punkte' }, svgIcon('star'), fmt(me.points)); pt.setAttribute('aria-label', `${me.points} Punkte`);
    box.append(st, pt);
  }
  else box.append(el('a', { href: '#', textContent: 'Einloggen', onclick: (e) => { e.preventDefault(); openAuth('login'); } }));
}

// ---------- Heute ----------
async function loadToday() {
  today = await api('today');
  renderToday();
}
function renderToday() {
  const d = new Date(today.date + 'T12:00:00');
  $('q-date').textContent = d.toLocaleDateString('de-AT', { weekday: 'long', day: 'numeric', month: 'long' });
  $('q-emoji').textContent = today.question.emoji;
  $('q-text').textContent = today.question.text;
  $('q-total').textContent = `${fmt(today.total)} ${today.total === 1 ? 'Antwort' : 'Antworten'}`;

  const answered = !!today.myAnswer;
  $('answer-area').classList.toggle('hidden', answered);
  $('result-area').classList.toggle('hidden', !answered);
  $('guest-fields').classList.toggle('hidden', !!me || answered);

  if (!answered) renderOptions(); else renderResults();

  const cities = $('cities'); cities.textContent = '';
  if (!today.topCities.length) cities.append(el('li', { textContent: 'Noch niemand – sei die erste Antwort!' }));
  today.topCities.forEach((c) => cities.append(el('li', {}, el('span', {}, svgIcon('pin'), c.city), el('span', { textContent: fmt(c.count) }))));
}
function renderOptions() {
  const box = $('options'); box.textContent = ''; selected = null;
  const isText = today.question.type === 'text';
  // Textfeld ist immer da: bei Auswahlfragen als Alternative zu den Buttons
  $('text-form').classList.remove('hidden');
  $('text-answer').value = '';
  $('text-answer').placeholder = isText ? 'Deine Antwort eintippen …' : 'Eigene Antwort eintippen …';
  $('text-label').textContent = isText ? 'Deine Antwort' : 'Oder eigene Antwort';
  updateOwn();
  box.classList.toggle('hidden', isText);
  if (!isText) today.question.options.forEach((o) => {
    const b = el('button', { type: 'button' });
    const dot = dotColor(o);
    if (dot) { const d = el('span', { className: 'answer-dot' }); d.style.background = dot; d.setAttribute('aria-hidden', 'true'); b.append(d); }
    b.append(o); b.setAttribute('aria-pressed', 'false');
    b.onclick = () => { selected = o; $('text-answer').value = ''; updateOwn(); box.querySelectorAll('button').forEach((x) => { x.classList.toggle('sel', x === b); x.setAttribute('aria-pressed', String(x === b)); }); updateSubmit(); };
    box.append(b);
  });
  const savedName = localStorage.getItem('guestName'), savedCity = localStorage.getItem('guestCity');
  if (savedName) $('guest-name').value = savedName;
  if (savedCity) $('guest-city').value = savedCity;
  updateSubmit();
}
function currentAnswer() { return $('text-answer').value.trim() || selected; }
// Sobald man selbst tippt, wird die angeklickte Vorgabe abgewählt
$('text-answer').addEventListener('input', () => {
  if ($('text-answer').value.trim() && selected) { selected = null; $('options').querySelectorAll('button').forEach((x) => { x.classList.remove('sel'); x.setAttribute('aria-pressed', 'false'); }); }
  updateOwn();
});
// Zähler „12/40“ und Hervorhebung des Felds, sobald etwas drinsteht
function updateOwn() {
  const n = $('text-answer').value.length;
  $('own-count').textContent = `${n}/40`;
  $('own-count').setAttribute('aria-label', `${n} von 40 Zeichen`);
  $('own-box').classList.toggle('filled', !!$('text-answer').value.trim());
}
function updateSubmit() {
  const guestOk = me || ($('guest-name').value.trim().length >= 3 && $('guest-city').value.trim().length >= 2);
  $('submit-btn').disabled = !(currentAnswer() && guestOk);
}
['text-answer', 'guest-name', 'guest-city'].forEach((id) => $(id).addEventListener('input', updateSubmit));
$('text-form').onsubmit = (e) => { e.preventDefault(); if (!$('submit-btn').disabled) $('submit-btn').click(); };

$('submit-btn').onclick = async () => {
  $('answer-error').textContent = '';
  const body = { answer: currentAnswer() };
  if (!me) {
    body.guestName = $('guest-name').value.trim(); body.guestCity = $('guest-city').value.trim();
    localStorage.setItem('guestName', body.guestName); localStorage.setItem('guestCity', body.guestCity);
  }
  $('submit-btn').disabled = true;
  try {
    const r = await api('answer', body);
    today = r;
    if (r.user) { me = r.user; renderUserbox(); }
    renderToday();
    if (r.reward) showReward(r.reward);
    else $('reward').classList.add('hidden');
    $('result-card').focus({ preventScroll: false });
  } catch (e) { $('answer-error').textContent = e.message; updateSubmit(); }
};

function showReward(rw) {
  const box = $('reward'); box.textContent = ''; box.classList.remove('hidden');
  const title = rw.streak === 1 ? 'Dein erster Tag!' : `${rw.streak} Tage in Folge!`;
  const parts = [`+${rw.points} Punkte`, 'komm morgen wieder'];
  rw.newBadges.forEach((b) => { parts.splice(1, 0, `neues Abzeichen: ${b.emoji} ${b.name}`); toast(`${b.emoji} Abzeichen freigeschaltet: ${b.name}`); });
  box.append(el('div', { className: 'reward-ico' }, svgIcon('flame')), el('div', { className: 'reward-text' }, el('b', { textContent: title }), el('span', { textContent: parts.join(' · ') })));
}

function renderSameCity(c, box) {
  box.textContent = '';
  box.classList.toggle('hidden', !c);
  if (!c) return;
  const txt = el('span');
  if (c.others <= 0) {
    txt.append(el('b', { textContent: `In ${c.city}: noch niemand wie du.` }), c.cityTotal > 1 ? ` ${fmt(c.cityTotal)} Antworten aus ${c.city}.` : '');
  } else {
    txt.append(el('b', { textContent: `In ${c.city}: ${fmt(c.others)} ${c.others === 1 ? 'andere Person' : 'andere'} wie du.` }), ` ${fmt(c.total)} von ${fmt(c.cityTotal)} Antworten aus ${c.city}.`);
  }
  box.append(svgIcon('pin'), txt);
}

$('city-form').onsubmit = async (e) => {
  e.preventDefault();
  const box = $('city-result'); box.textContent = '';
  const name = $('city-input').value.trim();
  if (name.length < 2) return box.append(el('div', { className: 'error', textContent: 'Bitte gib eine Stadt ein.' }));
  try {
    const r = await api('city?name=' + encodeURIComponent(name));
    if (!r.total) return box.append(el('b', { textContent: `Aus ${r.city} hat heute noch niemand geantwortet.` }), el('span', { className: 'muted small', textContent: 'Kennst du jemanden dort? Schick die Frage weiter.' }));
    const ol = el('ol');
    r.top.forEach((t, i) => ol.append(el('li', {}, el('span', { textContent: `${i + 1}. ${t.answer}` }), el('span', { textContent: `${Math.round((t.count / r.total) * 100)} %` }))));
    box.append(
      el('div', { className: 'big-line' }, el('span', { className: 'big-number', textContent: fmt(r.same) }),
        el('span', { className: 'lbl' }, `${r.isOwnCity ? 'andere ' : ''}in ${r.city} sagen auch „${r.myAnswer}“`, el('span', { textContent: `von ${fmt(r.total)} ${r.total === 1 ? 'Antwort' : 'Antworten'} aus ${r.city}` }))),
      ol);
  } catch (err) { box.append(el('div', { className: 'error', textContent: err.message })); }
};

function renderResults() {
  $('my-answer').textContent = today.myAnswer;
  const s = today.sameAsMe;
  const unikat = s.others === 0;
  $('result-card').classList.toggle('unikat', unikat);
  if (unikat) {
    $('same-big').textContent = '🦄';
    $('same-label').textContent = today.total === 1 ? 'Du bist heute die erste Antwort.' : 'Du bist ein Unikat!';
    $('same-sub').textContent = today.total === 1 ? 'Noch niemand sonst hat geantwortet.' : 'Niemand sonst hat das geantwortet.';
  } else {
    $('same-big').textContent = fmt(s.others);
    $('same-label').textContent = s.others === 1 ? 'andere Person hat das auch gesagt' : 'andere haben das auch gesagt';
    $('same-sub').textContent = `${s.pct} % aller Antworten · Platz ${s.rank} von ${today.stats.length}`;
  }
  $('result-card').setAttribute('aria-label', unikat ? `Deine Antwort: ${today.myAnswer}. ${$('same-label').textContent}` : `Deine Antwort: ${today.myAnswer}. ${s.others} ${$('same-label').textContent}, ${s.pct} Prozent.`);
  $('stats-total').textContent = `${fmt(today.total)} ${today.total === 1 ? 'Antwort' : 'Antworten'}`;
  renderSameCity(today.sameCity, $('same-city'));
  $('city-list').replaceChildren(...(today.allCities || []).map((c) => el('option', { value: c })));
  if (!$('city-input').value && today.sameCity) $('city-input').value = today.sameCity.city;
  const stats = $('stats'); stats.textContent = '';
  today.stats.forEach((st) => {
    const mine = st.answer.toLowerCase() === today.myAnswer.toLowerCase();
    const fill = el('div', { className: 'fill' + (mine ? ' mine' : '') });
    const row = el('div', { className: 'bar-row' },
      el('div', { className: 'top-line', ariaHidden: 'true' }, el('span', { textContent: st.answer + (mine ? ' (du)' : '') }), el('span', { textContent: `${st.pct} %` })),
      el('div', { className: 'bar', ariaHidden: 'true' }, fill),
      el('span', { className: 'sr-only', textContent: `${st.answer}${mine ? ', deine Antwort' : ''}, ${st.pct} Prozent, ${st.count} ${st.count === 1 ? 'Person' : 'Leute'}` }));
    stats.append(row);
    requestAnimationFrame(() => fill.style.width = st.pct + '%');
  });
  const feed = $('feed'); feed.textContent = '';
  today.feed.forEach((f) => {
    const name = el('span', {}, el('b', { textContent: f.name }), ` aus ${f.city}`);
    if (f.example) name.append(el('span', { className: 'tag', textContent: 'Beispiel' }));
    else if (f.guest) name.append(el('span', { className: 'tag', textContent: 'Gast' }));
    const ini = el('span', { className: 'ini', textContent: (f.name[0] || '?').toUpperCase() }); ini.setAttribute('aria-hidden', 'true');
    feed.append(el('li', {}, ini, el('div', { className: 'txt' }, name, el('span', { className: 'sub', textContent: f.answer }))));
  });
}

// Countdown bis zur nächsten Frage
let target = 0;
setInterval(() => {
  if (!today) return;
  if (!target) target = Date.now() + today.nextQuestionIn;
  let ms = target - Date.now();
  if (ms <= 0) { target = 0; loadToday(); return; }
  const h = Math.floor(ms / 3600000), m = Math.floor(ms / 60000) % 60, s = Math.floor(ms / 1000) % 60;
  $('q-timer').textContent = `${h}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}, 1000);

// ---------- Rangliste ----------
document.querySelectorAll('.seg button').forEach((b) => b.onclick = () => {
  boardKey = b.dataset.board;
  document.querySelectorAll('.seg button').forEach((x) => { x.classList.toggle('active', x === b); x.setAttribute('aria-pressed', String(x === b)); });
  renderBoard();
});
async function loadBoard() { boardData = await api('leaderboard'); renderBoard(); }
function renderBoard() {
  const list = $('board'); list.textContent = '';
  const rows = boardData[boardKey];
  if (!rows.length) list.append(el('li', { className: 'hint', textContent: 'Noch keine Einträge.' }));
  rows.forEach((u, i) => {
    const medal = ['🥇', '🥈', '🥉'][i] || i + 1;
    const val = boardKey === 'byStreak' ? `${u.streak} ${u.streak === 1 ? 'Tag' : 'Tage'}` : `${fmt(u.points)} P.`;
    list.append(el('li', { className: me && me.username === u.username ? 'me' : '' },
      el('span', { className: 'pos', textContent: medal }),
      el('span', { className: 'nm' }, u.username, el('small', { textContent: `${u.city} · Level ${u.level}` })),
      el('span', { className: 'val', textContent: val })));
  });
}

// ---------- Profil ----------
async function renderProfile() {
  $('profile-guest').classList.toggle('hidden', !!me);
  $('profile-user').classList.toggle('hidden', !me);
  if (!me) return;
  const r = await api('me'); me = r.user; renderUserbox();
  $('p-avatar').textContent = me.username[0].toUpperCase();
  $('p-name').textContent = me.username;
  $('p-city').textContent = me.city;
  $('p-streak').textContent = me.streak;
  $('p-best').textContent = me.bestStreak;
  $('p-points').textContent = me.points;
  $('p-level').textContent = me.level;
  const prev = 50 * (me.level - 1) ** 2;
  const lvlPct = Math.round(((me.points - prev) / (me.nextLevelAt - prev)) * 100);
  $('p-levelbar').style.width = lvlPct + '%';
  $('p-levelbar-wrap').setAttribute('aria-valuenow', lvlPct);
  $('p-levelbar-wrap').setAttribute('aria-label', `Level ${me.level}, ${lvlPct} Prozent bis Level ${me.level + 1}`);
  $('p-levelhint').textContent = `Noch ${me.nextLevelAt - me.points} Punkte bis Level ${me.level + 1}. Längere Streaks = mehr Punkte pro Tag!`;
  const badges = $('p-badges'); badges.textContent = '';
  me.badges.forEach((b) => badges.append(el('div', { className: 'badge' + (b.earned ? '' : ' locked'), title: b.name }, el('span', { className: 'ico', textContent: b.emoji }), b.name)));
  const hist = $('p-history'); hist.textContent = '';
  const { items } = await api('history');
  if (!items.length) hist.append(el('li', { className: 'hint', textContent: 'Noch keine Antworten.' }));
  items.forEach((h) => { const ini = el('span', { className: 'ini', textContent: h.emoji }); ini.setAttribute('aria-hidden', 'true'); hist.append(el('li', {}, ini, el('div', { className: 'txt' }, el('b', { textContent: h.answer }), el('span', { className: 'sub', textContent: `${new Date(h.date).toLocaleDateString('de-AT')} · ${h.question}` })))); });
}
$('logout-btn').onclick = async () => { await api('logout', {}); me = null; renderUserbox(); showTab('today'); loadToday(); toast('Ausgeloggt.'); };

// ---------- Login / Registrierung ----------
document.addEventListener('click', (e) => { const o = e.target.closest('[data-open]'); if (o) { e.preventDefault(); openAuth(o.dataset.open); } });
function openAuth(mode) {
  authMode = mode; $('modal').classList.remove('hidden'); $('auth-error').textContent = '';
  const reg = mode === 'register';
  $('modal-title').textContent = reg ? 'Account erstellen' : 'Einloggen';
  $('auth-submit').textContent = reg ? 'Account erstellen' : 'Einloggen';
  $('a-city-wrap').classList.toggle('hidden', !reg);
  $('a-password').autocomplete = reg ? 'new-password' : 'current-password';
  if (reg && !$('a-username').value) { $('a-username').value = localStorage.getItem('guestName') || ''; $('a-city').value = localStorage.getItem('guestCity') || ''; }
  const sw = $('auth-switch'); sw.textContent = reg ? 'Schon registriert? ' : 'Neu hier? ';
  sw.append(el('a', { href: '#', textContent: reg ? 'Einloggen' : 'Account erstellen', onclick: (ev) => { ev.preventDefault(); openAuth(reg ? 'login' : 'register'); } }));
  $('a-username').focus();
}
$('modal-close').onclick = () => $('modal').classList.add('hidden');
$('modal').onclick = (e) => { if (e.target.id === 'modal') $('modal').classList.add('hidden'); };
$('auth-form').onsubmit = async (e) => {
  e.preventDefault(); $('auth-error').textContent = '';
  try {
    const r = await api(authMode, { username: $('a-username').value.trim(), city: $('a-city').value.trim(), password: $('a-password').value });
    me = r.user; $('modal').classList.add('hidden'); $('a-password').value = '';
    renderUserbox(); await loadToday();
    if (document.querySelector('#tab-profile.active')) renderProfile();
    toast(authMode === 'register' ? `Willkommen, ${me.username}! 🎉` : `Hi ${me.username} 👋`);
  } catch (err) { $('auth-error').textContent = err.message; }
};

// ---------- Start ----------
(async () => {
  try { me = (await api('me')).user; } catch {}
  renderUserbox();
  try { await loadToday(); }
  catch (e) { $('q-text').textContent = e.message; $('q-total').textContent = ''; }
})();
