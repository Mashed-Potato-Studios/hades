"""Makes the typefaces Hades brings where Apple's are missing. Needs fonttools and skia-pathops.
Run: python3 make.py SOURCES OUT. SOURCES holds the Lucide 1.96.0 drawings (lucide-static, folder
icons) and, from github.com/google/fonts, Inter.ttf, JBM.ttf (JetBrains Mono) and
BarlowCondensed-Regular.ttf. The drawings are Lucide's, with lines and sizes that sit well beside
the Mac's own symbols; a few are filled or simpler."""
import pathlib, re, subprocess, sys
import pathops
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

SRC, OUT = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
LINE = 2.15          # line width on Lucide's 24-unit square
SIZE = 1000 / 24 * 1.13  # font units for one Lucide unit
# Some drawings are larger or smaller than the rest, as beside text they look best so.
ZOOM = {"chevron.down": 1.2, "chevron.left": 1.2, "chevron.right": 1.2, "arrow.up": 1.18, "checkmark": 1.05, "eye": 1.2, "plusminus": 0.92, "xmark": 1.1, "checkmark.circle": 0.96, "circle": 0.96, "clock": 0.96, "globe": 0.96, "xmark.circle": 0.96, "checkmark.circle.fill": 1.05, "info.circle.fill": 1.05, "exclamationmark.triangle.fill": 1.05}
CODES = {
    "arrow.clockwise": (57673, "rotate-cw"), "arrow.up": (57418, "arrow-up"), "checkmark": (57452, "check"),
    "checkmark.circle": (57894, "circle-check"), "checkmark.circle.fill": (57468, "@check-fill"),
    "chevron.down": (57453, "chevron-down"), "chevron.left": (57454, "chevron-left"), "chevron.right": (57455, "chevron-right"),
    "circle": (57462, "circle"), "clock": (57479, "clock"), "doc.text": (57548, "file-text"),
    "exclamationmark.triangle.fill": (57747, "@alert-fill"), "eye": (57530, "eye"), "folder": (57559, "@folder"),
    "gearshape": (57684, "settings"), "globe": (57576, "globe"), "info.circle.fill": (57593, "@info-fill"),
    "lightbulb": (57794, "lightbulb"), "magnifyingglass": (57681, "search"), "pencil": (57849, "@pencil"),
    "person": (57759, "@person"), "plusminus": (58124, "@plusminus"), "sidebar.left": (57642, "@sidebar"),
    "terminal": (57729, "@terminal"), "tray.and.arrow.up": (57758, "upload"), "wrench": (57777, "wrench"),
    "xmark": (57778, "x"), "xmark.circle": (57476, "circle-x"),
    "curlybraces": (58125, "braces"), "doc": (58126, "file"), "photo": (58127, "image"),
}
# Own drawings: lines to draw, shapes to fill, lines to cut out.
OWN = {
    "@folder": (["M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z", "M3 10h18"], [], []),
    "@pencil": ([], ["M5.200 16.200 16.300 5.100l2.700 2.700L7.900 18.900l-4 1.500c-.2.1-.4-.1-.3-.3z", "M17.300 4.100l.9-.9c.4-.4 1-.4 1.400 0l1.300 1.300c.4.4.4 1 0 1.400l-.9.9z"], []),
    "@person": (["M7.700 6.600a4.300 4.500 0 1 0 8.600 0a4.300 4.500 0 1 0-8.600 0z", "M4 20.500c-.6 0-.9-.4-.8-1 .5-3.300 4.300-5 8.800-5s8.300 1.700 8.800 5c.1.6-.2 1-.8 1z"], [], []),
    "@check-fill": ([], ["M2 12a10 10 0 1 0 20 0a10 10 0 1 0-20 0z"], ["m8 12.3 2.8 2.8 5.2-6"]),
    "@alert-fill": ([], ["M12 2.5c1 0 1.7.5 2.2 1.300l8 14c1 1.900-.2 3.700-2.200 3.700h-16c-2 0-3.200-1.800-2.200-3.700l8-14c.5-.8 1.200-1.300 2.200-1.300z"], ["M12 9v4.600", "M12 17.500h.01"]),
    "@info-fill": ([], ["M2 12a10 10 0 1 0 20 0a10 10 0 1 0-20 0z"], ["M12 11.500v5", "M12 7.500h.01"]),
    "@plusminus": (["M12 3v12", "M6 9h12", "M6 20h12"], [], []),
    "@sidebar": (["M4.500 4.500h15a2.500 2.500 0 0 1 2.500 2.500v10a2.500 2.500 0 0 1-2.500 2.500h-15a2.500 2.500 0 0 1-2.500-2.500v-10a2.500 2.500 0 0 1 2.500-2.500z", "M9.500 4.500v15"], [], []),
    "@terminal": (["M4.500 4h15a2.500 2.500 0 0 1 2.500 2.500v11a2.500 2.500 0 0 1-2.500 2.500h-15a2.500 2.500 0 0 1-2.500-2.500v-11a2.500 2.500 0 0 1 2.500-2.500z", "m6.500 8.500 3 3-3 3", "M12.500 15h4.500"], [], []),
}


