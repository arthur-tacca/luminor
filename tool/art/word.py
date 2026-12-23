"""The name of the game as it is in Homespun, sewn: every letter is cut out of
another cotton and stuffed. The dot of the "i" is the ball of golden wool,
whose thread runs on under the word to a needle.
"""
import math
import os

import bpy
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont

from buttons import wool
from cloth import *
from kit import *

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'looks', 'homespun', 'grandstander-extrabold.ttf')

# The cotton of each letter, how far it is turned and how far it is up.
LETTERS = [
    ('L', ('#d9634f', '#f0a08c', 'dots', 0.11), -4, 0.0),
    ('u', ('#e39a3a', '#f3c27a', 'stripes', 0.09), 3, -0.012),
    ('m', ('#3f8f8c', '#7fbdb6', 'checks', 0.12), -2, 0.012),
    ('\u0131', ('#c9587c', '#ea9db4', 'plain', 0.1), 2, 0.0),
    ('n', ('#7a9a4a', '#a9c27c', 'dots', 0.1), -3, 0.01),
    ('o', ('#7f5c94', '#b394c4', 'stripes', 0.09), 4, -0.01),
    ('r', ('#c9694a', '#e6a184', 'checks', 0.11), -4, 0.008),
]


def _outlines(font, letter, size):
    """The lines round a letter, each a run of points, and how wide it is."""
    glyphs = font.getGlyphSet()
    name = font.getBestCmap()[ord(letter)]
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    k = size / font['head'].unitsPerEm
    lines, line = [], []
    for what, args in pen.value:
        if what == 'moveTo':
            line = [args[0]]
        elif what == 'lineTo':
            a, b = line[-1], args[0]
            line += [(a[0] + (b[0] - a[0]) * i / 6, a[1] + (b[1] - a[1]) * i / 6) for i in range(1, 7)]
        elif what == 'qCurveTo':
            points = list(args)
            while len(points) > 1:
                c = points.pop(0)
                end = points[0] if len(points) == 1 else ((c[0] + points[0][0]) / 2, (c[1] + points[0][1]) / 2)
                a = line[-1]
                line += [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * c[0] + t * t * end[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * c[1] + t * t * end[1]) for t in (i / 6 for i in range(1, 7))]
                if len(points) == 1:
                    points.pop(0)
        elif what in ('closePath', 'endPath'):
            clean = [line[0]]
            for p in line[1:]:
                if math.hypot(p[0] - clean[-1][0], p[1] - clean[-1][1]) > 2:
                    clean.append(p)
            if math.hypot(clean[0][0] - clean[-1][0], clean[0][1] - clean[-1][1]) < 2:
                clean.pop()
            lines.append([(x * k, y * k) for x, y in clean])
    return lines, glyphs[name].width * k


def _turned(points):
    return sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in zip(points, points[1:] + points[:1])) / 2


def word():
    """Lies in the plane, its left end at 0. Gives how wide it is."""
    font = TTFont(FONT)
    x = 0.0
    dot = None
    for letter, (ground, second, pattern, size), turn, up in LETTERS:
        lines, wide = _outlines(font, letter, 1.0)
        lines.sort(key=lambda p: -abs(_turned(p)))
        rim, holes = lines[0], lines[1:]
        rim = rim if _turned(rim) > 0 else rim[::-1]
        holes = [h if _turned(h) < 0 else h[::-1] for h in holes]
        middle = wide / 2
        shift = lambda points: [(px - middle, py - 0.3) for px, py in points]
        rim, holes = shift(rim), [shift(h) for h in holes]
        parts = [
            # What shows at the seam, then the letter itself.
            slab(rim, 0.05, mat=felt('#fff8ea'), round=0.015, holes=holes),
            stuffed(rim, 0.17, printed(ground, second, pattern, size, turn=(0, 90, 45)[len(letter + pattern) % 3]), fine=0.0125, soft_=16, holes=holes),
        ]
        parts += blanket(rim, thread('#fff8ea'), z=0.075, deep=0.045, gap=0.062, thick=0.0085)
        for h in holes:
            parts += blanket(h, thread('#fff8ea'), z=0.075, deep=0.045, gap=0.062, thick=0.0085)
        group(parts, at=(x + middle, 0.3 + up, 0), turn=(0, 0, turn))
        if letter == '\u0131':
            dot = x + middle
        x += wide + 0.012
    g = wool(r=0.118, tail=False)
    g.location = (dot + 0.004, 0.72, 0.12)
    # Its thread goes down behind the word, and on under it in stitches.
    gold = yarn('#f0a818')
    twine(eased([(dot + 0.1, 0.7, 0.03), (dot + 0.2, 0.6, -0.02), (dot + 0.14, 0.3, -0.04), (dot - 0.1, 0.05, -0.04), (dot - 0.5, -0.1, -0.02), (0.16, -0.09, 0.0), (0.02, -0.13, 0.0), (0.1, -0.2, 0.01), (0.24, -0.185, 0.01)], 3), 0.014, gold)
    count = 11
    start, end = 0.3, x - 0.42
    for i in range(count):
        x0 = start + (end - start) * i / count
        x1 = x0 + (end - start) / count * 0.62
        wave = lambda q: -0.185 + 0.02 * math.sin(q * 5)
        twine([(x0, wave(x0), -0.01), (x0 + 0.02, wave(x0 + 0.02), 0.012), ((x0 + x1) / 2, wave((x0 + x1) / 2), 0.016), (x1 - 0.02, wave(x1 - 0.02), 0.012), (x1, wave(x1), -0.01)], 0.014, gold)
    y = -0.185 + 0.02 * math.sin(end * 5)
    twine(eased([(end, y, 0.0), (end + 0.08, y - 0.012, 0.02), (end + 0.17, y + 0.012, 0.035)], 2), 0.014, gold)
    steel = metal('#dfe3ea', 0.2)
    needle = [(0, 0.012), (0.03, 0.02), (0.1, 0.018), (0.26, 0.009), (0.36, 0.0), (0.26, -0.009), (0.1, -0.018), (0.03, -0.02), (0, -0.012)]
    slab([(end + 0.14 + px, y + 0.008 + py + 0.12 * px) for px, py in needle][::-1], 0.022, at=(0, 0, 0.03), mat=steel, round=0.009)
    return x


def stage(wide):
    bpy.context.scene.view_settings.exposure = 0.15
    world('#ffffff', '#e2d6bc', 0.8)
    area((wide / 2 - 3, 3.2, 4.5), (wide / 2, 0.3, 0), 1.6, 250, '#fff2dc')
    area((wide / 2 + 3, -3.0, 3.0), (wide / 2, 0.3, 0), 2.4, 30, '#dbe8ff')
    bpy.ops.mesh.primitive_plane_add(size=12, location=(wide / 2, 0.3, -0.04))
    bpy.context.object.is_shadow_catcher = True
    camera((wide / 2, 0.29, 9), (wide / 2, 0.29, 0), ortho=wide + 0.36)
