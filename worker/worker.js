// DailyMaily – Server als Cloudflare Worker (kostenlos), Speicherung in Cloudflare D1.
// Gleiche API wie server.js, damit die Seite auf GitHub Pages laufen kann.
// Einrichtung: siehe README, Abschnitt "Live auf GitHub Pages".
//
// Benötigt eine D1-Datenbank mit dem Binding-Namen DB. Die Tabellen legt der Worker selbst an.

// Seiten, die diesen Worker benutzen dürfen (ohne / am Ende).
const ALLOWED_ORIGINS = [
  'https://neonpc1337.github.io',
  'http://localhost:3000',
  'http://localhost:8000',
];

const TZ = 'Europe/Vienna';
const SESSION_DAYS = 60;

// QUESTIONS-START (automatisch aus questions.js erzeugt: `npm run sync-worker`)
const QUESTIONS = [ { "id": "hose", "text": "Welche Farbe hat deine Hose heute?", "emoji": "👖", "type": "choice", "options": [ "Schwarz", "Weiß", "Grau", "Blau", "Rot", "Grün", "Gelb", "Braun", "Beige", "Bunt/gemustert", "Keine Hose 👀" ] }, { "id": "shirt", "text": "Welche Farbe hat dein Oberteil heute?", "emoji": "👕", "type": "choice", "options": [ "Schwarz", "Weiß", "Grau", "Blau", "Rot", "Grün", "Gelb", "Braun", "Beige", "Bunt/gemustert" ] }, { "id": "socken", "text": "Welche Farbe haben deine Socken heute?", "emoji": "🧦", "type": "choice", "options": [ "Schwarz", "Weiß", "Grau", "Blau", "Rot", "Grün", "Gelb", "Braun", "Beige", "Bunt/gemustert", "Keine Socken" ] }, { "id": "schuhe", "text": "Was hast du heute an den Füßen?", "emoji": "👟", "type": "choice", "options": [ "Sneaker", "Stiefel", "Hausschuhe", "Barfuß", "Business-Schuhe", "Sandalen", "Sportschuhe" ] }, { "id": "kopf", "text": "Was trägst du heute auf dem Kopf?", "emoji": "🧢", "type": "choice", "options": [ "Nichts", "Kappe", "Haube/Mütze", "Kapuze", "Kopfhörer", "Hut" ] }, { "id": "jacke", "text": "Welche Jacke hattest du heute an?", "emoji": "🧥", "type": "choice", "options": [ "Keine", "Winterjacke", "Hoodie", "Lederjacke", "Regenjacke", "Sakko/Blazer", "Fleece" ] }, { "id": "fruehstueck", "text": "Was gab es heute zum Frühstück?", "emoji": "🥐", "type": "choice", "options": [ "Nichts", "Nur Kaffee", "Gebäck/Semmel", "Müsli", "Eier", "Obst", "Süßes", "Etwas Warmes" ] }, { "id": "getraenk", "text": "Was war dein erstes Getränk heute?", "emoji": "☕", "type": "choice", "options": [ "Kaffee", "Tee", "Wasser", "Energy Drink", "Saft", "Milch/Kakao", "Cola/Limo" ] }, { "id": "laune", "text": "Wie ist deine Laune heute?", "emoji": "😄", "type": "choice", "options": [ "Top 🔥", "Gut 🙂", "Geht so 😐", "Müde 😴", "Gestresst 😤", "Mies 🌧️" ] }, { "id": "schlaf", "text": "Wie viele Stunden hast du letzte Nacht geschlafen?", "emoji": "🛏️", "type": "choice", "options": [ "Unter 5", "5–6", "6–7", "7–8", "8–9", "Über 9" ] }, { "id": "wetter", "text": "Wie ist das Wetter gerade bei dir?", "emoji": "🌤️", "type": "choice", "options": [ "Sonnig", "Bewölkt", "Regen", "Schnee", "Nebel", "Windig", "Gewitter" ] }, { "id": "weg", "text": "Wie bist du heute hauptsächlich unterwegs gewesen?", "emoji": "🚲", "type": "choice", "options": [ "Zu Fuß", "Rad/Scooter", "Öffis", "Auto", "Gar nicht – daheim", "Motorrad" ] }, { "id": "musik", "text": "Welche Musik lief heute bei dir?", "emoji": "🎧", "type": "choice", "options": [ "Techno/House", "Hip-Hop/Rap", "Pop", "Rock/Metal", "Austropop/Schlager", "Klassik/Jazz", "Keine" ] }, { "id": "handy", "text": "Wie viel Akku hat dein Handy gerade?", "emoji": "🔋", "type": "choice", "options": [ "Unter 10 %", "10–30 %", "30–60 %", "60–90 %", "Über 90 %", "Hängt am Ladekabel" ] }, { "id": "mittag", "text": "Was gab/gibt es heute zu Mittag?", "emoji": "🍝", "type": "choice", "options": [ "Pasta", "Pizza", "Schnitzel/Fleisch", "Salat", "Asiatisch", "Döner/Kebab", "Burger", "Nix" ] }, { "id": "brille", "text": "Brille, Kontaktlinsen oder nichts?", "emoji": "👓", "type": "choice", "options": [ "Brille", "Kontaktlinsen", "Sonnenbrille", "Nichts" ] }, { "id": "farbe_lieb", "text": "Welche Farbe dominiert dein heutiges Outfit?", "emoji": "🎨", "type": "choice", "options": [ "Schwarz", "Weiß", "Grau", "Blau", "Rot", "Grün", "Gelb", "Braun", "Beige", "Bunt/gemustert" ] }, { "id": "sport", "text": "Hast du heute Sport gemacht?", "emoji": "🏋️", "type": "choice", "options": [ "Ja, Gym", "Ja, Laufen", "Ja, anderes", "Nur Spaziergang", "Nein", "Kommt noch" ] }, { "id": "aufstehen", "text": "Wann bist du heute aufgestanden?", "emoji": "⏰", "type": "choice", "options": [ "Vor 6", "6–7", "7–8", "8–9", "9–11", "Nach 11" ] }, { "id": "serie", "text": "Welche Serie oder welches Video schaust du gerade?", "emoji": "📺", "type": "text" }, { "id": "emoji_tag", "text": "Beschreib deinen Tag mit einem Wort.", "emoji": "💬", "type": "text" }, { "id": "snack", "text": "Was war dein letzter Snack?", "emoji": "🍫", "type": "text" }, { "id": "tasche", "text": "Was hast du heute dabei?", "emoji": "🎒", "type": "choice", "options": [ "Rucksack", "Umhängetasche", "Nur Hosentaschen", "Sporttasche", "Laptoptasche", "Nichts – daheim" ] }, { "id": "schmuck", "text": "Trägst du heute Uhr oder Schmuck?", "emoji": "⌚", "type": "choice", "options": [ "Smartwatch", "Normale Uhr", "Schmuck", "Uhr und Schmuck", "Nichts" ] }, { "id": "haare", "text": "Wie sitzen deine Haare heute?", "emoji": "💇", "type": "choice", "options": [ "Perfekt", "Okay", "Chaos", "Versteckt unter Mütze", "Keine Haare 😎" ] } ];
// QUESTIONS-END

