<p align="center"><img src="public/logo.svg" width="96" alt="DailyMaily Logo"></p>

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

## Starten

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
| `server.js` | HTTP-Server, REST-API, Speicherung in `data/db.json` (wird beim ersten Start angelegt, nicht im Repo) |
| `questions.js` | Fragenpool – einfach Fragen ergänzen |
| `public/` | Frontend (HTML/CSS/JS, mobil optimiert), `logo.svg` |
| `start.bat` | Startskript für Windows |

## Logik

- **Eine Antwort pro Tag** pro Account bzw. pro Gast-Cookie.
- **Punkte:** 10 pro Antwort, +2 pro Streak-Tag (max. 50/Tag). Level = √(Punkte/50)+1.
- **Streak:** reißt ab, wenn man einen Tag auslässt.
- **Gäste** erscheinen im Feed, bekommen aber keine Streaks/Punkte und können keine registrierten Namen nutzen.
- Antworten und Städte werden ohne Rücksicht auf Groß-/Kleinschreibung zusammengezählt.

## API

`GET /api/me` · `POST /api/register` · `POST /api/login` · `POST /api/logout` · `GET /api/today` · `POST /api/answer` · `GET /api/city?name=…` · `GET /api/leaderboard` · `GET /api/history`

## Für den Live-Betrieb

- Hinter einen Reverse-Proxy mit HTTPS (z.B. Caddy oder nginx) stellen und dem Session-Cookie `; Secure` anhängen.
- Mit `pm2` oder systemd dauerhaft laufen lassen.
- Ab ein paar tausend aktiven Nutzern die JSON-Datei durch SQLite oder Postgres ersetzen.
- Vor dem öffentlichen Start einen Wortfilter für eigene Antworten einbauen.
