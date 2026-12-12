import os, subprocess, sys
sys.path.insert(0, os.path.dirname(__file__))
from text2path import text_path

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
FD = os.environ.get('FONT_DIR', 'fonts')  # entpackte npm-Pakete @fontsource-variable/bricolage-grotesque und nunito-sans
BRIC = FD + '/fontsource-variable-bricolage-grotesque-5.3.1/package/files/bricolage-grotesque-latin-standard-normal.woff2'
NUNI = FD + '/fontsource-variable-nunito-sans-5.3.1/package/files/nunito-sans-latin-standard-normal.woff2'
B800 = dict(wght=800, opsz=96, wdth=100)
N700 = dict(wght=700, opsz=12, wdth=100)

ORANGE, GOLD, INK, CREAM, WHITE = '#FF6A3D', '#FFB03D', '#1F1A17', '#FFF7EE', '#FFFFFF'

# ---------- Bildmarke im 100er-Raster ----------
# Fragezeichen aus Bricolage, mittig im Badge
Q_SIZE = 25
qd, qw = text_path('?', BRIC, B800, Q_SIZE)
BADGE = (73, 73, 15.5)          # cx, cy, r
def q_path():
    cx, cy, r = BADGE
    # Cap-Höhe ca. 0.72 * size -> vertikal zentrieren
    return f'<path transform="translate({cx - qw/2:.2f} {cy + Q_SIZE*0.355:.2f})" d="{qd}"/>'

def mark_parts(sun=CREAM, env=WHITE, flap=INK, badge=INK, ring=WHITE, q=GOLD):
    return f'''<g stroke="{sun}" stroke-width="4.2" stroke-linecap="round">
    <line x1="50" y1="15" x2="50" y2="21"/><line x1="30.9" y1="22.9" x2="35.2" y2="27.2"/><line x1="69.1" y1="22.9" x2="64.8" y2="27.2"/>
  </g>
  <path d="M34.98 36.5 A16 16 0 0 1 65.02 36.5 Z" fill="{sun}"/>
  <rect x="20" y="40" width="58" height="40" rx="8" fill="{env}"/>
  <path d="M25.5 46.5 L49 62.5 L72.5 46.5" fill="none" stroke="{flap}" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="{BADGE[0]}" cy="{BADGE[1]}" r="{BADGE[2]}" fill="{badge}" stroke="{ring}" stroke-width="3.6"/>
  <g fill="{q}">{q_path()}</g>'''

GRAD = f'''<linearGradient id="dmg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{ORANGE}"/><stop offset="1" stop-color="{GOLD}"/></linearGradient>'''

def mark_color(rounded=True, scale=1.0, bg=True, dark=False):
    """Vollfarbige Marke im 100er-Raster."""
    rx = ' rx="22"' if rounded else ''
    bgfill = 'url(#dmg)'
    if dark: bgfill = '#241E1A'
    t = f'translate({50-50*scale:.3f} {50-50*scale:.3f}) scale({scale})'
    parts = mark_parts() if not dark else mark_parts(sun=ORANGE, env=CREAM, flap=INK, badge=INK, ring=CREAM, q=GOLD)
    return f'''<defs>{GRAD}</defs>
  {f'<rect width="100" height="100"{rx} fill="{bgfill}"/>' if bg else ''}
  <g transform="{t}">{parts}</g>'''

def mark_mono_mask(mid, with_tile=True):
    """Maske: weiß = Farbe sichtbar. Mit Kachel: Elemente ausgespart; ohne: nur Elemente."""
    if with_tile:
        base = '<rect width="100" height="100" rx="22" fill="#fff"/>'
        p = mark_parts(sun='#000', env='#000', flap='#fff', badge='#fff', ring='#000', q='#000')
    else:
        base = ''
        p = mark_parts(sun='#fff', env='#fff', flap='#000', badge='#fff', ring='#000', q='#000')
    return f'<mask id="{mid}" maskUnits="userSpaceOnUse" x="0" y="0" width="100" height="100">{base}{p}</mask>'

def svg(w, h, body, vb=None, label='DailyMaily'):
    vb = vb or f'0 0 {w} {h}'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{vb}" role="img" aria-label="{label}">\n{body}\n</svg>\n'

