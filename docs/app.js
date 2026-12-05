'use strict';
const $ = (id) => document.getElementById(id);
const el = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); kids.forEach((k) => e.append(k)); return e; };

let me = null, today = null, selected = null, boardData = null, boardKey = 'byStreak', authMode = 'login';

// Server-Adresse: leer = gleicher Server (node server.js), sonst z. B. der Cloudflare Worker (config.js)
const API_BASE = String((window.DM_CONFIG && window.DM_CONFIG.apiUrl) || '').trim().replace(/\/+$/, '');
const NO_BACKEND = !API_BASE && location.hostname.endsWith('github.io');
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
  let res;
  try { res = await fetch(API_BASE + '/api/' + path, body ? { method: 'POST', headers, body: JSON.stringify(body) } : { headers }); }
  catch { throw new Error('Keine Verbindung zum Server.'); }
  const data = await res.json().catch(() => ({}));
  if (data.token !== undefined) store.set('dmToken', data.token);
  if (data.guestId) store.set('dmGuest', data.guestId);
  if (!res.ok) throw new Error(data.error || 'Fehler');
  return data;
}
function toast(msg) { const t = $('toast'); t.textContent = msg; t.classList.add('show'); setTimeout(() => t.classList.remove('show'), 3500); }

// ---------- Tabs ----------
document.querySelectorAll('.tabs button').forEach((b) => b.onclick = () => showTab(b.dataset.tab));
function showTab(name) {
  document.querySelectorAll('.tabs button').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
  document.querySelectorAll('.tab').forEach((t) => t.classList.toggle('active', t.id === 'tab-' + name));
  if (name === 'leaderboard') loadBoard();
  if (name === 'profile') renderProfile();
}

// ---------- Header ----------
function renderUserbox() {
  const box = $('userbox'); box.textContent = '';
  if (me) box.append(el('span', { className: 'pill', textContent: `🔥 ${me.streak}` }), el('span', { className: 'pill', textContent: `⭐ ${me.points}` }));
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
  $('q-total').textContent = `${today.total} ${today.total === 1 ? 'Antwort' : 'Antworten'}`;

  const answered = !!today.myAnswer;
  $('answer-area').classList.toggle('hidden', answered);
  $('result-area').classList.toggle('hidden', !answered);
  $('guest-fields').classList.toggle('hidden', !!me || answered);

  if (!answered) renderOptions(); else renderResults();

  const cities = $('cities'); cities.textContent = '';
  if (!today.topCities.length) cities.append(el('li', { textContent: 'Noch niemand – sei die/der Erste!' }));
  today.topCities.forEach((c) => cities.append(el('li', {}, el('span', { textContent: '📍 ' + c.city }), el('b', { textContent: c.count }))));
}
function renderOptions() {
  const box = $('options'); box.textContent = ''; selected = null;
  const isText = today.question.type === 'text';
  // Textfeld ist immer da: bei Auswahlfragen als Alternative zu den Buttons
  $('text-form').classList.remove('hidden');
  $('text-answer').value = '';
  $('text-answer').placeholder = isText ? 'Deine Antwort…' : 'Oder eigene Antwort eintippen…';
  box.classList.toggle('hidden', isText);
  if (!isText) today.question.options.forEach((o) => {
    const b = el('button', { type: 'button', textContent: o });
    b.onclick = () => { selected = o; $('text-answer').value = ''; box.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === b)); updateSubmit(); };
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
  if ($('text-answer').value.trim() && selected) { selected = null; $('options').querySelectorAll('button').forEach((x) => x.classList.remove('sel')); }
});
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
  } catch (e) { $('answer-error').textContent = e.message; updateSubmit(); }
};

function showReward(rw) {
  const box = $('reward'); box.textContent = ''; box.classList.remove('hidden');
  box.append(el('div', { className: 'big', textContent: `+${rw.points} Punkte` }), el('div', { textContent: `🔥 ${rw.streak} ${rw.streak === 1 ? 'Tag' : 'Tage'} Streak – komm morgen wieder!` }));
  rw.newBadges.forEach((b) => { box.append(el('div', { textContent: `Neues Abzeichen: ${b.emoji} ${b.name}` })); toast(`${b.emoji} Abzeichen freigeschaltet: ${b.name}`); });
}

function renderSameCity(c, box) {
  box.textContent = '';
  if (!c) return;
  if (c.others <= 0) {
    box.append(`📍 In ${c.city} hat sonst noch niemand dasselbe geantwortet` + (c.cityTotal > 1 ? ` (${c.cityTotal} Antworten aus ${c.city}).` : '.'));
  } else {
    box.append('📍 In ' + c.city + ': ', el('b', { textContent: c.others }), ` ${c.others === 1 ? 'andere Person hat' : 'andere Leute haben'} dasselbe geantwortet · ${c.total} von ${c.cityTotal} Antworten aus ${c.city}`);
  }
}

