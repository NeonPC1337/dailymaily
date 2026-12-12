"""Text -> SVG path (shaped with HarfBuzz), static instance of a variable font."""
import sys, io, uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

_cache = {}
def load(path, axes):
    key = (path, tuple(sorted(axes.items())))
    if key not in _cache:
        f = TTFont(path)
        inst = instantiateVariableFont(f, axes)
        buf = io.BytesIO(); inst.flavor = None; inst.save(buf)
        data = buf.getvalue()
        face = hb.Face(data); font = hb.Font(face)
        _cache[key] = (inst, font, inst['head'].unitsPerEm)
    return _cache[key]

def text_path(text, path, axes, size, x=0, y=0, tracking=0):
    """returns (d, width) ; y = baseline"""
    inst, font, upm = load(path, axes)
    buf = hb.Buffer(); buf.add_str(text); buf.guess_segment_properties()
    hb.shape(font, buf, {"kern": True, "liga": True})
    gs = inst.getGlyphSet(); order = inst.getGlyphOrder()
    s = size / upm; pen_x = 0; parts = []
    for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
        name = order[info.codepoint]
        sp = SVGPathPen(gs, lambda v: f"{v:.2f}".rstrip('0').rstrip('.'))
        tp = TransformPen(sp, (s, 0, 0, -s, x + (pen_x + pos.x_offset) * s, y - pos.y_offset * s))
        gs[name].draw(tp)
        parts.append(sp.getCommands())
        pen_x += pos.x_advance + tracking * upm
    return " ".join(p for p in parts if p), (pen_x - tracking*upm) * s