def write(rel, text):
    p = os.path.join(ROOT, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w').write(text); return p

def png(svgpath, out, size, bg=None):
    out = os.path.join(ROOT, out); os.makedirs(os.path.dirname(out), exist_ok=True)
    cmd = ['rsvg-convert', '-w', str(size), '-h', str(size), svgpath, '-o', out]
    if bg: cmd[1:1] = ['-b', bg]
    subprocess.run(cmd, check=True); return out

# ---------- 1) Bildmarke ----------
m_svg = write('logo/dailymaily-mark.svg', svg(100, 100, mark_color(), label='DailyMaily'))
write('logo/dailymaily-mark-dark.svg', svg(100, 100, mark_color(dark=True), label='DailyMaily'))
write('logo/dailymaily-mark-mono.svg', svg(100, 100,
    f'<defs>{mark_mono_mask("mm")}</defs><rect width="100" height="100" fill="currentColor" mask="url(#mm)" style="color:{INK}"/>'))

# ---------- 2) Wortmarke + Logo quer ----------
WS = 46  # Schriftgröße Wortmarke
d1, w1 = text_path('Daily', BRIC, B800, WS, x=0, y=0, tracking=-0.01)
d2, w2 = text_path('Maily', BRIC, B800, WS, x=w1, y=0, tracking=-0.01)
TS = 17
dt, wt = text_path('deine Tagesfrage', NUNI, N700, TS, x=0, y=0, tracking=0.01)
GAP = 18
TW = max(w1 + w2, wt)
LW, LH = 100 + GAP + TW + 4, 100
def logo(c_daily, c_maily, c_tag, markbody):
    return svg(round(LW), LH, f'''{markbody}
  <g transform="translate({100+GAP} 55)"><path fill="{c_daily}" d="{d1}"/><path fill="{c_maily}" d="{d2}"/></g>
  <g transform="translate({100+GAP+2} 82)"><path fill="{c_tag}" d="{dt}"/></g>''', label='DailyMaily – deine Tagesfrage')

write('logo/dailymaily-logo-light.svg', logo(INK, '#E8552A', '#6B5E55', mark_color()))
write('logo/dailymaily-logo-dark.svg', logo(CREAM, ORANGE, '#BFAE9F', mark_color()))
for name, col in (('ink', INK), ('white', '#FFFFFF')):
    write(f'logo/dailymaily-logo-mono-{name}.svg', svg(round(LW), LH, f'''<defs>{mark_mono_mask("mm")}</defs>
  <rect width="100" height="100" fill="{col}" mask="url(#mm)"/>
  <g transform="translate({100+GAP} 55)" fill="{col}"><path d="{d1}"/><path d="{d2}"/></g>
  <g transform="translate({100+GAP+2} 82)" fill="{col}"><path d="{dt}"/></g>''', label='DailyMaily – deine Tagesfrage'))
# Wortmarke allein (für App-Kopfzeile)
write('logo/dailymaily-wordmark.svg', svg(round(w1+w2+2), 60, f'''<g transform="translate(0 46)"><path fill="{INK}" d="{d1}"/><path fill="#E8552A" d="{d2}"/></g>'''.replace(' d="', ' d="'), vb=f'0 -0 {round(w1+w2+2)} 60'))

# ---------- 3) iOS App-Icon 1024, ohne Transparenz, ohne Rundung ----------
ios = write('icons/ios/AppIcon-1024.src.svg', svg(1024, 1024, mark_color(rounded=False, scale=0.86), vb='0 0 100 100'))
png(ios, 'icons/ios/AppIcon-1024.png', 1024)
iosd = write('icons/ios/AppIcon-1024-dark.src.svg', svg(1024, 1024, mark_color(rounded=False, scale=0.86, dark=True), vb='0 0 100 100'))
png(iosd, 'icons/ios/AppIcon-1024-dark.png', 1024)
# getöntes Icon (iOS 18): Graustufen-Marke auf Schwarz
iost = write('icons/ios/AppIcon-1024-tinted.src.svg', svg(1024, 1024,
    f'<defs>{mark_mono_mask("mm", with_tile=False)}</defs><rect width="100" height="100" fill="#000"/><g transform="translate(7 7) scale(0.86)"><rect width="100" height="100" fill="#fff" mask="url(#mm)"/></g>', vb='0 0 100 100'))
png(iost, 'icons/ios/AppIcon-1024-tinted.png', 1024)

# ---------- 4) Android adaptives Icon (108dp, sichtbar 72dp, Schutzzone 66dp) ----------
FG_SCALE = 0.64
fg = write('icons/android/ic_launcher_foreground.svg', svg(108, 108,
    f'<g transform="translate({54-50*FG_SCALE} {54-50*FG_SCALE}) scale({FG_SCALE})">{mark_parts()}</g>', vb='0 0 108 108'))
bg = write('icons/android/ic_launcher_background.svg', svg(108, 108,
    f'<defs><linearGradient id="dmg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{ORANGE}"/><stop offset="1" stop-color="{GOLD}"/></linearGradient></defs><rect width="108" height="108" fill="url(#dmg)"/>', vb='0 0 108 108'))
mono = write('icons/android/ic_launcher_monochrome.svg', svg(108, 108,
    f'<defs>{mark_mono_mask("mm", with_tile=False)}</defs><g transform="translate({54-50*FG_SCALE} {54-50*FG_SCALE}) scale({FG_SCALE})"><rect width="100" height="100" fill="#000" mask="url(#mm)"/></g>', vb='0 0 108 108'))
for dpi, px in (('mdpi',108),('hdpi',162),('xhdpi',216),('xxhdpi',324),('xxxhdpi',432)):
    png(fg, f'icons/android/res/mipmap-{dpi}/ic_launcher_foreground.png', px)
    png(bg, f'icons/android/res/mipmap-{dpi}/ic_launcher_background.png', px)
    png(mono, f'icons/android/res/mipmap-{dpi}/ic_launcher_monochrome.png', px)
xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
'''
write('icons/android/res/mipmap-anydpi-v26/ic_launcher.xml', xml)
write('icons/android/res/mipmap-anydpi-v26/ic_launcher_round.xml', xml)
# Play-Store-Icon 512 (Store rundet selbst ab -> volle Fläche)
ps = write('icons/android/play-store-512.src.svg', svg(512, 512, mark_color(rounded=False, scale=0.86), vb='0 0 100 100'))
png(ps, 'icons/android/play-store-512.png', 512)

# ---------- 5) Favicon & Web ----------
# Favicon klein: ohne Strahlen/Badge-Ring-Details wäre zu leer -> volle Marke, aber 16px vereinfacht
def mark_small():
    return f'''<defs>{GRAD}</defs><rect width="100" height="100" rx="22" fill="url(#dmg)"/>
  <path d="M30 34 A20 20 0 0 1 70 34 Z" fill="{CREAM}"/>
  <rect x="14" y="40" width="72" height="48" rx="9" fill="{WHITE}"/>
  <path d="M21 48 L50 67 L79 48" fill="none" stroke="{INK}" stroke-width="7.5" stroke-linecap="round" stroke-linejoin="round"/>'''
fav = write('web/favicon.svg', svg(100, 100, mark_color(), label='DailyMaily'))
fs = write('web/favicon-small.src.svg', svg(100, 100, mark_small()))
p16 = png(fs, 'web/_f16.png', 16); p32 = png(fav, 'web/_f32.png', 32); p48 = png(fav, 'web/_f48.png', 48)
subprocess.run(['convert', p16, p32, p48, os.path.join(ROOT, 'web/favicon.ico')], check=True)
for p in (p16, p32, p48): os.remove(p)
png(fav, 'web/favicon-32.png', 32)
png(ios, 'web/apple-touch-icon.png', 180)
png(fav, 'web/icon-192.png', 192)
png(fav, 'web/icon-512.png', 512)
mk = write('web/icon-maskable.src.svg', svg(512, 512, mark_color(rounded=False, scale=0.72), vb='0 0 100 100'))
png(mk, 'web/icon-maskable-512.png', 512)

print('fertig', ROOT)
