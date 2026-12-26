"""The name of the game as it is in Plunder and in Bazaar: letters as areas, to be cut
out of whatever they are made of.

They are not those that a look is written in, but of a font that has more to it than
can be read when it is small. It is fetched when it is needed.
"""
import urllib.request

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont

from stuff import *

FROM = 'https://raw.githubusercontent.com/google/fonts/main/ofl/'


def font(path):
    """One of the free fonts of Google, by where it is there."""
    at = os.path.join(KEPT, os.path.basename(path))
    if not os.path.exists(at):
        os.makedirs(KEPT, exist_ok=True)
        urllib.request.urlretrieve(FROM + path, at)
    return TTFont(at)


def area_of(font, letter):
    """A letter that is 1 high as letters go, with its left end at 0, and how much room
    it takes."""
    glyphs = font.getGlyphSet()
    name = font.getBestCmap()[ord(letter)]
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    k = 1 / font['head'].unitsPerEm
    out, line, n = Polygon(), [], 10
    for what, args in pen.value:
        if what == 'moveTo':
            line = [args[0]]
        elif what == 'lineTo':
            line.append(args[0])
        elif what == 'curveTo':
            a, (b, c, d) = line[-1], args
            line += [tuple((1 - t) ** 3 * p + 3 * t * (1 - t) ** 2 * q + 3 * t * t * (1 - t) * r + t ** 3 * s for p, q, r, s in zip(a, b, c, d)) for t in (i / n for i in range(1, n + 1))]
        elif what == 'qCurveTo':
            points = list(args)
            while len(points) > 1:
                c = points.pop(0)
                end = points[0] if len(points) == 1 else ((c[0] + points[0][0]) / 2, (c[1] + points[0][1]) / 2)
                a = line[-1]
                line += [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * c[0] + t * t * end[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * c[1] + t * t * end[1]) for t in (i / n for i in range(1, n + 1))]
                if len(points) == 1:
                    points.pop(0)
        elif what in ('closePath', 'endPath') and len(line) > 2:
            # What lies within another line is a hole in it.
            out = out.symmetric_difference(Polygon([(x * k, y * k) for x, y in line]).buffer(0))
            line = []
    # What is torn off at their edges is not to be finer than what can be cut.
    return out.buffer(0.004, 4).buffer(-0.008, 4).buffer(0.004, 4).simplify(0.0016), glyphs[name].width * k


def word(font, text, apart=0.0):
    """The letters one after another, each with where it begins and ends."""
    x, out = 0.0, []
    for c in text:
        a, wide = area_of(font, c)
        out.append((c, moved(a, x, 0)))
        x += wide + apart
    return out


def seen(area, margin=(0.1, 0.1), wide=1800, high=700):
    """The camera, for all of an area to be in the picture with some room round it. Gives
    where a point of the plane is seen in that."""
    x0, y0, x1, y1 = area.bounds
    at = ((x0 + x1) / 2, (y0 + y1) / 2)
    across = max(x1 - x0 + 2 * margin[0], (y1 - y0 + 2 * margin[1]) * wide / high)
    camera((*at, 12), (*at, 0), ortho=across)
    k = wide / across
    return lambda x, y: (wide / 2 + (x - at[0]) * k, high / 2 - (y - at[1]) * k), k


# ---- Plunder

def plunder():
    """Letters of gold on a board of dark wood, and a doubloon for the "o"."""
    import barrels
    from vessels import lit
    lit(strength=0.75, sun=2.7, soft=9)
    f = font('tradewinds/TradeWinds-Regular.ttf')
    got = word(f, 'Luminor', 0.012)
    gilt = brass('#f7b83c', 0.28)
    areas = []
    for c, a in got:
        if c == 'o':
            x0, y0, x1, y1 = a.bounds
            at, r = ((x0 + x1) / 2 + 0.006, (y0 + y1) / 2 + 0.004), 0.56 * (y1 - y0)
            areas.append(circle(r, *at))
            bits = barrels.coin(r, 0.07)
            for o in bits:
                o.location = (*at, 0.17)
                o.rotation_euler = (math.radians(9), math.radians(-5), math.radians(-8))
            continue
        areas.append(a)
        solid(a, 0.09, (0, 0, 0.07), gilt, 0.012)
    whole = unary_union(areas)
    back = whole.buffer(0.062, 24).buffer(-0.02).buffer(0.012)
    back = unary_union([Polygon(p.exterior) for p in parts(back)])
    solid(back, 0.1, (0, 0, -0.03), wood(4, '#2b170c', '#5a3218', 'x', 0.45, 0.35), 0.02)
    letters = unary_union([a for (c, _), a in zip(got, areas) if c in 'Lumin'] + [a for (c, _), a in zip(got, areas) if c in 'or'])
    return back, letters


# ---- Bazaar

def bazaar():
    """Letters of ivory with an edge of brass, let into a board of lacquer, and the bowl of
    saffron for the "o"."""
    import baskets
    from vessels import lit
    lit(('#fff0d8', '#6b3a1c'), strength=0.72, sun=2.7, soft=9)
    f = font('rakkas/Rakkas-Regular.ttf')
    got = word(f, 'Luminor', 0.03)
    gilt = brass('#f0b043', 0.27)
    ivory_ = mat('ivory letters', lambda: paint('#ead3a4', rough=0.34, coat=0.5))
    areas = []
    for c, a in got:
        if c == 'o':
            x0, y0, x1, y1 = a.bounds
            at, r = ((x0 + x1) / 2, (y0 + y1) / 2 + 0.005), 0.60 * (y1 - y0)
            areas.append(circle(r, *at))
            bowl = baskets.vessel('wild')
            copied(bowl.made + bowl.filled, Matrix.Translation((*at, 0.02)) @ Matrix.Scale(r, 4))
            continue
        areas.append(a)
        solid(a.buffer(0.016), 0.075, (0, 0, 0.06), gilt, 0.012)
        solid(a.buffer(-0.006), 0.105, (0, 0, 0.06), ivory_, 0.012)
    whole = unary_union(areas)
    back = whole.buffer(0.085, 24).buffer(-0.03).buffer(0.02)
    back = unary_union([Polygon(p.exterior) for p in parts(back)])
    solid(back, 0.07, (0, 0, -0.03), gilt, 0.018)
    solid(back.buffer(-0.018), 0.09, (0, 0, -0.03), paint('#33052a', rough=0.45, coat=0.4), 0.012)
    return back, whole
