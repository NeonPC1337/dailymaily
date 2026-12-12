// Einstellungen der Webseite.
window.DM_CONFIG = {
  // Demo-Modus: Die Tagesfrage kommt aus fragen.txt (Kopie von shared/fragen.txt, `npm run fragen`),
  // Antworten, Accounts und Streaks bleiben nur im Browser. Andere Antworten sind Beispiele.
  // Kein Server und keine Datenbank nötig – ideal zum Vorzeigen auf GitHub Pages.
  // Auf false stellen, sobald ein Server läuft. Einmalig umschalten: ?demo=1 bzw. ?demo=0 an die Adresse hängen.
  demo: true,

  // Adresse des Servers, der die Antworten speichert (nur ohne Demo-Modus, siehe README "Live auf GitHub Pages").
  // - Leer lassen, wenn du lokal mit `node server.js` startest: dann spricht die Seite mit dem eigenen Server.
  // - Für GitHub Pages die Adresse deines Cloudflare Workers eintragen, z. B. 'https://dailymaily.deinname.workers.dev'
  apiUrl: '',
};
