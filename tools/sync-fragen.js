#!/usr/bin/env node
// Prüft shared/fragen.txt und kopiert sie nach docs/fragen.txt (GitHub Pages liefert nur docs/ aus).
// Aufruf: npm run fragen   – nach jeder Änderung an shared/fragen.txt.
// Format: "Emoji | Frage | Antwort1; Antwort2; …" – Antwortfeld leer = reine Freitext-Frage.
// Zeilen mit # und Leerzeilen werden ignoriert. Höchstens 365 Fragen.
'use strict';
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const src = path.join(root, 'shared', 'fragen.txt');
const out = path.join(root, 'docs', 'fragen.txt');
const text = fs.readFileSync(src, 'utf8');

const errors = [], warnings = [], seen = new Map();
let count = 0, freeText = 0;
text.split(/\r?\n/).forEach((raw, i) => {
  const line = raw.trim(), nr = i + 1;
  if (!line || line.startsWith('#')) return;
  const parts = line.split('|').map((s) => s.trim());
  if (parts.length < 2 || parts.length > 3) return errors.push(`Zeile ${nr}: braucht 2 oder 3 Felder mit " | " getrennt`);
  const [emoji, question, answers = ''] = parts;
  if (!emoji) errors.push(`Zeile ${nr}: Emoji fehlt`);
  if (!question) errors.push(`Zeile ${nr}: Frage fehlt`);
  const opts = answers.split(';').map((s) => s.trim()).filter(Boolean);
  if (!opts.length) freeText++;
  else if (opts.length < 2) errors.push(`Zeile ${nr}: mindestens 2 Antworten oder Feld leer lassen`);
  opts.filter((o) => o.length > 40).forEach((o) => errors.push(`Zeile ${nr}: Antwort länger als 40 Zeichen: ${o}`));
  const key = question.toLowerCase();
  if (seen.has(key)) warnings.push(`Zeile ${nr}: Frage doppelt (schon in Zeile ${seen.get(key)})`);
  seen.set(key, nr);
  count++;
});
if (count > 365) errors.push(`${count} Fragen – höchstens 365 erlaubt`);
if (count === 0) errors.push('Keine Fragen gefunden');

warnings.forEach((w) => console.warn('Hinweis: ' + w));
if (errors.length) {
  errors.forEach((e) => console.error('Fehler: ' + e));
  console.error('docs/fragen.txt wurde NICHT aktualisiert.');
  process.exit(1);
}
fs.copyFileSync(src, out);
console.log(`docs/fragen.txt aktualisiert: ${count} Fragen (davon ${freeText} Freitext).`);
