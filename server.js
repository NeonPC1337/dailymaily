// DailyMaily – Backend ohne externe Abhängigkeiten (Node.js >= 18)
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const QUESTIONS = require('./questions');

const PORT = Number(process.env.PORT) || 3000;
const TZ = process.env.TZ_APP || 'Europe/Vienna';
const DATA_DIR = path.join(__dirname, 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');
const PUBLIC_DIR = path.join(__dirname, 'public');
const SESSION_DAYS = 60;

// ---------- Datenbank (JSON-Datei, atomar geschrieben) ----------
fs.mkdirSync(DATA_DIR, { recursive: true });
let db = { users: {}, sessions: {}, answers: [] };
if (fs.existsSync(DB_FILE)) db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
let saveTimer = null;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    const tmp = DB_FILE + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(db));
    fs.renameSync(tmp, DB_FILE);
  }, 200);
}
process.on('SIGINT', () => { fs.writeFileSync(DB_FILE, JSON.stringify(db)); process.exit(0); });

// ---------- Datum & Tagesfrage ----------
const dateFmt = new Intl.DateTimeFormat('en-CA', { timeZone: TZ, year: 'numeric', month: '2-digit', day: '2-digit' });
const today = () => dateFmt.format(new Date());
const dayIndex = (d) => Math.floor(Date.parse(d + 'T00:00:00Z') / 86400000);
const addDays = (d, n) => new Date((dayIndex(d) + n) * 86400000).toISOString().slice(0, 10);

function seededRandom(seed) { // mulberry32
  return () => {
    seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
// Pro Zyklus wird der Pool neu gemischt -> keine Wiederholung, bis alle Fragen dran waren
function questionFor(date) {
  const idx = dayIndex(date), n = QUESTIONS.length;
  const cycle = Math.floor(idx / n);
  const order = QUESTIONS.map((_, i) => i);
  const rnd = seededRandom(cycle * 7919 + 13);
  for (let i = n - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
  return QUESTIONS[order[idx % n]];
}

// ---------- Belohnungen ----------
const BADGES = [
  { id: 'first', name: 'Erste Antwort', emoji: '🌱', test: (u) => u.totalAnswers >= 1 },
  { id: 'streak3', name: '3-Tage-Streak', emoji: '🔥', test: (u) => u.bestStreak >= 3 },
  { id: 'streak7', name: 'Wochenkrieger', emoji: '⚡', test: (u) => u.bestStreak >= 7 },
  { id: 'streak14', name: '2 Wochen am Stück', emoji: '💪', test: (u) => u.bestStreak >= 14 },
  { id: 'streak30', name: 'Monatsmonster', emoji: '🏆', test: (u) => u.bestStreak >= 30 },
  { id: 'streak100', name: 'Legende', emoji: '👑', test: (u) => u.bestStreak >= 100 },
  { id: 'early', name: 'Frühaufsteher (5–7 Uhr)', emoji: '🌅', test: (u) => u.earlyBird },
  { id: 'answers50', name: '50 Antworten', emoji: '🎯', test: (u) => u.totalAnswers >= 50 },
];
const pointsFor = (streak) => 10 + Math.min(streak - 1, 20) * 2; // 10 bis 50 Punkte
const levelFor = (pts) => Math.floor(Math.sqrt(pts / 50)) + 1;
function currentStreak(u) {
  const t = today();
  return u.lastAnswerDate === t || u.lastAnswerDate === addDays(t, -1) ? u.streak : 0;
}
function publicUser(u) {
  return {
    username: u.username, city: u.city, points: u.points, level: levelFor(u.points),
    nextLevelAt: 50 * levelFor(u.points) ** 2, streak: currentStreak(u), bestStreak: u.bestStreak,
    totalAnswers: u.totalAnswers, answeredToday: u.lastAnswerDate === today(),
    badges: BADGES.map((b) => ({ id: b.id, name: b.name, emoji: b.emoji, earned: b.test(u) })),
    createdAt: u.createdAt,
  };
}

// ---------- Passwörter & Sessions ----------
function hashPassword(pw, salt = crypto.randomBytes(16).toString('hex')) {
  return salt + ':' + crypto.scryptSync(pw, salt, 64).toString('hex');
}
function checkPassword(pw, stored) {
  const [salt, hash] = stored.split(':');
  const test = crypto.scryptSync(pw, salt, 64);
  return crypto.timingSafeEqual(test, Buffer.from(hash, 'hex'));
}
function parseCookies(req) {
  return Object.fromEntries((req.headers.cookie || '').split(';').map((c) => c.trim().split('=')).filter((p) => p[0]).map(([k, ...v]) => [k, decodeURIComponent(v.join('='))]));
}
function sessionUser(req) {
  const tok = parseCookies(req).sid;
  const s = tok && db.sessions[tok];
  if (!s || s.expires < Date.now()) return null;
  return db.users[s.user] || null;
}
function createSession(res, key) {
  const tok = crypto.randomBytes(32).toString('hex');
  db.sessions[tok] = { user: key, expires: Date.now() + SESSION_DAYS * 86400000 };
  res.setHeader('Set-Cookie', `sid=${tok}; HttpOnly; SameSite=Lax; Path=/; Max-Age=${SESSION_DAYS * 86400}`);
}

// ---------- Rate-Limit für Login/Registrierung ----------
const hits = new Map();
function limited(ip, max = 20, windowMs = 10 * 60 * 1000) {
  const now = Date.now();
  const arr = (hits.get(ip) || []).filter((t) => now - t < windowMs);
  arr.push(now); hits.set(ip, arr);
  return arr.length > max;
}

// ---------- Validierung ----------
const USER_RE = /^[A-Za-z0-9_.-]{3,20}$/;
const clean = (s, max) => String(s || '').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, max);

// ---------- Hilfsfunktionen HTTP ----------
function send(res, status, obj) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(obj));
}
function readBody(req) {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (c) => { data += c; if (data.length > 10000) { reject(new Error('too big')); req.destroy(); } });
    req.on('end', () => { try { resolve(data ? JSON.parse(data) : {}); } catch { reject(new Error('bad json')); } });
  });
}
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon', '.json': 'application/json' };
function serveStatic(req, res) {
  const urlPath = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  const file = path.normalize(path.join(PUBLIC_DIR, urlPath === '/' ? 'index.html' : urlPath));
  if (!file.startsWith(PUBLIC_DIR)) { res.writeHead(403); return res.end(); }
  fs.readFile(file, (err, buf) => {
    if (err) { // SPA-Fallback
      return fs.readFile(path.join(PUBLIC_DIR, 'index.html'), (e2, b2) => { res.writeHead(e2 ? 404 : 200, { 'Content-Type': MIME['.html'] }); res.end(b2); });
    }
    res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' });
    res.end(buf);
  });
}

