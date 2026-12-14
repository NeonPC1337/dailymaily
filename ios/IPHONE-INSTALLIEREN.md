# DailyMaily aufs eigene iPhone bringen (ohne Mac)

Die App wird von GitHub Actions gebaut (Job „iPhone-App (IPA zum Installieren)“) und liegt als
`DailyMaily.ipa` im Artefakt **DailyMaily-iPhone-ipa** des Laufs. Die Datei ist **nicht signiert** –
das übernimmt Sideloadly auf deinem Windows-PC mit deiner normalen Apple-ID (kostenlos).

## Einmalig vorbereiten (Windows)
1. **iTunes** und **iCloud** direkt von apple.com installieren (nicht die Microsoft-Store-Version).
2. **Sideloadly** von https://sideloadly.io installieren.

## Installieren
1. iPhone per USB-Kabel anstecken, am iPhone „Diesem Computer vertrauen“ bestätigen.
2. Sideloadly öffnen, `DailyMaily.ipa` ins Fenster ziehen.
3. Bei „Apple account“ deine Apple-ID eintragen → **Start** → Passwort (und ggf. Code) eingeben.
4. Am iPhone: *Einstellungen → Datenschutz & Sicherheit → Entwicklermodus* einschalten (iPhone startet neu).
5. Am iPhone: *Einstellungen → Allgemein → VPN & Geräteverwaltung* → deine Apple-ID → **Vertrauen**.
6. DailyMaily vom Home-Bildschirm starten.

## Gut zu wissen
- Mit kostenloser Apple-ID läuft die App **7 Tage**, danach in Sideloadly einfach erneut auf Start drücken
  (Daten in der App bleiben erhalten). Höchstens 3 solche Apps gleichzeitig.
- Ohne eingetragene Server-Adresse startet die App im **Demo-Modus**: Tagesfrage aus `fragen.txt`
  (dieselbe wie auf der Webseite im Demo-Modus), Beispiel-Antworten aus ganz Österreich, eigene Antworten,
  Streaks und Accounts nur auf diesem iPhone.
- Für einen echten Server: *Profil → Einstellungen → Server-Adresse*.
- Dauerhaft und ohne Kabel (auch für andere Tester): Apple-Developer-Account (99 USD/Jahr) → TestFlight.
