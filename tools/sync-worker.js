// Kopiert den Fragenpool aus questions.js in worker/worker.js (zwischen QUESTIONS-START und QUESTIONS-END).
// Nach jeder Änderung an questions.js ausführen: npm run sync-worker
'use strict';
const fs = require('fs');
const path = require('path');
const QUESTIONS = require('../questions');
const file = path.join(__dirname, '..', 'worker', 'worker.js');
const src = fs.readFileSync(file, 'utf8');
const re = /(\/\/ QUESTIONS-START[^\n]*\n)[\s\S]*?(\/\/ QUESTIONS-END)/;
if (!re.test(src)) throw new Error('Markierungen QUESTIONS-START/END in worker/worker.js nicht gefunden.');
const block = 'const QUESTIONS = ' + JSON.stringify(QUESTIONS, null, 1).replace(/\n\s*/g, ' ') + ';\n';
fs.writeFileSync(file, src.replace(re, (_, a, b) => a + block + b));
console.log(`worker/worker.js: ${QUESTIONS.length} Fragen übernommen.`);