// ---------- API ----------
function todayPayload(user, guestId) {
  const date = today();
  const q = questionFor(date);
  const answers = db.answers.filter((a) => a.date === date);
  // Gleiche Antworten zusammenzählen (Groß-/Kleinschreibung & Leerzeichen egal)
  const norm = (s) => s.toLowerCase().replace(/\s+/g, ' ').trim();
  const counts = {};
  for (const a of answers) {
    const k = norm(a.answer);
    if (!counts[k]) counts[k] = { answer: a.answer, count: 0 };
    counts[k].count++;
  }
  const stats = Object.values(counts).map((c) => ({ ...c, pct: Math.round((c.count / answers.length) * 100) })).sort((a, b) => b.count - a.count);
  const cities = {};
  for (const a of answers) cities[a.city] = (cities[a.city] || 0) + 1;
  const mine = answers.find((a) => (user && a.user === user.username.toLowerCase()) || (!user && guestId && a.guestId === guestId));
  const same = mine ? counts[norm(mine.answer)] : null;
  // Gleiche Antwort in derselben Stadt
  let sameCity = null;
  if (mine) {
    const inCity = answers.filter((a) => norm(a.city) === norm(mine.city));
    const sameInCity = inCity.filter((a) => norm(a.answer) === norm(mine.answer)).length;
    sameCity = { city: mine.city, others: sameInCity - 1, total: sameInCity, cityTotal: inCity.length };
  }
  return {
    date, question: { text: q.text, emoji: q.emoji, type: q.type, options: q.options || null },
    myAnswer: mine ? mine.answer : null,
    sameCity,
    sameAsMe: same ? { others: same.count - 1, total: same.count, pct: Math.round((same.count / answers.length) * 100), rank: stats.findIndex((s) => norm(s.answer) === norm(mine.answer)) + 1 } : null,
    total: answers.length, stats: mine ? stats : null, // Ergebnisse erst nach eigener Antwort sichtbar
    allCities: mine ? [...new Set(answers.map((a) => a.city))].sort((a, b) => a.localeCompare(b, 'de')) : null,
    topCities: Object.entries(cities).sort((a, b) => b[1] - a[1]).slice(0, 5).map(([city, count]) => ({ city, count })),
    feed: mine ? answers.slice(-40).reverse().map((a) => ({ name: a.name, city: a.city, answer: a.answer, guest: !!a.guestId, time: a.ts })) : null,
    nextQuestionIn: msUntilMidnight(),
  };
}
function msUntilMidnight() {
  const now = new Date();
  const parts = Object.fromEntries(new Intl.DateTimeFormat('en-GB', { timeZone: TZ, hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }).formatToParts(now).map((p) => [p.type, p.value]));
  const secs = (+parts.hour % 24) * 3600 + +parts.minute * 60 + +parts.second;
  return (86400 - secs) * 1000;
}
function hourInTz() {
  return +new Intl.DateTimeFormat('en-GB', { timeZone: TZ, hour: '2-digit', hour12: false }).format(new Date()) % 24;
}

