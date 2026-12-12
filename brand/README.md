# DailyMaily – Marke, Icons, Design-Tokens

Stand 12.12.2026 · Design & UX. Die Token-Datei liegt unter `shared/design-tokens.json` in der Wurzel des Repos.

| Ordner | Inhalt | Wer nutzt es |
|---|---|---|
| `../shared/design-tokens.json` | Farben hell/dunkel, Schrift, Abstände, Radien, Größen, Limits, Bewegung, Share-Karte | Web, iOS, Android |
| `logo/` | Bildmarke (Farbe, dunkel, einfarbig), Logo quer hell/dunkel/einfarbig, Wortmarke – alles SVG, Schrift in Pfade umgewandelt | alle |
| `icons/ios/` | `AppIcon-1024.png` (ohne Transparenz, ohne Rundung), `-dark`, `-tinted` (iOS 18) | iOS → `Assets.xcassets/AppIcon.appiconset` |
| `icons/android/res/` | adaptives Icon: `ic_launcher_foreground/background/monochrome` je Dichte + `mipmap-anydpi-v26/ic_launcher.xml` | Android → `app/src/main/res/` |
| `icons/android/play-store-512.png` | Store-Icon | Play Console |
| `web/` | `favicon.svg`, `favicon.ico` (16/32/48), `favicon-32.png`, `apple-touch-icon.png` (180), `icon-192/512.png`, `icon-maskable-512.png` | Web (ersetzt `docs/logo.svg`) |
| `src/` | Erzeugungsskript (Python 3 mit fonttools, brotli, uharfbuzz + rsvg-convert, ImageMagick). Schriften `@fontsource-variable/bricolage-grotesque` und `nunito-sans` per `npm pack` laden, entpacken, Ordner als `FONT_DIR` angeben, dann `python3 src/build.py` | Design |

Schriften für die Apps (SIL OFL 1.1, Einbetten erlaubt): Bricolage Grotesque und Nunito Sans als variable TTF von Google Fonts.
