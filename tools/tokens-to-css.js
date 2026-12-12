#!/usr/bin/env node
// Erzeugt docs/tokens.css aus shared/design-tokens.json (eine Quelle für Web, iOS, Android).
// Aufruf: npm run tokens   (oder: node tools/tokens-to-css.js)
// docs/tokens.css nie von Hand ändern – Werte nur in shared/design-tokens.json.
'use strict';
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const src = path.join(root, 'shared', 'design-tokens.json');
const out = path.join(root, 'docs', 'tokens.css');
const t = JSON.parse(fs.readFileSync(src, 'utf8'));

const kebab = (s) => s.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase();
const val = (x) => (x && typeof x === 'object' && '$value' in x ? x.$value : x);
const px = (v) => (typeof v === 'number' ? v + 'px' : v);
const FAMILY = {
  '{font.family.display}': "'Bricolage Grotesque', 'SF Pro Rounded', ui-rounded, system-ui, sans-serif",
  '{font.family.text}': "'Nunito Sans', system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif",
};

function colors(theme) {
  return Object.entries(t.color[theme]).map(([k, v]) => `  --c-${kebab(k)}: ${val(v)};`).join('\n');
}
function group(name, prefix) {
  return Object.entries(t[name]).filter(([k]) => !k.startsWith('$'))
    .map(([k, v]) => `  --${prefix}-${kebab(k)}: ${px(val(v))};`).join('\n');
}
function typography() {
  return Object.entries(t.typography).filter(([k]) => !k.startsWith('$')).map(([k, v]) => {
    const f = v.$value, n = kebab(k);
    const lines = [
      `  --t-${n}-family: ${FAMILY[f.fontFamily] || f.fontFamily};`,
      `  --t-${n}-weight: ${f.fontWeight};`,
      `  --t-${n}-size: ${f.fontSize}px;`,
      `  --t-${n}-line: ${f.lineHeight};`,
      `  --t-${n}-tracking: ${f.letterSpacing}px;`,
    ];
    return lines.join('\n');
  }).join('\n');
}
const dots = Object.entries(t.color.answerDots).filter(([k]) => !k.startsWith('$'))
  .map(([k, v]) => `  --dot-${k}: ${val(v)};`).join('\n');
const motion = Object.entries(t.motion).filter(([, v]) => typeof v === 'object')
  .map(([k, v]) => `  --m-${kebab(k)}: ${v.$value} ${v.easing.startsWith('spring') ? 'cubic-bezier(0.34, 1.56, 0.64, 1)' : v.easing};`).join('\n');

const css = `/* AUTOMATISCH ERZEUGT aus shared/design-tokens.json (Version ${t.meta.version}) – nicht von Hand ändern.
   Neu erzeugen: npm run tokens */

@font-face {
  font-family: 'Bricolage Grotesque';
  src: url(fonts/bricolage-grotesque.woff2) format('woff2-variations'), url(fonts/bricolage-grotesque.woff2) format('woff2');
  font-weight: 200 800; font-stretch: 75% 100%; font-style: normal; font-display: swap;
}
@font-face {
  font-family: 'Nunito Sans';
  src: url(fonts/nunito-sans.woff2) format('woff2-variations'), url(fonts/nunito-sans.woff2) format('woff2');
  font-weight: 200 1000; font-style: normal; font-display: swap;
}

:root {
  color-scheme: light dark;
${colors('light')}
  /* Feste helle Werte für Flächen auf Orange/Gold (bleiben auch im dunklen Theme gleich) */
${colors('light').replace(/--c-/g, '--c-light-')}
${dots}
${group('space', 's')}
${group('radius', 'r')}
${group('size', 'z')}
${typography()}
${motion}
}

@media (prefers-color-scheme: dark) {
  :root {
${colors('dark').replace(/^/gm, '  ')}
  }
}
`;
fs.writeFileSync(out, css);
console.log('docs/tokens.css erzeugt (' + css.length + ' Zeichen)');

// Logo und Web-Icons aus brand/ nach docs/ kopieren (GitHub Pages liefert nur docs/ aus).
const brandWeb = path.join(root, 'brand', 'web');
const iconsOut = path.join(root, 'docs', 'icons');
fs.mkdirSync(iconsOut, { recursive: true });
for (const f of fs.readdirSync(brandWeb)) {
  if (f.includes('.src.')) continue;
  fs.copyFileSync(path.join(brandWeb, f), path.join(iconsOut, f));
}
fs.copyFileSync(path.join(root, 'brand', 'logo', 'dailymaily-mark.svg'), path.join(root, 'docs', 'logo.svg'));
console.log('Logo und Icons aus brand/ nach docs/ kopiert');
