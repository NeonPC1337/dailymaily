<p align="center"><img src="docs/logo.svg" width="96" alt="DailyMaily Logo"></p>

# DailyMaily – deine Tagesfrage

Jeden Tag eine zufällige Frage für alle, z.B. „Welche Farbe hat deine Hose heute?“. Man klickt eine vorgegebene Antwort an oder tippt eine eigene ein und sieht danach, wie viele andere – auch in der eigenen oder einer beliebigen Stadt – dasselbe geantwortet haben.

## Funktionen

- **Tagesfrage:** gleich für alle, Wechsel um Mitternacht (Europe/Vienna). 25 Fragen im Pool, keine Wiederholung, bevor alle dran waren.
- **Antworten:** Vorgabe anklicken oder eigene Antwort eintippen (max. 40 Zeichen). Abgetippte Vorgaben („grau“) werden als Vorgabe („Grau“) gezählt.
- **Gast oder Account:** Gäste antworten mit Name + Stadt. Ein Account (Username, Stadt, Passwort – keine E-Mail) bringt Streaks, Punkte, Levels und Abzeichen.
- **Ergebnisse** (erst nach der eigenen Antwort sichtbar):
  - wie viele dasselbe geantwortet haben, mit Anteil in % und Rang,
  - wie viele in der **eigenen Stadt** dasselbe geantwortet haben,
  - **Stadt-Abfrage** für jede beliebige Stadt (gleiche Antworten, Gesamtzahl, Top 3),
  - Balken-Statistik, Live-Feed, aktivste Städte.
- **Rangliste** nach Streak oder Punkten, **Profil** mit Abzeichen und Verlauf.

## Demo-Modus (derzeit aktiv)

Solange kein Server läuft, arbeitet die Seite im **Demo-Modus** (`docs/config.js` → `demo: true`):

- Die Tagesfrage kommt aus der Textdatei [`shared/fragen.txt`](shared/fragen.txt) statt aus der Datenbank.
  Format: `Emoji | Frage | Antwort1; Antwort2; …` (Antwortfeld leer = Freitext), höchstens 365 Fragen.
  Nach jeder Änderung `npm run fragen` ausführen: prüft die Datei und kopiert sie nach `docs/fragen.txt`.
- Auswahl: Die Liste wird pro Jahr fest gemischt (Startwert = Jahreszahl), Frage Nr. = Tag im Jahr.
  Alle sehen dieselbe Frage, Wechsel um Mitternacht (Wiener Zeit).
- Antworten, Accounts und Streaks bleiben nur im Browser des Geräts (`docs/demo.js`).
  Andere Antworten sind Beispiele (im Feed als „Beispiel“ markiert), ein Hinweis oben auf der Seite sagt das.
- Ausschalten: `demo: false` in `docs/config.js`. Zum Testen ohne Änderung: `?demo=1` bzw. `?demo=0` an die Adresse hängen.

## Live auf GitHub Pages

Die Seite selbst (Ordner `docs/`) liegt auf GitHub Pages. Gespeichert werden die Antworten von einem kleinen,
kostenlosen **Cloudflare Worker** mit einer **D1-Datenbank** (`worker/worker.js`), weil GitHub Pages nur Dateien
ausliefern, aber nichts speichern kann.

### 1. Seite auf GitHub Pages schalten

1. Im Repository: **Settings → Pages → Build and deployment**.
2. Source: **Deploy from a branch**, Branch: **main**, Ordner: **/docs** → **Save**.
3. Nach ca. einer Minute ist die Seite unter `https://neonpc1337.github.io/dailymaily/` erreichbar.
   Bis Schritt 2 erledigt ist, zeigt sie „Der Server ist noch nicht eingerichtet“.

### 2. Datenbank anlegen (Cloudflare, kostenlos)

1. Auf <https://dash.cloudflare.com> einloggen (dasselbe Konto wie für Bim Live Wien geht).
2. **Storage & Databases → D1 SQL Database → Create**, Name `dailymaily` → **Create**.
   Tabellen musst du keine anlegen, das macht der Worker beim ersten Aufruf selbst.

### 3. Worker anlegen

1. **Workers & Pages → Create → Create Worker** (Vorlage „Hello World“), Name `dailymaily`, **Deploy**.
2. **Edit code**, den gesamten Inhalt von [`worker/worker.js`](worker/worker.js) hineinkopieren, **Deploy**.
3. Im Worker unter **Settings → Bindings → Add → D1 database**: Variable name **`DB`**,
   Datenbank `dailymaily` → **Deploy/Save**.
