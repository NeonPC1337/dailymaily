// DailyMaily – Demo-Modus: ersetzt Server und Datenbank im Browser.
// - Die Tagesfrage kommt aus fragen.txt (Kopie von shared/fragen.txt, `npm run fragen`).
// - Antworten, Accounts und Streaks liegen nur im Browser dieses Geräts (localStorage).
// - Damit die Ergebnisse nicht leer sind, kommen Beispiel-Antworten dazu (im Feed als „Beispiel“ markiert).
// Die Antworten haben dieselbe Form wie beim Worker (worker/worker.js), app.js merkt keinen Unterschied.
'use strict';
(() => {
  const TZ = 'Europe/Vienna';
  const DB_KEY = 'dmDemoDb';

  // ---------- Fragen aus der Textdatei ----------
  function parseQuestions(text) {
    const list = [];
    for (const raw of text.split(/\r?\n/)) {
      const line = raw.trim();
      if (!line || line.startsWith('#')) continue;
      const [emoji = '❓', question = '', answers = ''] = line.split('|').map((s) => s.trim());
      if (!question) continue;
      const options = answers.split(';').map((s) => s.trim()).filter(Boolean);
      list.push({ id: 'q' + list.length, text: question, emoji, type: options.length ? 'choice' : 'text', options: options.length ? options : null });
    }
    return list.slice(0, 365);
  }
  let questionsPromise = null;
  const loadQuestions = () => (questionsPromise ||= fetch('fragen.txt', { cache: 'no-cache' })
    .then((r) => { if (!r.ok) throw new Error(); return r.text(); })
    .then(parseQuestions)
    .catch(() => { questionsPromise = null; throw httpError(500, 'Die Fragen-Datei konnte nicht geladen werden.'); }));

  // ---------- Datum & Tagesfrage ----------
  // Regel laut Koordination (12.12.2026): Liste pro Jahr mit festem Startwert (= Jahreszahl) mischen,
  // Eintrag Nr. „Tag im Jahr“ (modulo Anzahl) nehmen. Wechsel um Mitternacht Wiener Zeit.
  // Mischen: Fisher-Yates mit demselben Zufallsgenerator wie im Worker (seededRandom).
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
  const orderCache = {};
  function questionFor(date, qs) {
    const year = +date.slice(0, 4), n = qs.length;
    if (!orderCache[year + ':' + n]) {
      const order = qs.map((_, i) => i), rnd = seededRandom(year);
      for (let i = n - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
      orderCache[year + ':' + n] = order;
    }
    const dayOfYear = dayIndex(date) - dayIndex(year + '-01-01') + 1;
    return qs[orderCache[year + ':' + n][(dayOfYear - 1) % n]];
  }
  function viennaClock() {
    const p = Object.fromEntries(new Intl.DateTimeFormat('en-GB', { timeZone: TZ, hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }).formatToParts(new Date()).map((x) => [x.type, x.value]));
    return (+p.hour % 24) * 3600 + +p.minute * 60 + +p.second;
  }
  const msUntilMidnight = () => (86400 - viennaClock()) * 1000;

  // ---------- Belohnungen (wie im Worker) ----------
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
  const currentStreak = (u) => (u.lastAnswerDate === today() || u.lastAnswerDate === addDays(today(), -1) ? u.streak : 0);
  const publicUser = (u) => ({
    username: u.username, city: u.city, points: u.points, level: levelFor(u.points),
    nextLevelAt: 50 * levelFor(u.points) ** 2, streak: currentStreak(u), bestStreak: u.bestStreak,
    totalAnswers: u.totalAnswers, answeredToday: u.lastAnswerDate === today(),
    badges: BADGES.map((b) => ({ id: b.id, name: b.name, emoji: b.emoji, earned: b.test(u) })),
    createdAt: u.createdAt,
  });

  // ---------- „Datenbank“ im Browser ----------
  function loadDb() {
    try { const d = JSON.parse(localStorage.getItem(DB_KEY)); if (d && d.users) return d; } catch {}
    return { users: {}, sessions: {}, answers: [] };
  }
  function saveDb(db) {
    db.answers = db.answers.filter((a) => a.date >= addDays(today(), -400)); // alte Einträge aufräumen
    try { localStorage.setItem(DB_KEY, JSON.stringify(db)); } catch {}
  }
  const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
  const randomHex = (bytes) => hex(crypto.getRandomValues(new Uint8Array(bytes)));
  async function hashPw(pw, salt) {
    const data = new TextEncoder().encode(salt + ':' + pw);
    return hex(await crypto.subtle.digest('SHA-256', data));
  }

  // ---------- Beispiel-Antworten (fest pro Tag, wachsen über den Tag) ----------
  const CITIES = [['Wien', 30], ['Graz', 9], ['Linz', 7], ['Salzburg', 5], ['Innsbruck', 4], ['Klagenfurt', 3], ['Villach', 2], ['Wels', 2], ['St. Pölten', 2], ['Dornbirn', 1], ['Bregenz', 1], ['Eisenstadt', 1]];
  const NAMES = ['Peter87', 'lisa.k', 'MoMo', 'jakob_b', 'anna.w', 'Sonnenschein', 'max_m', 'Leni22', 'tom.h', 'kathi_s', 'Flo-W', 'sara.p', 'DonauKind', 'eva_r', 'Luki', 'nina.b', 'Ben_99', 'julia.m', 'Alpenblick', 'Hannes_G', 'marie.t', 'Kaffeeliebe', 'paul.s', 'Mia_L', 'Stefan_K', 'Vroni', 'Felix88', 'lena.h', 'Bergfex', 'Tina_S'];
  function hashStr(s) { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.codePointAt(0), 16777619); return h >>> 0; }
  function pick(list, rnd) { const sum = list.reduce((a, [, w]) => a + w, 0); let r = rnd() * sum; for (const [v, w] of list) { if ((r -= w) < 0) return v; } return list[0][0]; }
  function exampleAnswers(date, q) {
    if (!q.options) return []; // Freitext-Fragen: keine erfundenen Texte
    const rnd = seededRandom(hashStr(date + q.text));
    const weights = q.options.map((o) => [o, 0.15 + rnd() ** 2]);
    const startOfDay = Date.now() - viennaClock() * 1000;
    const list = [], n = 70 + Math.floor(rnd() * 90);
    for (let i = 0; i < n; i++) {
      const ts = startOfDay + Math.floor((0.25 + 0.75 * rnd()) * 86400000); // verteilt zwischen 6 und 24 Uhr
      list.push({ date, answer: pick(weights, rnd), user: null, guestId: null, name: NAMES[Math.floor(rnd() * NAMES.length)], city: pick(CITIES, rnd), ts, example: true });
    }
    return list.filter((a) => a.ts <= Date.now()).sort((a, b) => a.ts - b.ts);
  }

  // ---------- Antwort für die Seite bauen (wie todayPayload im Worker) ----------
  const clean = (s, max) => String(s || '').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, max);
  const norm = (s) => String(s).toLowerCase().replace(/\s+/g, ' ').trim();
  const USER_RE = /^[A-Za-z0-9_.-]{3,20}$/;
  function answersOf(db, date, q) {
    const real = db.answers.filter((a) => a.date === date);
    return [...exampleAnswers(date, q), ...real].sort((a, b) => a.ts - b.ts);
  }
  function todayPayload(answers, q, user, guestId) {
    const counts = {};
    for (const a of answers) { const k = norm(a.answer); (counts[k] ||= { answer: a.answer, count: 0 }).count++; }
    const stats = Object.values(counts).map((c) => ({ ...c, pct: Math.round((c.count / answers.length) * 100) })).sort((a, b) => b.count - a.count);
    const cities = {};
    for (const a of answers) cities[a.city] = (cities[a.city] || 0) + 1;
    const mine = answers.find((a) => !a.example && ((user && a.user === user.key) || (!user && guestId && a.guestId === guestId)));
    const same = mine ? counts[norm(mine.answer)] : null;
    let sameCity = null;
    if (mine) {
      const inCity = answers.filter((a) => norm(a.city) === norm(mine.city));
      const sameInCity = inCity.filter((a) => norm(a.answer) === norm(mine.answer)).length;
      sameCity = { city: mine.city, others: sameInCity - 1, total: sameInCity, cityTotal: inCity.length };
    }
    return {
      date: today(), demo: true, question: { text: q.text, emoji: q.emoji, type: q.type, options: q.options },
      myAnswer: mine ? mine.answer : null, sameCity,
      sameAsMe: same ? { others: same.count - 1, total: same.count, pct: Math.round((same.count / answers.length) * 100), rank: stats.findIndex((s) => norm(s.answer) === norm(mine.answer)) + 1 } : null,
      total: answers.length, stats: mine ? stats : null,
      allCities: mine ? [...new Set(answers.map((a) => a.city))].sort((a, b) => a.localeCompare(b, 'de')) : null,
      topCities: Object.entries(cities).sort((a, b) => b[1] - a[1]).slice(0, 5).map(([city, count]) => ({ city, count })),
      feed: mine ? answers.slice(-40).reverse().map((a) => ({ name: a.name, city: a.city, answer: a.answer, guest: !!a.guestId, example: !!a.example, time: a.ts })) : null,
      nextQuestionIn: msUntilMidnight(),
    };
  }

  function httpError(status, message) { const e = new Error(message); e.status = status; return e; }

  // ---------- Die „API“ ----------
  async function request(path, body, auth) {
    const [route, query = ''] = path.split('?');
    const params = new URLSearchParams(query);
    const db = loadDb();
    const qs = await loadQuestions();
    const date = today(), q = questionFor(date, qs);
    const session = auth.token && db.sessions[auth.token];
    const user = session ? db.users[session] : null;
    const gidIn = /^[a-f0-9]{32}$/.test(auth.guestId || '') ? auth.guestId : null;

    if (route === 'me' && !body) return { user: user ? publicUser(user) : null };

    if ((route === 'register' || route === 'login') && body) {
      const username = clean(body.username, 20), password = String(body.password || ''), key = username.toLowerCase();
      if (route === 'register') {
        const city = clean(body.city, 40);
        if (!USER_RE.test(username)) throw httpError(400, 'Username: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -');
        if (city.length < 2) throw httpError(400, 'Bitte gib eine Stadt an.');
        if (password.length < 6) throw httpError(400, 'Passwort muss mindestens 6 Zeichen haben.');
        if (db.users[key]) throw httpError(409, 'Dieser Username ist schon vergeben.');
        const salt = randomHex(16);
        db.users[key] = { key, username, city, salt, pw: await hashPw(password, salt), points: 0, streak: 0, bestStreak: 0, totalAnswers: 0, lastAnswerDate: null, earlyBird: false, createdAt: new Date().toISOString() };
      } else {
        const u = db.users[key];
        if (!u || (await hashPw(password, u.salt)) !== u.pw) throw httpError(401, 'Username oder Passwort falsch.');
      }
      const token = randomHex(32);
      db.sessions[token] = key;
      saveDb(db);
      return { user: publicUser(db.users[key]), token };
    }

    if (route === 'logout' && body) {
      if (auth.token) delete db.sessions[auth.token];
      saveDb(db);
      return { ok: true, token: null };
    }

    if (route === 'today' && !body) return todayPayload(answersOf(db, date, q), q, user, gidIn);

    if (route === 'answer' && body) {
      let answer = clean(body.answer, 40);
      if (!answer) throw httpError(400, 'Bitte wähle eine Antwort.');
      const preset = q.options && q.options.find((o) => o.toLowerCase() === answer.toLowerCase());
      answer = preset || answer.charAt(0).toUpperCase() + answer.slice(1);
      const entry = { date, qid: q.id, question: q.text, emoji: q.emoji, answer, ts: Date.now() };

      if (user) {
        if (user.lastAnswerDate === date) throw httpError(409, 'Du hast heute schon geantwortet.');
        const before = new Set(BADGES.filter((x) => x.test(user)).map((x) => x.id));
        user.streak = user.lastAnswerDate === addDays(date, -1) ? user.streak + 1 : 1;
        user.bestStreak = Math.max(user.bestStreak, user.streak);
        const gained = pointsFor(user.streak);
        user.points += gained; user.totalAnswers += 1; user.lastAnswerDate = date;
        const h = Math.floor(viennaClock() / 3600); if (h >= 5 && h < 7) user.earlyBird = true;
        const newBadges = BADGES.filter((x) => x.test(user) && !before.has(x.id)).map((x) => ({ name: x.name, emoji: x.emoji }));
        db.answers.push({ ...entry, user: user.key, guestId: null, name: user.username, city: user.city });
        saveDb(db);
        return { ...todayPayload(answersOf(db, date, q), q, user, null), reward: { points: gained, streak: user.streak, newBadges }, user: publicUser(user) };
      }

      const name = clean(body.guestName, 20), city = clean(body.guestCity, 40);
      if (!USER_RE.test(name)) throw httpError(400, 'Name: 3–20 Zeichen, nur Buchstaben, Zahlen, _ . -');
      if (db.users[name.toLowerCase()]) throw httpError(409, 'Dieser Name gehört zu einem Account. Bitte einloggen oder anderen Namen wählen.');
      if (city.length < 2) throw httpError(400, 'Bitte gib eine Stadt an.');
      const gid = gidIn || randomHex(16);
      if (db.answers.some((a) => a.date === date && a.guestId === gid)) throw httpError(409, 'Du hast heute schon geantwortet.');
      db.answers.push({ ...entry, user: null, guestId: gid, name, city });
      saveDb(db);
      return { ...todayPayload(answersOf(db, date, q), q, null, gid), guestId: gid };
    }

    if (route === 'city' && !body) {
      const answers = answersOf(db, date, q);
      const mine = answers.find((a) => !a.example && ((user && a.user === user.key) || (!user && gidIn && a.guestId === gidIn)));
      if (!mine) throw httpError(403, 'Beantworte zuerst die heutige Frage.');
      const name = clean(params.get('name'), 40);
      if (name.length < 2) throw httpError(400, 'Bitte gib eine Stadt ein.');
      const inCity = answers.filter((a) => norm(a.city) === norm(name));
      const counts = {};
      for (const a of inCity) { const k = norm(a.answer); (counts[k] ||= { answer: a.answer, count: 0 }).count++; }
      const same = inCity.filter((a) => norm(a.answer) === norm(mine.answer) && a !== mine).length;
      return {
        city: inCity[0] ? inCity[0].city : name, isOwnCity: norm(name) === norm(mine.city), myAnswer: mine.answer,
        total: inCity.length, same, top: Object.values(counts).sort((a, b) => b.count - a.count).slice(0, 3),
      };
    }

    if (route === 'leaderboard' && !body) {
      const list = Object.values(db.users).map((u) => ({ username: u.username, city: u.city, streak: currentStreak(u), bestStreak: u.bestStreak, points: u.points, level: levelFor(u.points) }));
      return {
        byStreak: [...list].filter((u) => u.streak > 0).sort((a, b) => b.streak - a.streak || b.points - a.points).slice(0, 20),
        byPoints: [...list].sort((a, b) => b.points - a.points).slice(0, 20),
      };
    }

    if (route === 'history' && !body) {
      if (!user) throw httpError(401, 'Nicht eingeloggt.');
      const items = db.answers.filter((a) => a.user === user.key).reverse().slice(0, 60)
        .map((a) => ({ date: a.date, question: a.question || '', emoji: a.emoji || '❓', answer: a.answer }));
      return { items };
    }

    throw httpError(404, 'Nicht gefunden.');
  }

  window.DM_DEMO = { request, parseQuestions, questionFor, loadQuestions };
})();
