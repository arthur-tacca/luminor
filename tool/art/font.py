"""Makes the letters of a look out of a font that is free to use, under the
licence that lies beside them.

    pip install fonttools shapely
    python tool/art/font.py starlight <Exo2[wght].ttf>
    python tool/art/font.py homespun <Grandstander[wght].ttf>
    python tool/art/font.py plunder <Skranji-Bold.ttf>
    python tool/art/font.py bazaar <Lalezar-Regular.ttf>

The originals are in https://github.com/google/fonts/tree/main/ofl, under exo2,
grandstander, skranji and lalezar. Only one weight of each is kept, and only the
letters that names in the Latin alphabet are written with. Its line is moved as
well, so that figures and capitals stand in the middle of it: they are written on
small round things, where anything else is seen at once.

One whose name is reserved may not have that any more once it is changed, so it gets
another.
"""
import os
import sys

from fontTools import subset
from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

# The weight that is kept, if there are several, the file it goes into, and another
# name where it needs one.
FONTS = {'starlight': (800, 'exo2-extrabold.ttf', None), 'homespun': (800, 'grandstander-extrabold.ttf', None),
         'plunder': (None, 'cutlass-bold.ttf', 'Cutlass'), 'bazaar': (None, 'lalezar-regular.ttf', None)}

# Those with rough edges.
ROUGH = ['plunder']

# Those whose letters are small for the size that they are given, and by how much. The
# others have capitals about 0.7 high.
SMALL = {'bazaar': 0.82}

look = sys.argv[1]
weight, name, other = FONTS[look]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, 'assets', 'looks', look), name)

font = TTFont(sys.argv[2])
if weight:
    font = instancer.instantiateVariableFont(font, {'wght': weight})

options = subset.Options()
options.layout_features = ['kern', 'mark', 'mkmk', 'ccmp', 'locl']
options.name_IDs = ['*']
options.hinting = False
letters = subset.Subsetter(options)
letters.populate(unicodes=[*range(0x20, 0x7F), *range(0xA0, 0x180), 0x218, 0x219, 0x21A, 0x21B, 0x1E9E,
                           *range(0x2010, 0x2027), 0x2039, 0x203A, 0x20AC, 0x2212])
letters.subset(font)
if other:
    for record in font['name'].names:
        if record.nameID in (1, 3, 4, 6, 16, 18):
            record.string = other

em = font['head'].unitsPerEm = round(font['head'].unitsPerEm * SMALL.get(look, 1))


def thinned(font, much):
    """Fewer points for letters whose edges are rough on purpose. None of them moves by
    more than [much], as a share of how large a letter is."""
    from fontTools.pens.recordingPen import RecordingPen
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from shapely.geometry import LineString
    glyphs = font.getGlyphSet()
    for name in font.getGlyphOrder():
        if font['glyf'][name].isComposite() or font['glyf'][name].numberOfContours < 1:
            continue
        seen, pen, at = RecordingPen(), TTGlyphPen(None), []
        glyphs[name].draw(seen)
        for what, args in seen.value:
            if what in ('moveTo', 'lineTo'):
                at = [args[0]] if what == 'moveTo' else at + [args[0]]
            elif what == 'qCurveTo':
                for k, c in enumerate(args[:-1]):
                    n = args[k + 1]
                    end = n if k == len(args) - 2 else ((c[0] + n[0]) / 2, (c[1] + n[1]) / 2)
                    a = at[-1]
                    at = at + [tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * q + t * t * r for p, q, r in zip(a, c, end)) for t in (0.25, 0.5, 0.75, 1)]
            elif len(at) > 2:
                # In two halves, or it would have no two ends that are apart.
                half = len(at) // 2
                kept = [p for line in (at[:half + 1], at[half:] + at[:1]) for p in list(LineString(line).simplify(much * em).coords)[:-1]]
                pen.moveTo(tuple(map(round, kept[0])))
                for p in kept[1:]:
                    pen.lineTo(tuple(map(round, p)))
                pen.closePath()
        font['glyf'][name] = pen.glyph()


if look in ROUGH:
    thinned(font, 0.0035)
line = font['hhea']
high = line.ascent - line.descent
if not font['OS/2'].sCapHeight:
    glyphs = font.getGlyphSet()
    pen = BoundsPen(glyphs)
    glyphs[font.getBestCmap()[ord('H')]].draw(pen)
    font['OS/2'].sCapHeight = round(pen.bounds[3])
middle = font['OS/2'].sCapHeight / 2
line.ascent, line.descent = round(middle + high / 2), round(middle - high / 2)
font['OS/2'].sTypoAscender, font['OS/2'].sTypoDescender = line.ascent, line.descent
font['OS/2'].usWeightClass = weight or 800
font.save(OUT)
print(f'{len(font.getBestCmap())} letters, {os.path.getsize(OUT)} bytes, the line from {line.descent / em} to {line.ascent / em}, '
      f'capitals {font["OS/2"].sCapHeight / em} high')
