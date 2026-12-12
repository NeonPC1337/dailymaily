# DailyMaily für iPhone

SwiftUI-App (ab iOS 17), ohne Fremdbibliotheken. Daten kommen ausschließlich über die API des Servers
(`worker/worker.js` bzw. `server.js`) – die Tagesfrage liefert `GET /api/today`, die App hat keine eigene Fragenliste.

## Starten (Mac mit Xcode 16 oder neuer)

```bash
brew install xcodegen      # einmalig
cd ios
xcodegen generate          # erzeugt DailyMaily.xcodeproj aus project.yml
open DailyMaily.xcodeproj
```

In Xcode das Schema **DailyMaily** und einen Simulator wählen → ▶︎.
Für ein echtes iPhone unter *Signing & Capabilities* das eigene Team eintragen (kostenloser Apple-Account reicht für eigene Geräte, TestFlight braucht den Developer-Account).

## Server-Adresse einstellen

Reihenfolge, die erste gültige gewinnt:

1. **In der App:** Profil → *Einstellungen* → Adresse eintragen → *Speichern* (z. B. `https://dailymaily.<name>.workers.dev`).
2. **Startargument** in Xcode (*Edit Scheme → Run → Arguments*): `-serverURL https://dailymaily.<name>.workers.dev`
3. **Standard für alle:** in `project.yml` bei `DMServerURL` eintragen und `xcodegen generate` ausführen.

Lokaler Server: `node server.js` am Mac starten und `http://localhost:3000` eintragen (im Simulator erreichbar).
Der Worker braucht für die App keine Änderung bei `ALLOWED_ORIGINS` – Apps schicken keinen `Origin`-Header.

## Testen

```bash
cd ios
xcodebuild test -project DailyMaily.xcodeproj -scheme DailyMaily \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro Max'
```

- **Unit-Tests** (`DailyMailyTests`): API-Client mit Beispiel-JSON, Countdown/Zeitzone Wien inkl. Zeitumstellung,
  Streak-/Punkte-Anzeige, Eingabeprüfung eigene Antwort (40 Zeichen), Ergebnistexte, ViewModel „Heute“.
- **UI-Tests** (`DailyMailyUITests`): laufen gegen einen eingebauten Test-Server (Startargument `-UITestMock`) –
  Spoilerschutz, Gast antwortet → Ergebnisse, schon geantwortet, 40-Zeichen-Grenze, Login → Profil/Rangliste,
  dunkles Theme + große Schrift. Screenshots werden an die Testergebnisse gehängt.
- **GitHub Actions** (`.github/workflows/ios.yml`): baut und testet bei jedem Push auf `ios/**` auf einem macOS-Runner
  (iPhone SE und Pro Max). Screenshots und Log unter *Actions → Lauf → Artifacts*.

Den Test-Server kann man auch selbst starten: Startargument `-UITestMock` (optional `-MockAlreadyAnswered`).
Login dort: `demo` / `geheim1`.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `DailyMaily/Core` | `Models` (API-Datentypen), `APIClient`, `Storage` (Keychain, Gast-Profil, Server-Adresse), `Rules` (Countdown Wien, Eingabeprüfung, Texte), `AppModel` (Login-Zustand) |
| `DailyMaily/Features/*` | je Tab ein ViewModel (Logik, ohne SwiftUI) und eine View |
| `DailyMaily/Design/Theme.swift` | Design-Tokens aus dem UX-Dokument, Buttons, Karten, Schriften |
| `DailyMaily/Mock` | Test-Server für UI-Tests |
| `DailyMaily/Resources` | Logo, App-Icon, Schriften (Bricolage Grotesque, Nunito Sans – OFL, selbst eingebettet) |
| `SCREENS.md` | Beschreibung aller Screens für die Android-Portierung |

Login-Token und Gast-Kennung liegen in der Keychain, Gast-Name und Stadt in den UserDefaults.