// ---------- Datum & Tagesfrage (identisch zu server.js) ----------
const dateFmt = new Intl.DateTimeFormat('en-CA', { timeZone: TZ, year: 'numeric', month: '2-digit', day: '2-digit' });
const today = () => dateFmt.format(new Date());
const dayIndex = (d) => Math.floor(Date.parse(d + 'T00:00:00Z') / 86400000);
const addDays = (d, n) => new Date((dayIndex(d) + n) * 86400000).toISOString().slice(0, 10);
function seededRandom(seed) {
  return () => {
    seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function questionFor(date) {
  const idx = dayIndex(date), n = QUESTIONS.length;
  const order = QUESTIONS.map((_, i) => i);
  const rnd = seededRandom(Math.floor(idx / n) * 7919 + 13);
  for (let i = n - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
  return QUESTIONS[order[idx % n]];
}
function msUntilMidnight() {
  const p = Object.fromEntries(new Intl.DateTimeFormat('en-GB', { timeZone: TZ, hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }).formatToParts(new Date()).map((x) => [x.type, x.value]));
  return (86400 - ((+p.hour % 24) * 3600 + +p.minute * 60 + +p.second)) * 1000;
}
const hourInTz = () => +new Intl.DateTimeFormat('en-GB', { timeZone: TZ, hour: '2-digit', hour12: false }).format(new Date()) % 24;

// ---------- Belohnungen (identisch zu server.js) ----------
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
const pointsFor = (streak) => 10 + Math.min(streak - 1, 20) * 2;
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

// ---------- Datenbank ----------
const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS users (key TEXT PRIMARY KEY, username TEXT NOT NULL, city TEXT NOT NULL, pw TEXT NOT NULL,
    points INTEGER NOT NULL DEFAULT 0, streak INTEGER NOT NULL DEFAULT 0, best_streak INTEGER NOT NULL DEFAULT 0,
    total_answers INTEGER NOT NULL DEFAULT 0, last_answer_date TEXT, early_bird INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS sessions (token TEXT PRIMARY KEY, user_key TEXT NOT NULL, expires INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS answers (id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, qid TEXT NOT NULL, answer TEXT NOT NULL,
    user_key TEXT, guest_id TEXT, name TEXT NOT NULL, city TEXT NOT NULL, ts INTEGER NOT NULL)`,
  'CREATE INDEX IF NOT EXISTS answers_date ON answers(date)',
  'CREATE INDEX IF NOT EXISTS answers_user ON answers(user_key)',
  'CREATE UNIQUE INDEX IF NOT EXISTS answers_once_user ON answers(date, user_key) WHERE user_key IS NOT NULL',
  'CREATE UNIQUE INDEX IF NOT EXISTS answers_once_guest ON answers(date, guest_id) WHERE guest_id IS NOT NULL',
];
let schemaReady = null;
function ensureSchema(db) {
  if (!schemaReady) schemaReady = db.batch(SCHEMA.map((s) => db.prepare(s))).catch((e) => { schemaReady = null; throw e; });
  return schemaReady;
}
const rowToUser = (r) => r && ({
  key: r.key, username: r.username, city: r.city, pw: r.pw, points: r.points, streak: r.streak, bestStreak: r.best_streak,
  totalAnswers: r.total_answers, lastAnswerDate: r.last_answer_date, earlyBird: !!r.early_bird, createdAt: r.created_at,
});
const rowToAnswer = (r) => ({ date: r.date, qid: r.qid, answer: r.answer, user: r.user_key, guestId: r.guest_id, name: r.name, city: r.city, ts: r.ts });

// ---------- Passwörter & Tokens ----------
const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
const randomHex = (bytes) => hex(crypto.getRandomValues(new Uint8Array(bytes)));
async function pbkdf2(pw, salt) {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(pw), 'PBKDF2', false, ['deriveBits']);
  return hex(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: new TextEncoder().encode(salt), iterations: 100000 }, key, 256));
}
async function hashPassword(pw) { const salt = randomHex(16); return `pbkdf2$${salt}$${await pbkdf2(pw, salt)}`; }
async function checkPassword(pw, stored) {
  const [, salt, hash] = String(stored).split('$');
  if (!salt || !hash) return false;
  const test = await pbkdf2(pw, salt);
  let diff = test.length ^ hash.length;
  for (let i = 0; i < Math.min(test.length, hash.length); i++) diff |= test.charCodeAt(i) ^ hash.charCodeAt(i);
  return diff === 0;
}

// ---------- Rate-Limit für Login/Registrierung (pro Worker-Instanz) ----------
const hits = new Map();
function limited(ip, max = 20, windowMs = 10 * 60 * 1000) {
  const now = Date.now();
  const arr = (hits.get(ip) || []).filter((t) => now - t < windowMs);
  arr.push(now); hits.set(ip, arr);
  if (hits.size > 5000) hits.clear();
  return arr.length > max;
}

// ---------- Validierung ----------
const USER_RE = /^[A-Za-z0-9_.-]{3,20}$/;
const clean = (s, max) => String(s || '').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, max);
const norm = (s) => String(s).toLowerCase().replace(/\s+/g, ' ').trim();

// ---------- API ----------
function todayPayload(answers, user, guestId) {
  const date = today(), q = questionFor(date);
  const counts = {};
  for (const a of answers) { const k = norm(a.answer); (counts[k] ||= { answer: a.answer, count: 0 }).count++; }
  const stats = Object.values(counts).map((c) => ({ ...c, pct: Math.round((c.count / answers.length) * 100) })).sort((a, b) => b.count - a.count);
  const cities = {};
  for (const a of answers) cities[a.city] = (cities[a.city] || 0) + 1;
  const mine = answers.find((a) => (user && a.user === user.key) || (!user && guestId && a.guestId === guestId));
  const same = mine ? counts[norm(mine.answer)] : null;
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
    total: answers.length, stats: mine ? stats : null,
    allCities: mine ? [...new Set(answers.map((a) => a.city))].sort((a, b) => a.localeCompare(b, 'de')) : null,
    topCities: Object.entries(cities).sort((a, b) => b[1] - a[1]).slice(0, 5).map(([city, count]) => ({ city, count })),
    feed: mine ? answers.slice(-40).reverse().map((a) => ({ name: a.name, city: a.city, answer: a.answer, guest: !!a.guestId, time: a.ts })) : null,
    nextQuestionIn: msUntilMidnight(),
  };
}
async function answersOf(db, date) {
  const { results } = await db.prepare('SELECT * FROM answers WHERE date = ? ORDER BY id').bind(date).all();
  return results.map(rowToAnswer);
}
const getUser = async (db, key) => rowToUser(await db.prepare('SELECT * FROM users WHERE key = ?').bind(key).first());

async function api(request, db, route, url) {
  const ip = request.headers.get('CF-Connecting-IP') || 'x';
  const tokMatch = /^Bearer ([a-f0-9]{64})$/.exec(request.headers.get('Authorization') || '');
  const token = tokMatch ? tokMatch[1] : null;
  const gidHeader = request.headers.get('X-Guest-Id') || '';
  const gidIn = /^[a-f0-9]{32}$/.test(gidHeader) ? gidHeader : null;
  let user = null;
  if (token) {
    const s = await db.prepare('SELECT user_key, expires FROM sessions WHERE token = ?').bind(token).first();
    if (s && s.expires > Date.now()) user = await getUser(db, s.user_key);
  }
  const body = async () => {
    const text = await request.text();
    if (text.length > 10000) throw new Error('too big');
    return text ? JSON.parse(text) : {};
  };

  if (route === 'GET /api/me') return [200, { user: user ? publicUser(user) : null }];

  if (route === 'POST /api/register' || route === 'POST /api/login') {
    if (limited(ip)) return [429, { error: 'Zu viele Versuche. Bitte später nochmal.' }];
    const b = await body();
    const username = clean(b.username, 20), password = String(b.password || '');
    const key = username.toLowerCase();
    if (route === 'POST /api/register') {
      const city = clean(b.city, 40);
      if (!USER_RE.test(username)) return [400, { error: 'Username: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -' }];
      if (city.length < 2) return [400, { error: 'Bitte gib eine Stadt an.' }];
      if (password.length < 6) return [400, { error: 'Passwort muss mindestens 6 Zeichen haben.' }];
      const r = await db.prepare('INSERT OR IGNORE INTO users (key, username, city, pw, created_at) VALUES (?, ?, ?, ?, ?)')
        .bind(key, username, city, await hashPassword(password), new Date().toISOString()).run();
      if (!r.meta.changes) return [409, { error: 'Dieser Username ist schon vergeben.' }];
    } else {
      const u = await getUser(db, key);
      if (!u || !(await checkPassword(password, u.pw))) return [401, { error: 'Username oder Passwort falsch.' }];
    }
    const newToken = randomHex(32);
    await db.batch([
      db.prepare('DELETE FROM sessions WHERE expires < ?').bind(Date.now()),
      db.prepare('INSERT INTO sessions (token, user_key, expires) VALUES (?, ?, ?)').bind(newToken, key, Date.now() + SESSION_DAYS * 86400000),
    ]);
    return [200, { user: publicUser(await getUser(db, key)), token: newToken }];
  }

  if (route === 'POST /api/logout') {
    if (token) await db.prepare('DELETE FROM sessions WHERE token = ?').bind(token).run();
    return [200, { ok: true, token: null }];
  }

  if (route === 'GET /api/today') return [200, todayPayload(await answersOf(db, today()), user, gidIn)];

  if (route === 'POST /api/answer') {
    const b = await body();
    const date = today(), q = questionFor(date);
    let answer = clean(b.answer, 40);
    if (!answer) return [400, { error: 'Bitte wähle eine Antwort.' }];
    const preset = q.options && q.options.find((o) => o.toLowerCase() === answer.toLowerCase());
    answer = preset || answer.charAt(0).toUpperCase() + answer.slice(1);

    if (user) {
      if (user.lastAnswerDate === date) return [409, { error: 'Du hast heute schon geantwortet.' }];
      const before = new Set(BADGES.filter((x) => x.test(user)).map((x) => x.id));
      const prevDate = user.lastAnswerDate;
      user.streak = prevDate === addDays(date, -1) ? user.streak + 1 : 1;
      user.bestStreak = Math.max(user.bestStreak, user.streak);
      const gained = pointsFor(user.streak);
      user.points += gained; user.totalAnswers += 1; user.lastAnswerDate = date;
      const h = hourInTz(); if (h >= 5 && h < 7) user.earlyBird = true;
      const newBadges = BADGES.filter((x) => x.test(user) && !before.has(x.id)).map((x) => ({ name: x.name, emoji: x.emoji }));
      // Erst die Antwort eintragen: der eindeutige Index verhindert eine zweite Antwort am selben Tag.
      const ins = await db.prepare('INSERT OR IGNORE INTO answers (date, qid, answer, user_key, name, city, ts) VALUES (?, ?, ?, ?, ?, ?, ?)')
        .bind(date, q.id, answer, user.key, user.username, user.city, Date.now()).run();
      if (!ins.meta.changes) return [409, { error: 'Du hast heute schon geantwortet.' }];
      await db.prepare('UPDATE users SET points = ?, streak = ?, best_streak = ?, total_answers = ?, last_answer_date = ?, early_bird = ? WHERE key = ?')
        .bind(user.points, user.streak, user.bestStreak, user.totalAnswers, date, user.earlyBird ? 1 : 0, user.key).run();
      return [200, { ...todayPayload(await answersOf(db, date), user), reward: { points: gained, streak: user.streak, newBadges }, user: publicUser(user) }];
    }

    const name = clean(b.guestName, 20), city = clean(b.guestCity, 40);
    if (!USER_RE.test(name)) return [400, { error: 'Name: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -' }];
    if (await db.prepare('SELECT 1 FROM users WHERE key = ?').bind(name.toLowerCase()).first()) return [409, { error: 'Dieser Name gehört zu einem Account. Bitte einloggen oder anderen Namen wählen.' }];
    if (city.length < 2) return [400, { error: 'Bitte gib eine Stadt an.' }];
    const gid = gidIn || randomHex(16);
    const ins = await db.prepare('INSERT OR IGNORE INTO answers (date, qid, answer, guest_id, name, city, ts) VALUES (?, ?, ?, ?, ?, ?, ?)')
      .bind(date, q.id, answer, gid, name, city, Date.now()).run();
    if (!ins.meta.changes) return [409, { error: 'Du hast heute schon geantwortet.' }];
    return [200, { ...todayPayload(await answersOf(db, date), null, gid), guestId: gid }];
  }

  if (route === 'GET /api/city') {
    const answers = await answersOf(db, today());
    const mine = answers.find((a) => (user && a.user === user.key) || (!user && gidIn && a.guestId === gidIn));
    if (!mine) return [403, { error: 'Beantworte zuerst die heutige Frage.' }];
    const name = clean(url.searchParams.get('name'), 40);
    if (name.length < 2) return [400, { error: 'Bitte gib eine Stadt ein.' }];
    const inCity = answers.filter((a) => norm(a.city) === norm(name));
    const counts = {};
    for (const a of inCity) { const k = norm(a.answer); (counts[k] ||= { answer: a.answer, count: 0 }).count++; }
    const same = inCity.filter((a) => norm(a.answer) === norm(mine.answer) && a !== mine).length;
    return [200, {
      city: inCity[0] ? inCity[0].city : name, isOwnCity: norm(name) === norm(mine.city), myAnswer: mine.answer,
      total: inCity.length, same, top: Object.values(counts).sort((a, b) => b.count - a.count).slice(0, 3),
    }];
  }

  if (route === 'GET /api/leaderboard') {
    const { results } = await db.prepare('SELECT * FROM users').all();
    const list = results.map(rowToUser).map((u) => ({ username: u.username, city: u.city, streak: currentStreak(u), bestStreak: u.bestStreak, points: u.points, level: levelFor(u.points) }));
    return [200, {
      byStreak: [...list].filter((u) => u.streak > 0).sort((a, b) => b.streak - a.streak || b.points - a.points).slice(0, 20),
      byPoints: [...list].sort((a, b) => b.points - a.points).slice(0, 20),
    }];
  }

  if (route === 'GET /api/history') {
    if (!user) return [401, { error: 'Nicht eingeloggt.' }];
    const { results } = await db.prepare('SELECT * FROM answers WHERE user_key = ? ORDER BY id DESC LIMIT 60').bind(user.key).all();
    return [200, { items: results.map((a) => {
      const q = QUESTIONS.find((x) => x.id === a.qid);
      return { date: a.date, question: q ? q.text : '', emoji: q ? q.emoji : '❓', answer: a.answer };
    }) }];
  }

  return [404, { error: 'Nicht gefunden.' }];
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const origin = request.headers.get('Origin');
    const cors = {
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Guest-Id',
      'Access-Control-Max-Age': '86400',
      Vary: 'Origin',
    };
    if (origin && ALLOWED_ORIGINS.includes(origin)) cors['Access-Control-Allow-Origin'] = origin;
    const json = (status, obj) => new Response(JSON.stringify(obj), {
      status, headers: { ...cors, 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' },
    });

    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (origin && !cors['Access-Control-Allow-Origin']) return json(403, { error: 'Diese Seite darf den Server nicht benutzen (ALLOWED_ORIGINS im Worker).' });
    if (url.pathname === '/' || url.pathname === '') return json(200, { ok: true, name: 'DailyMaily', db: !!env.DB });
    if (!url.pathname.startsWith('/api/')) return json(404, { error: 'Nicht gefunden.' });
    if (!env.DB) return json(500, { error: 'Datenbank fehlt: im Worker unter Bindings eine D1-Datenbank mit dem Namen DB verbinden.' });

    try {
      await ensureSchema(env.DB);
      const [status, obj] = await api(request, env.DB, `${request.method} ${url.pathname}`, url);
      return json(status, obj);
    } catch (e) {
      console.error(e);
      return json(e instanceof SyntaxError || e.message === 'too big' ? 400 : 500, { error: 'Ungültige Anfrage.' });
    }
  },
};