$('city-form').onsubmit = async (e) => {
  e.preventDefault();
  const box = $('city-result'); box.textContent = '';
  const name = $('city-input').value.trim();
  if (name.length < 2) return box.append(el('div', { className: 'error', textContent: 'Bitte gib eine Stadt ein.' }));
  try {
    const r = await api('city?name=' + encodeURIComponent(name));
    if (!r.total) return box.append(el('div', { className: 'sub', textContent: `Aus ${r.city} hat heute noch niemand geantwortet.` }));
    const who = r.same === 1 ? 'Person hat' : 'Leute haben';
    box.append(
      el('div', { className: 'big', textContent: r.same }),
      el('div', { className: 'sub', textContent: `${r.isOwnCity ? 'andere ' : ''}${who} in ${r.city} ebenfalls „${r.myAnswer}“ geantwortet · ${r.total} ${r.total === 1 ? 'Antwort' : 'Antworten'} aus ${r.city} insgesamt` }),
      el('div', { className: 'top', textContent: 'Top in ' + r.city + ': ' + r.top.map((t) => `${t.answer} (${t.count})`).join(' · ') }));
  } catch (err) { box.append(el('div', { className: 'error', textContent: err.message })); }
};

function renderResults() {
  $('my-answer').textContent = today.myAnswer;
  const s = today.sameAsMe;
  if (s.others === 0) {
    $('same-big').textContent = '🦄';
    $('same-sub').textContent = today.total === 1 ? 'Du bist heute die/der Erste – noch niemand sonst hat geantwortet.' : 'Niemand sonst hat das geantwortet – du bist ein Unikat!';
  } else {
    $('same-big').textContent = s.others;
    $('same-sub').textContent = `${s.others === 1 ? 'andere Person hat' : 'andere Leute haben'} dasselbe geantwortet wie du · ${s.pct} % aller Antworten · Platz ${s.rank} der beliebtesten`;
  }
  renderSameCity(today.sameCity, $('same-city'));
  $('city-list').replaceChildren(...(today.allCities || []).map((c) => el('option', { value: c })));
  if (!$('city-input').value && today.sameCity) $('city-input').value = today.sameCity.city;
  const stats = $('stats'); stats.textContent = '';
  today.stats.forEach((st) => {
    const mine = st.answer.toLowerCase() === today.myAnswer.toLowerCase();
    const fill = el('div', { className: 'fill' });
    stats.append(el('div', { className: 'stat-row' + (mine ? ' mine' : '') },
      el('div', { className: 'top-line' }, el('span', { textContent: (mine ? '👉 ' : '') + st.answer }), el('span', { textContent: `${st.count} ${st.count === 1 ? 'Person' : 'Leute'} · ${st.pct} %` })),
      el('div', { className: 'bar' }, fill)));
    requestAnimationFrame(() => fill.style.width = st.pct + '%');
  });
  const feed = $('feed'); feed.textContent = '';
  today.feed.forEach((f) => {
    const who = el('span', { className: 'who' }, el('b', { textContent: f.name }), ` aus ${f.city}`);
    if (f.guest) who.append(el('span', { className: 'tag', textContent: 'Gast' }));
    feed.append(el('li', {}, who, el('span', { className: 'ans', textContent: f.answer })));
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
  document.querySelectorAll('.seg button').forEach((x) => x.classList.toggle('active', x === b));
  renderBoard();
});
async function loadBoard() { boardData = await api('leaderboard'); renderBoard(); }
function renderBoard() {
  const list = $('board'); list.textContent = '';
  const rows = boardData[boardKey];
  if (!rows.length) list.append(el('li', { className: 'hint', textContent: 'Noch keine Einträge.' }));
  rows.forEach((u, i) => {
    const medal = ['🥇', '🥈', '🥉'][i] || i + 1;
    const val = boardKey === 'byStreak' ? `🔥 ${u.streak}` : `⭐ ${u.points}`;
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
  $('p-city').textContent = '📍 ' + me.city;
  $('p-streak').textContent = me.streak;
  $('p-best').textContent = me.bestStreak;
  $('p-points').textContent = me.points;
  $('p-level').textContent = me.level;
  const prev = 50 * (me.level - 1) ** 2;
  $('p-levelbar').style.width = Math.round(((me.points - prev) / (me.nextLevelAt - prev)) * 100) + '%';
  $('p-levelhint').textContent = `Noch ${me.nextLevelAt - me.points} Punkte bis Level ${me.level + 1}. Längere Streaks = mehr Punkte pro Tag!`;
  const badges = $('p-badges'); badges.textContent = '';
  me.badges.forEach((b) => badges.append(el('div', { className: 'badge' + (b.earned ? '' : ' locked'), title: b.name }, el('span', { className: 'ico', textContent: b.emoji }), b.name)));
  const hist = $('p-history'); hist.textContent = '';
  const { items } = await api('history');
  if (!items.length) hist.append(el('li', { className: 'hint', textContent: 'Noch keine Antworten.' }));
  items.forEach((h) => hist.append(el('li', {}, el('span', { className: 'who', textContent: `${h.emoji} ${new Date(h.date).toLocaleDateString('de-AT')} – ${h.question}` }), el('span', { className: 'ans', textContent: h.answer }))));
}
$('logout-btn').onclick = async () => { await api('logout', {}); me = null; renderUserbox(); showTab('today'); loadToday(); toast('Ausgeloggt.'); };

// ---------- Login / Registrierung ----------
document.addEventListener('click', (e) => { const o = e.target.closest('[data-open]'); if (o) { e.preventDefault(); openAuth(o.dataset.open); } });
function openAuth(mode) {
  authMode = mode; $('modal').classList.remove('hidden'); $('auth-error').textContent = '';
  const reg = mode === 'register';
  $('modal-title').textContent = reg ? 'Account erstellen' : 'Einloggen';
  $('auth-submit').textContent = reg ? 'Los geht’s 🔥' : 'Einloggen';
  $('a-city').classList.toggle('hidden', !reg);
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