async function api(req, res, route) {
  const ip = req.socket.remoteAddress;
  const user = sessionUser(req);
  const cookies = parseCookies(req);

  if (route === 'GET /api/me') return send(res, 200, { user: user ? publicUser(user) : null });

  if (route === 'POST /api/register' || route === 'POST /api/login') {
    if (limited(ip)) return send(res, 429, { error: 'Zu viele Versuche. Bitte später nochmal.' });
    const b = await readBody(req);
    const username = clean(b.username, 20), password = String(b.password || '');
    const key = username.toLowerCase();
    if (route === 'POST /api/register') {
      const city = clean(b.city, 40);
      if (!USER_RE.test(username)) return send(res, 400, { error: 'Username: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -' });
      if (city.length < 2) return send(res, 400, { error: 'Bitte gib eine Stadt an.' });
      if (password.length < 6) return send(res, 400, { error: 'Passwort muss mindestens 6 Zeichen haben.' });
      if (db.users[key]) return send(res, 409, { error: 'Dieser Username ist schon vergeben.' });
      db.users[key] = { username, city, pw: hashPassword(password), points: 0, streak: 0, bestStreak: 0, totalAnswers: 0, lastAnswerDate: null, earlyBird: false, createdAt: new Date().toISOString() };
    } else {
      const u = db.users[key];
      if (!u || !checkPassword(password, u.pw)) return send(res, 401, { error: 'Username oder Passwort falsch.' });
    }
    createSession(res, key); save();
    return send(res, 200, { user: publicUser(db.users[key]) });
  }

  if (route === 'POST /api/logout') {
    if (cookies.sid) delete db.sessions[cookies.sid];
    res.setHeader('Set-Cookie', 'sid=; HttpOnly; Path=/; Max-Age=0'); save();
    return send(res, 200, { ok: true });
  }

  if (route === 'GET /api/today') return send(res, 200, todayPayload(user, cookies.gid));

  if (route === 'POST /api/answer') {
    const b = await readBody(req);
    const date = today(), q = questionFor(date);
    let answer = clean(b.answer, 40);
    if (!answer) return send(res, 400, { error: 'Bitte wähle eine Antwort.' });
    // Vorgegebene Antwort angeklickt ODER eigene Antwort eingetippt.
    // Tippt jemand eine Vorgabe ab (z.B. "grau"), wird sie auf die Vorgabe vereinheitlicht ("Grau").
    const preset = q.options && q.options.find((o) => o.toLowerCase() === answer.toLowerCase());
    answer = preset || answer.charAt(0).toUpperCase() + answer.slice(1);

    if (user) {
      const key = user.username.toLowerCase();
      if (user.lastAnswerDate === date) return send(res, 409, { error: 'Du hast heute schon geantwortet.' });
      user.streak = user.lastAnswerDate === addDays(date, -1) ? user.streak + 1 : 1;
      user.bestStreak = Math.max(user.bestStreak, user.streak);
      const before = new Set(BADGES.filter((x) => x.test(user)).map((x) => x.id));
      const gained = pointsFor(user.streak);
      user.points += gained; user.totalAnswers += 1; user.lastAnswerDate = date;
      const h = hourInTz(); if (h >= 5 && h < 7) user.earlyBird = true;
      const newBadges = BADGES.filter((x) => x.test(user) && !before.has(x.id)).map((x) => ({ name: x.name, emoji: x.emoji }));
      db.answers.push({ date, qid: q.id, answer, user: key, name: user.username, city: user.city, ts: Date.now() });
      save();
      return send(res, 200, { ...todayPayload(user), reward: { points: gained, streak: user.streak, newBadges }, user: publicUser(user) });
    }

    // Gast (anonymer Modus ohne Streak)
    const name = clean(b.guestName, 20), city = clean(b.guestCity, 40);
    if (!USER_RE.test(name)) return send(res, 400, { error: 'Name: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -' });
    if (db.users[name.toLowerCase()]) return send(res, 409, { error: 'Dieser Name gehört zu einem Account. Bitte einloggen oder anderen Namen wählen.' });
    if (city.length < 2) return send(res, 400, { error: 'Bitte gib eine Stadt an.' });
    let gid = cookies.gid;
    if (gid && db.answers.some((a) => a.date === date && a.guestId === gid)) return send(res, 409, { error: 'Du hast heute schon geantwortet.' });
    if (!gid || !/^[a-f0-9]{32}$/.test(gid)) gid = crypto.randomBytes(16).toString('hex');
    res.setHeader('Set-Cookie', `gid=${gid}; HttpOnly; SameSite=Lax; Path=/; Max-Age=31536000`);
    db.answers.push({ date, qid: q.id, answer, guestId: gid, name, city, ts: Date.now() });
    save();
    return send(res, 200, todayPayload(null, gid));
  }

  // Stadt-Abfrage: wie viele haben in Stadt X dieselbe Antwort wie ich gegeben?
  if (route === 'GET /api/city') {
    const date = today();
    const answers = db.answers.filter((a) => a.date === date);
    const mine = answers.find((a) => (user && a.user === user.username.toLowerCase()) || (!user && cookies.gid && a.guestId === cookies.gid));
    if (!mine) return send(res, 403, { error: 'Beantworte zuerst die heutige Frage.' });
    const n = (s) => String(s).toLowerCase().replace(/\s+/g, ' ').trim();
    const name = clean(new URL(req.url, 'http://x').searchParams.get('name'), 40);
    if (name.length < 2) return send(res, 400, { error: 'Bitte gib eine Stadt ein.' });
    const inCity = answers.filter((a) => n(a.city) === n(name));
    const counts = {};
    for (const a of inCity) { const k = n(a.answer); if (!counts[k]) counts[k] = { answer: a.answer, count: 0 }; counts[k].count++; }
    const same = inCity.filter((a) => n(a.answer) === n(mine.answer) && a !== mine).length;
    return send(res, 200, {
      city: inCity[0] ? inCity[0].city : name, isOwnCity: n(name) === n(mine.city), myAnswer: mine.answer,
      total: inCity.length, same, top: Object.values(counts).sort((a, b) => b.count - a.count).slice(0, 3),
    });
  }

  if (route === 'GET /api/leaderboard') {
    const list = Object.values(db.users).map((u) => ({ username: u.username, city: u.city, streak: currentStreak(u), bestStreak: u.bestStreak, points: u.points, level: levelFor(u.points) }));
    return send(res, 200, {
      byStreak: [...list].filter((u) => u.streak > 0).sort((a, b) => b.streak - a.streak || b.points - a.points).slice(0, 20),
      byPoints: [...list].sort((a, b) => b.points - a.points).slice(0, 20),
    });
  }

  if (route === 'GET /api/history') {
    if (!user) return send(res, 401, { error: 'Nicht eingeloggt.' });
    const key = user.username.toLowerCase();
    const items = db.answers.filter((a) => a.user === key).slice(-60).reverse().map((a) => {
      const q = QUESTIONS.find((x) => x.id === a.qid);
      return { date: a.date, question: q ? q.text : '', emoji: q ? q.emoji : '❓', answer: a.answer };
    });
    return send(res, 200, { items });
  }

  return send(res, 404, { error: 'Nicht gefunden.' });
}

http.createServer(async (req, res) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  const pathname = new URL(req.url, 'http://x').pathname;
  if (pathname.startsWith('/api/')) {
    try { await api(req, res, `${req.method} ${pathname}`); }
    catch (e) { send(res, 400, { error: 'Ungültige Anfrage.' }); }
  } else serveStatic(req, res);
}).listen(PORT, () => console.log(`DailyMaily läuft auf http://localhost:${PORT}  (Frage heute: "${questionFor(today()).text}")`));
