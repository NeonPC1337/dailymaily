# DailyMaily für Android

Kotlin + Jetpack Compose (Material 3 mit den DailyMaily-Farben), minSdk 26 (Android 8), targetSdk 35.
Die App spricht nur mit der DailyMaily-API (`worker/worker.js` bzw. `server.js`) – die Tagesfrage kommt von `GET /api/today`, es gibt keine eigene Fragenliste.

## APK herunterladen (ohne eigenen Build)

Bei jedem Push baut GitHub Actions die App und führt alle Tests aus (Workflow **Android**).
Repository → **Actions** → letzter Lauf von „Android“ → unten bei **Artifacts** `dailymaily-debug-apk` herunterladen und entpacken.

## APK installieren

1. APK aufs Handy kopieren (oder dort herunterladen) und antippen.
2. Android fragt einmalig, ob die App (z. B. „Dateien“ oder der Browser) unbekannte Apps installieren darf → erlauben.
3. Alternativ per Kabel: `adb install dailymaily-debug.apk`

Die Debug-APK heißt auf dem Gerät „DailyMaily“ und hat die Kennung `at.dailymaily.app.debug`, sie kann also neben einer späteren Release-Version installiert sein.

## Server-Adresse einstellen

- **In der App:** Tab **Profil → Server**, Adresse des Workers eintragen (z. B. `https://dailymaily.<name>.workers.dev`) → Speichern.
- **Fest in die APK einbauen:** beim Bauen `-PapiUrl=https://…` angeben, oder in GitHub unter
  Settings → Secrets and variables → Actions → **Variables** eine Variable `DM_API_URL` anlegen – dann bauen alle Actions-Läufe sie ein.
- Lokaler Server (`node server.js`) im Android-Emulator: `http://10.0.2.2:3000`. Für echte Geräte braucht es HTTPS (Android blockiert unverschlüsseltes HTTP).

## Selbst bauen

Benötigt JDK 17 und das Android SDK (am einfachsten über Android Studio).

```bash
cd android
./gradlew testDebugUnitTest     # Unit- und UI-Tests (Robolectric, kein Emulator nötig)
./gradlew assembleDebug         # → app/build/outputs/apk/debug/app-debug.apk
./gradlew installDebug          # direkt auf ein angeschlossenes Gerät
```

## Release-APK (signiert)

Der Signaturschlüssel kommt **nie** ins Repo. Einmalig anlegen:

```bash
keytool -genkeypair -v -keystore release.jks -alias dailymaily -keyalg RSA -keysize 4096 -validity 10000
base64 -w0 release.jks   # Ausgabe kopieren
```

In GitHub unter Settings → Secrets and variables → Actions → **Secrets** anlegen:
`DM_KEYSTORE_BASE64` (die base64-Ausgabe), `DM_KEYSTORE_PASSWORD`, `DM_KEY_ALIAS` (`dailymaily`), `DM_KEY_PASSWORD`.
Danach baut jeder Actions-Lauf zusätzlich `dailymaily-release-apk`. `release.jks` sicher aufbewahren – ohne ihn lassen sich keine Updates mehr signieren.

## Aufbau (gleiche Schichten wie die iOS-App)

| Ordner | Inhalt |
|---|---|
| `data/` | `Models.kt` (Datenmodelle der API), `ApiClient.kt` (HTTP, Bearer-Token, `X-Guest-Id`), `SessionStore.kt` (Token & Gast-Daten verschlüsselt: Android Keystore + DataStore) |
| `ui/today/` | Tab „Heute“: ViewModel + Screen (Wer bist du? → Fragekarte → Antworten → Ergebnisse, Stadt-Abfrage, Balken, Live-Feed) |
| `ui/leaderboard/` | Tab „Rangliste“ (Streak / Punkte) |
| `ui/profile/` | Tab „Profil“ (Kacheln, Level, Abzeichen, Verlauf, Server-Adresse) |
| `ui/` | App-Rahmen (Kopfzeile, Navigation unten), Login-Dialog, gemeinsamer Login-Zustand |
| `util/` | Countdown/Zeitzone Wien, Eingabeprüfung, Texte (Einzahl/Mehrzahl wie im Web) |

Schriften: Bricolage Grotesque und Nunito Sans liegen in der App (keine Anfrage an Google Fonts, DSGVO), Lizenz: SIL OFL (`licenses/`).