4. Die Adresse des Workers kopieren, z. B. `https://dailymaily.<dein-name>.workers.dev`.
   Test: die Adresse im Browser öffnen, es sollte `{"ok":true,"name":"DailyMaily","db":true}` erscheinen.

### 4. Seite mit dem Worker verbinden

In [`docs/config.js`](docs/config.js) bei `apiUrl` die Worker-Adresse eintragen und committen:

```js
window.DM_CONFIG = { apiUrl: 'https://dailymaily.<dein-name>.workers.dev' };
```

Fertig: `https://neonpc1337.github.io/dailymaily/` ist live, alle Besucher teilen dieselben Antworten und dieselbe Rangliste.

Welche Seiten den Worker benutzen dürfen, steht oben im Worker in `ALLOWED_ORIGINS`
(eingetragen: `https://neonpc1337.github.io` und `localhost`). Bei einer eigenen Domain dort ergänzen.

**Fragen ändern:** `questions.js` bearbeiten, dann `npm run sync-worker` ausführen (kopiert die Fragen in
`worker/worker.js`) und den Worker-Code in Cloudflare neu einfügen.

**Kosten:** Das Gratiskontingent von Cloudflare (100.000 Worker-Aufrufe und 100.000 Datenbank-Schreibvorgänge pro Tag)
reicht für einige tausend aktive Nutzer.

## Lokal starten

Benötigt nur **Node.js 18+**, keine Pakete.

**Windows:** Doppelklick auf `start.bat` – der Server startet und der Browser öffnet http://localhost:3000.

**Manuell:**

```bash
node server.js
# -> http://localhost:3000
```

Optional: `PORT=8080 node server.js`, Zeitzone mit `TZ_APP=Europe/Berlin` (Standard: Europe/Vienna).

## Aufbau

| Datei | Inhalt |
|---|---|
| `server.js` | Lokaler HTTP-Server, REST-API, Speicherung in `data/db.json` (wird beim ersten Start angelegt, nicht im Repo) |
| `worker/worker.js` | Dieselbe API als Cloudflare Worker mit D1-Datenbank, für den Live-Betrieb mit GitHub Pages |
| `questions.js` | Fragenpool – einfach Fragen ergänzen (danach `npm run sync-worker`) |
| `docs/` | Frontend (HTML/CSS/JS, mobil optimiert), `config.js` (Server-Adresse) – wird von GitHub Pages ausgeliefert |
| `docs/tokens.css`, `docs/icons/`, `docs/logo.svg` | **Automatisch erzeugt** aus `shared/design-tokens.json` und `brand/` mit `npm run design` – nicht von Hand ändern |
| `docs/fonts/` | Bricolage Grotesque + Nunito Sans (variabel, Latin, SIL OFL 1.1 – Lizenzen liegen daneben) |
| `shared/fragen.txt` | Tagesfragen als Textdatei (Quelle). `npm run fragen` prüft und kopiert nach `docs/fragen.txt` |
| `docs/demo.js` | Demo-Modus: ersetzt Server und Datenbank im Browser |
| `tools/tokens-to-css.js` | Erzeugt `docs/tokens.css` und kopiert Logo/Icons. Nach jeder Änderung an den Tokens oder am Logo ausführen |
| `start.bat` | Startskript für Windows |

## Logik

- **Eine Antwort pro Tag** pro Account bzw. pro Gast (Kennung im Browser gespeichert).
- **Punkte:** 10 pro Antwort, +2 pro Streak-Tag (max. 50/Tag). Level = √(Punkte/50)+1.
- **Streak:** reißt ab, wenn man einen Tag auslässt.
- **Gäste** erscheinen im Feed, bekommen aber keine Streaks/Punkte und können keine registrierten Namen nutzen.
- Antworten und Städte werden ohne Rücksicht auf Groß-/Kleinschreibung zusammengezählt.

## API

`GET /api/me` · `POST /api/register` · `POST /api/login` · `POST /api/logout` · `GET /api/today` · `POST /api/answer` · `GET /api/city?name=…` · `GET /api/leaderboard` · `GET /api/history`

## Hinweise

- Live geht es am einfachsten über GitHub Pages + Cloudflare Worker (siehe oben). Wer `server.js` stattdessen auf
  einem eigenen Server betreibt: hinter einen Reverse-Proxy mit HTTPS (z.B. Caddy oder nginx) stellen und mit `pm2`
  oder systemd dauerhaft laufen lassen.
- Vor dem öffentlichen Start einen Wortfilter für eigene Antworten einbauen.
