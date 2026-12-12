"""Inline-SVG-Schnipsel der Marke für die Canvas-Artboards (eindeutige IDs)."""
import os, sys, re
sys.path.insert(0, os.path.dirname(__file__))
import build as B   # erzeugt beim Import die Dateien neu – ok

def _uniq(s, uid):
    return s.replace('id="dmg"', f'id="dmg{uid}"').replace('url(#dmg)', f'url(#dmg{uid})') \
            .replace('id="mm"', f'id="mm{uid}"').replace('url(#mm)', f'url(#mm{uid})')

def mark(size, uid, variant='color', label=None):
    aria = f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    if variant == 'color':   body = B.mark_color()
    elif variant == 'dark':  body = B.mark_color(dark=True)
    elif variant == 'ios':   body = B.mark_color(rounded=False, scale=0.86)
    elif variant == 'iosdark': body = B.mark_color(rounded=False, scale=0.86, dark=True)
    elif variant == 'mono':  body = f'<defs>{B.mark_mono_mask("mm")}</defs><rect width="100" height="100" fill="#1F1A17" mask="url(#mm)"/>'
    elif variant == 'monowhite':  body = f'<defs>{B.mark_mono_mask("mm")}</defs><rect width="100" height="100" fill="#FFFFFF" mask="url(#mm)"/>'
    elif variant == 'android':
        s = B.FG_SCALE
        body = (f'<defs>{B.GRAD}</defs><rect width="108" height="108" fill="url(#dmg)"/>'
                f'<g transform="translate({54-50*s} {54-50*s}) scale({s})">{B.mark_parts()}</g>')
        return _uniq(f'<svg width="{size}" height="{size}" viewBox="18 18 72 72" {aria}>{body}</svg>', uid)
    elif variant == 'androidmono':
        s = B.FG_SCALE
        body = (f'<defs>{B.mark_mono_mask("mm", with_tile=False)}</defs><rect width="108" height="108" fill="#E8DEF8"/>'
                f'<g transform="translate({54-50*s} {54-50*s}) scale({s})"><rect width="100" height="100" fill="#4A4458" mask="url(#mm)"/></g>')
        return _uniq(f'<svg width="{size}" height="{size}" viewBox="18 18 72 72" {aria}>{body}</svg>', uid)
    elif variant == 'small': body = B.mark_small()
    return _uniq(f'<svg width="{size}" height="{size}" viewBox="0 0 100 100" {aria}>{body}</svg>', uid)

def fill(text):
    n = [0]
    def rep(m):
        n[0] += 1
        size, variant = m.group(1), m.group(2) or 'color'
        label = m.group(3)
        return mark(size, f'{n[0]}{variant[:2]}', variant, label)
    return re.sub(r'\[\[MARK (\d+)(?: (\w+))?(?: "([^"]+)")?\]\]', rep, text)

if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    open(dst, 'w').write(fill(open(src).read()))
