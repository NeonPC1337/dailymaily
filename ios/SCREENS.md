# DailyMaily iOS – Screens & Logik (Vorlage für Android)

Stand: 12.12.2026 · iOS-Agent. Struktur 1:1 übernehmen: **API-Client → Modelle → ViewModel → Screen**.
Alle Regeln und Texte, die nicht UI sind, stehen in `DailyMaily/Core/Rules.swift` – bitte genau so portieren (inkl. Tests).

## API (aus `worker/worker.js`, solange `docs/api.md` fehlt)

| Aufruf | Zweck | Besonderheit |
|---|---|---|
| `GET /api/today` | Frage + (nach Antwort) Ergebnisse | Spoilerschutz: `stats`, `feed`, `allCities`, `sameAsMe`, `sameCity` = `null` vor der Antwort |
| `POST /api/answer` `{answer, guestName?, guestCity?}` | Antworten | Account: + `reward`, `user`. Gast: + `guestId` → speichern |
| `GET /api/city?name=` | Stadt-Abfrage | 403 vor der eigenen Antwort |
| `POST /api/login` / `register` | Anmelden | Antwort `{user, token}` → Token speichern |
| `POST /api/logout` | Abmelden | Antwort `token: null` → Token löschen |
| `GET /api/me`, `/api/leaderboard`, `/api/history` | Profil, Rangliste, Verlauf | |

Header bei jedem Aufruf: `Authorization: Bearer <token>` (wenn eingeloggt), `X-Guest-Id: <32 hex>` (wenn vorhanden).
Fehler kommen als `{ "error": "Text" }` – den Text direkt anzeigen. Kein `Origin`-Header → CORS egal.

## Navigation
Dunkle Leiste unten (#1F1A17): **Heute** (sun.max) · **Rangliste** (trophy) · **Profil** (person). Aktiv = Orange, inaktiv = Weiß 70 %.
Kopfzeile auf jedem Tab: Logo 36 pt, „Daily**Maily**“ (Maily in accent-text), „deine Tagesfrage“; rechts 🔥 Streak + ⭐ Punkte (Kapseln gold-soft) oder Link „Einloggen“ → Profil-Tab.

## Tab „Heute“ (`TodayViewModel`, `TodayView`)
Reihenfolge von oben:
1. **Wer bist du?** – nur Gast und noch nicht geantwortet. Felder Name + Stadt (nebeneinander, bei wenig Platz untereinander). Name-Regel: 3–20 Zeichen `A–Z a–z 0–9 _ . -` (Hinweis in Rot bei falscher Eingabe). Link „Schon einen Account? Einloggen“. Name/Stadt werden gemerkt.
2. **Fragekarte** (Orange, Radius 28, Text immer dunkel): Datum „Samstag, 12. Dezember“, Emoji 56 pt, Frage, „4 Antworten · 🕒 12:34:56“. Countdown tickt jede Sekunde; Ziel = jetzt + `nextQuestionIn`. Bei 0 → neue Frage laden, Eingaben leeren.
3. **Antworten** (nur vor der Antwort): Raster 2 Spalten (bei sehr großer Schrift 1 Spalte), Buttons ≥ 52 pt mit **Farbpunkt** bei Farbantworten (`AnswerColors`). Auswahl = gold-soft + orange Rahmen. Feld „Oder eigene Antwort eintippen…“ (bei Freitext-Fragen „Deine Antwort…“), max. 40 Zeichen (UTF-16 wie Server), Zähler rechts darunter. **Tippen wählt die Vorgabe ab, Antippen einer Vorgabe leert das Feld.** Hauptbutton „Antwort abschicken“ 56 pt (aktiv nur mit Antwort + gültigem Gast-Namen/Stadt). Hinweis „Ergebnisse siehst du erst nach deiner Antwort – kein Spoilern 🙈“.
4. **Nach der Antwort:**
   - Belohnungsleiste (Gold, nur Account): „+16 Punkte“, „🔥 4 Tage Streak – komm morgen wieder!“, neue Abzeichen; kurzes Hüpfen (aus bei „Bewegung reduzieren“). Neue Abzeichen zusätzlich als Toast.
   - **Deine Antwort**: Antwort groß, große Zahl (andere mit gleicher Antwort, 🦄 bei 0) + Untertitel, Trennlinie, Stadt-Zeile „📍 In Wien: …“. Texte: `ResultText`.
   - Gast-Hinweis „Sichere deinen Streak – dauert 10 Sekunden“ → Profil-Tab.
   - **Stadt-Abfrage**: Feld (eigene Stadt vorausgefüllt) + „Nachschauen“, darunter Vorschlags-Chips aus `allCities`. Ergebnis: große Zahl, Satz, „Top in Wien: …“.
   - **Balken**: alle Antworten, eigene orange + 👉, andere gold; wachsen beim Einblenden.
   - **Live-Feed**: „**Name** aus Stadt [Gast]  Antwort“.
5. **Aktivste Städte** (immer sichtbar, ist kein Spoiler).

Fehler beim Laden → Karte „Das hat nicht geklappt“ + „Nochmal versuchen“. Ziehen zum Aktualisieren.

## Tab „Rangliste“ (`LeaderboardViewModel`, `LeaderboardView`)
Segment „Streak | Punkte“, Liste Top 20: 🥇🥈🥉 bzw. Platz, Name, „Wien · Level 3“, rechts „🔥 12“ oder „⭐ 420“. Eigene Zeile gold-soft. Leer: „Noch keine Einträge.“

## Tab „Profil“ (`ProfileViewModel`, `ProfileView`)
- **Gast:** Karte „Einloggen“ / „Account erstellen“ (Segment), Felder Username, (Stadt), Passwort, Hinweis zu den Regeln, Hauptbutton „Einloggen“ / „Los geht’s 🔥“. Fehlertext vom Server darunter.
- **Account:** Avatar (Anfangsbuchstabe auf Orange), Name, 📍 Stadt · Level-Karte mit Fortschrittsbalken und „Noch X Punkte bis Level Y“ · Kacheln 2×2 Streak / Bester Streak / Punkte / Antworten · Abzeichen 4er-Raster (gesperrt: grau, gestrichelt) · letzte Antworten · „Ausloggen“.
- **Einstellungen** (aufklappbar, immer): aktive Server-Adresse, Feld für eigene Adresse, „Speichern“.

## Bewusste Abweichungen vom UX-Design (Version 1)
- Rangliste nur Streak/Punkte statt Woche/Stadt/Gesamt – die API kennt (noch) keine Wochen-/Stadt-Rangliste.
- Kein „Tipp die Mehrheit“, kein Melden-Knopf, kein Teilen, keine Freeze-Kachel – Sprint 1/2, Server fehlt noch.
- Große Zahlen in dunklerem Gold (#A15C00) auf hellem Grund, weil #FFB03D auf Weiß den Kontrast nicht schafft. Im dunklen Theme #FFB03D.
- Dunkles Theme: bg #0F1115, surface #181B22, ink #F4EEE8, muted #A89C92, line #2A2E37 (aus dem bisherigen Web-Look abgeleitet).

## Barrierefreiheit
Touch-Ziele ≥ 44 pt, Hauptbutton 56 pt, Schriften skalieren mit Dynamic Type, Balken/Feed/Ranglisten-Zeilen haben zusammengefasste VoiceOver-Texte, Countdown wird als „nächste Frage in …“ vorgelesen, Animationen aus bei „Bewegung reduzieren“.