def lines_of(name):
    """The path data of a Lucide drawing, with circles, rectangles and lines as paths."""
    text = (SRC / f"{name}.svg").read_text()
    for tag, rest in re.findall(r"<(path|circle|rect|line|polyline|ellipse)\s([^>]*?)/?>", text):
        a = dict(re.findall(r'([\w-]+)="([^"]*)"', rest))
        n = {k: float(v) for k, v in a.items() if re.fullmatch(r"-?[\d.]+", v)}
        if tag == "path":
            yield a["d"]
        elif tag == "circle":
            r = n["r"]
            yield f"M{n['cx'] - r} {n['cy']}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0z"
        elif tag == "line":
            yield f"M{n['x1']} {n['y1']}L{n['x2']} {n['y2']}"
        elif tag == "rect":
            x, y, w, h = n["x"], n["y"], n["width"], n["height"]
            rx = min(n.get("rx", 0.0), w / 2)
            ry = min(n.get("ry", rx), h / 2)
            if rx <= 0 or ry <= 0:
                yield f"M{x} {y}h{w}v{h}h{-w}z"
            else:
                yield (f"M{x + rx} {y}H{x + w - rx}A{rx} {ry} 0 0 1 {x + w} {y + ry}V{y + h - ry}"
                       f"A{rx} {ry} 0 0 1 {x + w - rx} {y + h}H{x + rx}A{rx} {ry} 0 0 1 {x} {y + h - ry}"
                       f"V{y + ry}A{rx} {ry} 0 0 1 {x + rx} {y}z")
        else:
            raise SystemExit(f"{name}: {tag} is not handled")


def path_of(d):
    p = pathops.Path()
    parse_path(d, p.getPen(glyphSet=None))
    p.convertConicsToQuads(0.005)
    return p


def stroked(ds, width):
    out = pathops.Path()
    for d in ds:
        p = path_of(d)
        p.stroke(width, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
        p.convertConicsToQuads(0.005)
        out = pathops.op(out, p, pathops.PathOp.UNION)
    return out


def drawing(name):
    if not name.startswith("@"):
        return stroked(lines_of(name), LINE)
    draw, fill, cut = OWN[name]
    out = stroked(draw, LINE)
    for d in fill:
        out = pathops.op(out, path_of(d), pathops.PathOp.UNION)
    return pathops.op(out, stroked(cut, LINE), pathops.PathOp.DIFFERENCE) if cut else out


def icons(target):
    glyphs, metrics, cmap = {".notdef": TTGlyphPen(None).glyph()}, {".notdef": (1000, 0)}, {}
    for name, (code, source) in CODES.items():
        p = drawing(source)
        pen, size = TTGlyphPen(None), SIZE * ZOOM.get(name, 1)
        # Lucide's middle (12, 12) lands on (500, 380), halfway between ascent and descent.
        p.draw(TransformPen(Cu2QuPen(pen, 1.0, reverse_direction=False), (size, 0, 0, -size, 500 - 12 * size, 380 + 12 * size)))
        key = "i_" + name.replace(".", "_")
        glyphs[key], metrics[key], cmap[code] = pen.glyph(), (1000, 0), key
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({k: (w, fb.font["glyf"][k].xMin if fb.font["glyf"][k].numberOfContours else 0) for k, (w, _) in metrics.items()})
    fb.setupHorizontalHeader(ascent=880, descent=-120)
    fb.setupNameTable({"familyName": "Hades Icons", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=880, sTypoDescender=-120, sTypoLineGap=0, usWinAscent=880, usWinDescent=120)
    fb.setupPost()
    fb.save(target)


TEXT = "U+20-7E,U+A0-17F,U+192,U+2C6,U+2DA,U+2DC,U+2010-2027,U+2030,U+2032,U+2033,U+2039,U+203A,U+2044,U+20AC,U+2122,U+2190-21FF,U+2212,U+2248,U+2260,U+2264,U+2265,U+2303,U+2304,U+2500-25FF,U+2713,U+2717"
# Code also has Greek and Cyrillic, so its columns stay straight.
CODE = TEXT + ",U+370-3FF,U+400-4FF"


def add_strike(font):
    """Gives U+0336, which crosses out finished criteria, a bar as wide as the letter before it."""
    middle, half, widths = font["OS/2"].sxHeight // 2 + 20, 36, {}
    for name in font.getGlyphOrder():
        advance = font["hmtx"][name][0]
        if advance:
            widths.setdefault(-(-advance // 40) * 40, []).append(name)
    names = {w: f"strike{w}" for w in widths}
    names[0] = "uni0336"
    for w, name in names.items():
        pen, wide = TTGlyphPen(None), w or 600
        for i, at in enumerate(((-wide - 8, middle - half), (-wide - 8, middle + half), (8, middle + half), (8, middle - half))):
            (pen.lineTo if i else pen.moveTo)(at)
        pen.closePath()
        font["glyf"][name] = pen.glyph()
        font["hmtx"][name] = (0, -wide - 8)
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[0x336] = "uni0336"
    rules = "\n".join(f"  sub [{' '.join(g)}] uni0336' by {names[w]};" for w, g in widths.items())
    addOpenTypeFeaturesFromString(font, f"feature ccmp {{\n{rules}\n}} ccmp;", tables=["GSUB"])


def text_face(source, target, axes, family, style, weight, extra=()):
    font = TTFont(SRC / source)
    if axes:
        font = instancer.instantiateVariableFont(font, axes)
    font.save(OUT / "whole.ttf")
    subprocess.check_call([str(pathlib.Path(sys.executable).parent / "pyftsubset"), str(OUT / "whole.ttf"), f"--unicodes={CODE if family == 'Hades Mono' else TEXT}", f"--output-file={target}",
                           # A letter that is missing shows as a box, never as nothing: a person approves what they read.
                           # Code joins no signs, so != stays != as on the Mac.
                           "--no-hinting", "--notdef-outline", "--layout-features=kern,mark,mkmk,ccmp,tnum" + ("" if family == "Hades Mono" else ",calt"), *extra])
    (OUT / "whole.ttf").unlink()
    font = TTFont(target)
    if family == "Hades Text":
        add_strike(font)
    for i, v in {1: family, 2: style, 4: f"{family} {style}", 6: f"{family}-{style}".replace(" ", ""), 16: family, 17: style}.items():
        font["name"].setName(v, i, 3, 1, 0x409)
    font["name"].names = [n for n in font["name"].names if n.platformID == 3 and n.nameID in (0, 1, 2, 4, 6, 13, 14, 16, 17)]
    font["OS/2"].usWeightClass = weight
    font.save(target)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    icons(OUT / "hades-icons.ttf")
    text_face("BarlowCondensed-Regular.ttf", OUT / "hades-headings.ttf", None, "Hades Headings", "Regular", 400)
    for style, weight in {"Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700}.items():
        text_face("Inter.ttf", OUT / f"hades-text-{style.lower()}.ttf", {"opsz": 14, "wght": weight}, "Hades Text", style, weight)
    text_face("JBM.ttf", OUT / "hades-mono.ttf", {"wght": 400}, "Hades Mono", "Regular", 400)
