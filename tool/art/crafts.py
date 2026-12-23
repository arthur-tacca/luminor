"""The pictures on the fronts of Homespun's cards, sewn and lying on the felt of
the card. What they show grows with the tier: what buttons are sewn on with,
then clothes that have one on them, and then whole toys.

Each is a function that lays the picture out in the plane, about the middle
and one unit to every side of it, seen from above, in the colours of a
resource and with its button in it.
"""
import math
import random

import bpy

from buttons import button
from cloth import *
from kit import *


class Shades:
    """The colours of a picture: all of them shades of the one resource."""
    def __init__(self, kind):
        self.kind = kind
        # What the card is of, then what lies on it, from pale to deep, and the
        # thread that it is sewn with.
        self.ground, self.pale, self.light, self.main, self.deep, self.cotton = {
            'white': ('#e9e2d3', '#fffdf7', '#f7f1e4', '#cfc6b4', '#8f8a86', '#7d8fb2'),
            'blue': ('#2c5fc0', '#c9dcff', '#6f9cf0', '#3f74d6', '#1c418f', '#eaf2ff'),
            'green': ('#2f9553', '#cdf0cd', '#74c88b', '#46ab67', '#155a2e', '#eefbe6'),
            'red': ('#bb2c32', '#ffd6c8', '#ee7f78', '#d84a4a', '#7a1820', '#fff0e4'),
            'black': ('#35363d', '#c9c7c4', '#85868f', '#54565f', '#1d1e23', '#f4efe4'),
        }[kind]


def sewn_on(t, at, size, lift=0.1):
    """The button, sewn on to whatever is there."""
    g = button(t.kind)
    g.scale = (size,) * 3
    g.location = (*at, lift)
    return g


def moved(points, by=(0, 0), size=1.0, turn=0.0):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    return [(by[0] + size * (x * c - y * s), by[1] + size * (x * s + y * c)) for x, y in points]


def wound(line, thick, mat, plies=3):
    return twine(eased(line, 3), thick, mat, plies=plies)


# ---- the first tier: what a button is sewn on with

def needle(t):
    steel = metal('#e9e6e0', 0.22)
    cotton = yarn(t.pale if t.kind != 'white' else '#8fa3c8')
    # From the button round and through the eye of the needle.
    wound([(-0.12, -0.36, 0.3), (0.2, -0.1, 0.12), (0.72, -0.28, 0.06), (0.86, -0.72, 0.06), (0.4, -0.95, 0.06), (-0.2, -0.86, 0.06), (-0.66, -0.4, 0.06),
           (-0.62, 0.12, 0.06), (-0.2, 0.34, 0.06), (0.12, 0.14, 0.06), (0.34, 0.24, 0.1), (0.5, 0.5, 0.2)], 0.042, cotton)
    wound([(0.5, 0.5, 0.2), (0.62, 0.72, 0.1), (0.5, 0.96, 0.06), (0.2, 1.0, 0.06)], 0.042, cotton)
    # The eye is at the lower end of it, and its point towards the corner.
    at, way = (0.42, 0.38), 52
    shaft = [(-0.16, 0.0), (-0.13, 0.05), (0.0, 0.066), (0.2, 0.06), (0.75, 0.034), (1.02, 0.0), (0.75, -0.034), (0.2, -0.06), (0.0, -0.066), (-0.13, -0.05)]
    eye = [(-0.08, 0.012), (0.1, 0.022), (0.1, -0.022), (-0.08, -0.012)]
    slab(moved(shaft, at, 1.0, way)[::-1], 0.07, at=(0, 0, 0.13), mat=steel, round=0.03, holes=[moved(eye, at, 1.0, way)])
    sewn_on(t, (-0.1, -0.36), 0.6, 0.06)


def spool(t):
    wood = paint({'white': '#d9c39c', 'blue': '#a9c2ee', 'green': '#a9d8b2', 'red': '#f2b7a6', 'black': '#a8a29a'}[t.kind], rough=0.55, coat=0.2)
    parts = []
    for i in range(17):
        x = -0.4 + 0.05 * i
        r = 0.43 + 0.05 * math.sin(math.pi * i / 16) + 0.008 * (i % 2)
        parts.append(ring(r, 0.033, at=(x, 0, 0.5), mat=yarn(t.light if t.kind != 'white' else '#9fb0cf'), turn=(0, 90 + (3 if i % 2 else -2), 0)))
    parts.append(rod(0.4, 0.9, at=(0, 0, 0.5), mat=yarn(t.main), turn=(0, 90, 0)))
    for s in (-1, 1):
        parts.append(rod(0.6, 0.17, at=(s * 0.52, 0, 0.5), mat=wood, turn=(0, 90, 0), round=0.05))
    group(parts, at=(0.08, 0.3, 0.02), turn=(0, 0, 24))
    # From the spool round and under the button.
    wound([(0.02, -0.1, 0.55), (0.2, -0.3, 0.1), (0.66, -0.34, 0.05), (0.86, -0.7, 0.05), (0.5, -0.98, 0.05), (0.1, -0.86, 0.05), (-0.06, -0.7, 0.05)], 0.04, yarn(t.light if t.kind != 'white' else '#9fb0cf'))
    sewn_on(t, (-0.14, -0.56), 0.46, 0.12)


def scissors(t):
    steel = metal({'white': '#c9ced8', 'blue': '#c3d3f2', 'green': '#c4e2cb', 'red': '#f0ccc4', 'black': '#b9bac0'}[t.kind], 0.3)
    grip = plastic(t.pale if t.kind != 'white' else '#8b9cbf', rough=0.25)
    for s in (-1, 1):
        a = s * 19
        # Straight where it cuts, and round to the point on the other side.
        blade = [(-0.09, -0.28), (0.075, -0.28), (0.11, 0.05), (0.09, 1.04), (0.066, 1.04), (0.02, 0.9), (-0.04, 0.66), (-0.09, 0.36), (-0.11, 0.08)]
        o = slab(blade if s > 0 else [(-x, y) for x, y in blade][::-1], 0.07, mat=steel, round=0.02)
        loop = [(0.21 * math.cos(math.radians(i * 7.5)), 0.27 * math.sin(math.radians(i * 7.5)), 0.06) for i in range(48)]
        bow_ = tube([(x * 1.02 + -s * 0.13, y - 0.62, z) for x, y, z in loop], 0.075, grip, closed=True)
        neck = tube([(0, -0.22, 0.05), (-s * 0.03, -0.3, 0.05), (-s * 0.07, -0.4, 0.06)], 0.085, grip)
        group([o, bow_, neck], at=(0.1, -0.02, 0.05 + 0.08 * (s > 0)), turn=(0, 0, -a - 24))
    # What the two of them turn on is the button.
    sewn_on(t, (0.08, 0.02), 0.36, 0.22)


def cushion(t):
    r = 0.78
    ball(r, at=(0.04, -0.08, 0.1), mat=felt(t.light if t.kind != 'white' else t.pale), scale=(1, 1, 0.52))
    cotton = yarn(t.cotton)
    for i in range(8):
        a = math.radians(22 + i * 45)
        line = []
        for k in range(12):
            # From under the edge of the button, not from its holes.
            q = math.radians(16 + k * 7)
            line.append((0.04 + (r + 0.004) * math.sin(q) * math.cos(a), -0.08 + (r + 0.004) * math.sin(q) * math.sin(a), 0.1 + 0.52 * (r + 0.004) * math.cos(q)))
        twine(line, 0.03, cotton)
    heads = [(62, 0.55, 0.34), (98, 0.5, 0.42), (22, 0.6, 0.36), (140, 0.62, 0.3), (-20, 0.62, 0.32)]
    for i, (a, out_, long) in enumerate(heads):
        a = math.radians(a)
        x0, y0 = 0.04 + out_ * math.cos(a), -0.08 + out_ * math.sin(a)
        x1, y1 = x0 + long * math.cos(a), y0 + long * math.sin(a)
        tube([(x0, y0, 0.3), (x1, y1, 0.62)], 0.017, metal('#e9e6e0', 0.25), smooth=False)
        ball(0.085, at=(x1, y1, 0.64), mat=plastic([t.pale, t.deep, t.main][i % 3], rough=0.15))
    sewn_on(t, (0.04, -0.08), 0.4, 0.51)


# ---- the second: what buttons are on

def _ribs(points, mat, thick=0.045, z=0.1):
    return [tube([(a[0], a[1], z), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + thick * 0.5), (b[0], b[1], z)], thick, mat) for a, b in points]


def _in(points):
    def inside(x, y):
        odd = False
        for (x1, y1), (x2, y2) in zip(points, points[1:] + points[:1]):
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                odd = not odd
        return odd
    return inside


def _wools(t):
    """What is knitted is of three shades."""
    if t.kind == 'white':
        return yarn('#f6efe0'), yarn('#9fb0cf'), yarn('#d9cfbd')
    return yarn(t.light), yarn(t.pale), yarn(t.main)


def mitten(t):
    main, pale, dark = _wools(t)
    hand = soft([(-0.44, -0.42), (0.4, -0.42), (0.46, 0.1), (0.42, 0.62), (0.16, 0.92), (-0.14, 0.92), (-0.4, 0.62), (-0.46, 0.18)], 3)
    thumb = soft([(0.3, -0.36), (0.62, -0.1), (0.86, 0.2), (0.78, 0.42), (0.58, 0.36), (0.38, 0.1)], 3)
    in_hand, in_thumb = _in(hand), _in(thumb)
    parts = [slab(hand, 0.09, mat=felt(t.main), round=0.03), slab(thumb, 0.08, mat=felt(t.main), round=0.03)]

    def inside(x, y):
        return in_hand(x, y) or in_thumb(x, y)

    def lift(x, y):
        # Fuller in the middle, as if there were a hand in it.
        return 0.09 + 0.1 * max(0.0, 1 - (x / 0.5) ** 2 - ((y - 0.2) / 0.85) ** 2) if in_hand(x, y) else 0.09

    def colour(col, row):
        if 5 <= row <= 9 and (row in (5, 9) or (col + row) % 2 == 0):
            return pale
        return main
    parts += knitted(9, 11, 0.115, 0.092, inside, colour, lift=lift)
    parts += _ribs([((-0.42 + i * 0.105, -0.36), (-0.42 + i * 0.105, -0.76)) for i in range(9)], pale if t.kind != 'white' else dark, 0.058, 0.12)
    group(parts, at=(-0.08, -0.04, 0), turn=(0, 0, 14), scale=0.98)
    sewn_on(t, (-0.02, -0.02), 0.36, 0.26)


def hat(t):
    main, pale, dark = _wools(t)
    dome = soft([(-0.72, -0.34), (0.72, -0.34), (0.7, 0.1), (0.46, 0.5), (0.12, 0.68), (-0.12, 0.68), (-0.46, 0.5), (-0.7, 0.1)], 3)
    parts = [slab(dome, 0.1, mat=felt(t.main), round=0.03)]
    in_dome = _in(dome)

    def lift(x, y):
        return 0.1 + 0.22 * max(0.0, 1 - (x / 0.8) ** 2 - ((y - 0.05) / 0.8) ** 2)

    def colour(col, row):
        if row in (-2, 6) or (row in (-1, 5) and col % 2 == 0):
            return pale
        return main
    parts += knitted(8, 9, 0.12, 0.095, in_dome, colour, lift=lift)
    parts += _ribs([((-0.72 + i * 0.12, -0.24), (-0.74 + i * 0.123, -0.62)) for i in range(13)], pale if t.kind != 'white' else dark, 0.066, 0.16)
    o = ball(0.24, at=(0.0, 0.8, 0.2))
    o.data.materials.append(felt(t.pale))
    fur(o, t.pale if t.kind != 'white' else '#fffdf7', long=0.11, count=1500, children=16, clump=0.4, rough=0.12, root=0.92)
    parts.append(o)
    group(parts, at=(0.06, -0.08, 0), turn=(0, 0, -12), scale=0.98)
    sewn_on(t, (0.08, 0), 0.38, 0.34)


def cardigan(t):
    main, pale, dark = _wools(t)
    body = [(-0.45, -0.8), (0.45, -0.8), (0.53, -0.7), (0.54, -0.5), (0.54, 0.34), (0.34, 0.66), (0.18, 0.7), (0.0, 0.3), (-0.18, 0.7), (-0.34, 0.66), (-0.54, 0.34), (-0.54, -0.5), (-0.53, -0.7)]
    parts = [slab(soft(body, 2), 0.1, mat=felt(t.main), round=0.03)]
    inside = _in(soft(body, 1))
    sleeves = []
    for s in (-1, 1):
        arm = [(s * 0.36, 0.64), (s * 0.62, 0.42), (s * 0.98, -0.42), (s * 0.74, -0.54), (s * 0.5, -0.02)][::s]
        sleeves.append(_in(soft(arm, 1)))
        parts.append(slab(soft(arm, 2), 0.09, mat=felt(t.main), round=0.03))
        # The cuff.
        parts += _ribs([((s * (0.71 + i * 0.062), -0.44 + 0.028 * i), (s * (0.755 + i * 0.062), -0.6 + 0.03 * i)) for i in range(5)], pale if t.kind != 'white' else dark, 0.036, 0.1)

    def colour(col, row):
        if row in (2, 6) or (3 <= row <= 5 and (abs(col) + row) % 3 == 0):
            return pale
        return main
    parts += knitted(11, 11, 0.092, 0.075, lambda x, y: inside(x, y) or any(f(x, y) for f in sleeves), colour,
                     lift=lambda x, y: 0.1 + (0.07 * max(0.0, 1 - (x / 0.55) ** 2) if inside(x, y) else 0.0))
    # Where it is done up, and the ribs round the foot of it.
    band = pale if t.kind != 'white' else dark
    for x in (-0.035, 0.035):
        parts.append(tube([(x, -0.84, 0.2), (x, -0.2, 0.21), (x, 0.28, 0.2)], 0.034, band))
        parts.append(tube([(x, 0.26, 0.2), (x * 3.4, 0.48, 0.2), (x * 5.8, 0.72, 0.18)], 0.034, band))
    parts += _ribs([((-0.48 + i * 0.08, -0.72), (-0.48 + i * 0.08, -0.88)) for i in range(13)], band, 0.044, 0.12)
    group(parts, at=(0.0, 0.0, 0), turn=(0, 0, 6), scale=1.0)
    sewn_on(t, (0.03, -0.28), 0.34, 0.25)


def boot(t):
    leg = soft([(-0.36, 0.86), (0.3, 0.86), (0.28, 0.0), (0.62, -0.22), (0.86, -0.5), (0.74, -0.76), (0.1, -0.8), (-0.42, -0.76), (-0.46, -0.3), (-0.36, 0.1)][::-1], 3)
    skin = felt(t.light if t.kind != 'white' else t.pale)
    parts = [stuffed(leg, 0.26, skin, soft_=16)]
    # Its sole, and the thread that it is sewn on with.
    sole = soft([(-0.5, -0.66), (-0.48, -0.9), (0.2, -0.93), (0.84, -0.9), (1.0, -0.74), (0.9, -0.54), (0.6, -0.68), (0.1, -0.72)], 2)
    parts.append(slab(sole, 0.3, mat=felt(t.deep), round=0.045))
    parts += running([(-0.44, -0.62), (0.1, -0.66), (0.62, -0.62), (0.8, -0.52)], thread(t.cotton), z=0.27, long=0.09, gap=0.07, thick=0.02, closed=False)
    # Fur round the top of it.
    for i in range(6):
        o = ball(0.16, at=(-0.36 + i * 0.132, 0.84, 0.16))
        o.data.materials.append(felt(t.pale))
        fur(o, t.pale if t.kind != 'white' else '#fffdf7', long=0.09, count=620, children=14, clump=0.4, rough=0.12, seed=i, root=0.92)
        parts.append(o)
    # A strap over it, for the button.
    strap = soft([(-0.44, 0.0), (0.34, 0.02), (0.34, 0.26), (-0.42, 0.24)], 1)
    parts.append(slab(strap, 0.06, at=(0, 0, 0.27), mat=felt(t.main if t.kind != 'white' else '#9fb0cf'), round=0.02))
    parts += running(moved(strap, (0.0, 0.0), 0.88), thread(t.cotton), z=0.335, long=0.07, gap=0.055, thick=0.014)
    group(parts, at=(-0.12, 0.0, 0), turn=(0, 0, 5), scale=0.98)
    sewn_on(t, (-0.14, 0.13), 0.34, 0.35)


# ---- the third: whole toys

def _plush(t, radius, at, scale=(1, 1, 1), colour=None, long=0.05, seed=1, turn=(0, 0, 0)):
    colour = colour or (t.light if t.kind != 'white' else '#fbf5e8')
    o = ball(radius, at=at, scale=scale, turn=turn)
    o.data.materials.append(felt(colour))
    size = radius * radius * (scale[0] * scale[1] + scale[1] * scale[2] + scale[0] * scale[2]) / 3
    return fur(o, colour, long=long, count=int(9500 * size) + 260, seed=seed, children=10, root=0.8 if t.kind == 'white' else 0.66)


def _eye(at, r, colour='#17151b'):
    return ball(r, at=at, mat=plastic(colour, rough=0.08), scale=(1, 1, 0.6))


def teddy(t):
    """Sitting, its feet towards whoever looks."""
    pale = t.pale if t.kind != 'white' else '#d8cdb9'
    for s in (-1, 1):
        _plush(t, 0.2, (s * 0.36, 0.86, 0.12), (1, 1, 0.6), seed=2)
        _plush(t, 0.115, (s * 0.36, 0.86, 0.22), (1, 1, 0.5), colour=pale, long=0.02, seed=3)
        _plush(t, 0.2, (s * 0.58, -0.02, 0.16), (0.85, 1.5, 0.8), seed=4, turn=(0, 0, s * 36))
        _plush(t, 0.27, (s * 0.44, -0.72, 0.24), (1, 1.08, 0.85), seed=5)
        _plush(t, 0.17, (s * 0.46, -0.76, 0.43), (1, 1.05, 0.4), colour=pale, long=0.02, seed=6)
    _plush(t, 0.5, (0, -0.28, 0.14), (1, 1.05, 0.72), seed=7)
    _plush(t, 0.46, (0, 0.52, 0.34), (1.08, 0.94, 0.8), seed=8)
    _plush(t, 0.2, (0, 0.42, 0.66), (1.1, 0.85, 0.7), colour=pale, long=0.025, seed=9)
    ball(0.065, at=(0, 0.49, 0.83), mat=paint('#2a1a18', rough=0.3, coat=0.7), scale=(1.3, 0.9, 0.6))
    for s in (-1, 1):
        _eye((s * 0.18, 0.64, 0.68), 0.06)
        twine([(0, 0.44, 0.82), (s * 0.04, 0.36, 0.81), (s * 0.1, 0.35, 0.78)], 0.016, thread('#2a1a18'))
    sewn_on(t, (0, -0.24), 0.36, 0.5)


def whale(t):
    pale = t.pale if t.kind != 'white' else '#fffdf7'
    body = soft([(-0.82, -0.1), (-0.78, 0.26), (-0.4, 0.5), (0.1, 0.42), (0.46, 0.12), (0.66, 0.16), (0.72, 0.46), (0.94, 0.52), (0.94, 0.2), (0.8, -0.12), (0.5, -0.5), (0.0, -0.68), (-0.5, -0.62)][::-1], 3)
    tail = soft([(0.66, 0.2), (0.52, 0.66), (0.7, 0.74), (0.84, 0.5), (1.0, 0.72), (1.16, 0.6), (0.94, 0.2)][::-1], 3)
    main = felt(t.light if t.kind != 'white' else '#dcd3c2')
    parts = [stuffed(body, 0.36, main, soft_=22), stuffed(tail, 0.2, main, soft_=10)]
    belly = soft([(-0.78, -0.12), (-0.3, -0.24), (0.2, -0.24), (0.6, -0.18), (0.46, -0.48), (0.0, -0.64), (-0.48, -0.58), (-0.74, -0.36)][::-1], 3)
    parts.append(slab(belly, 0.05, at=(0, 0, 0.33), mat=felt(pale), round=0.02))
    for i in range(5):
        x = -0.52 + i * 0.22
        parts += running([(x, -0.52 + 0.02 * abs(i - 2)), (x + 0.03, -0.3)], thread(t.main), z=0.38, long=0.07, gap=0.045, thick=0.016, closed=False)
    fin = soft([(-0.06, -0.16), (0.2, -0.14), (0.28, -0.44), (0.08, -0.4)][::-1], 3)
    parts.append(slab(fin, 0.07, at=(0, 0, 0.38), mat=felt(t.main), round=0.03))
    # What it blows is wool.
    wool_ = yarn(pale)
    for s, far in ((-1, 0.3), (1, 0.34)):
        line = [(-0.3, 0.42, 0.24), (-0.3 + s * 0.02, 0.7, 0.16), (-0.3 + s * far * 0.6, 0.98, 0.1), (-0.3 + s * far * 1.25, 0.86, 0.08), (-0.3 + s * far * 1.05, 0.68, 0.08), (-0.3 + s * far * 0.8, 0.78, 0.08)]
        parts += wound(line, 0.045, wool_)
    parts += twine(eased([(-0.74, -0.03, 0.34), (-0.62, -0.13, 0.4), (-0.42, -0.14, 0.41), (-0.3, -0.05, 0.4)], 2), 0.022, thread(t.deep))
    group(parts, at=(-0.02, -0.06, 0), turn=(0, 0, -4))
    sewn_on(t, (-0.34, 0.18), 0.3, 0.38)


def balloon(t):
    pale = t.pale if t.kind != 'white' else '#fffdf7'
    other = {'white': '#9fb0cf'}.get(t.kind, t.main)
    # Five strips of cloth, seen side by side.
    for i, w in enumerate((1.0, 0.62, 0.24)):
        ball(0.72, at=(0, 0.28, 0.18), mat=felt([other, pale, other][i] if t.kind != 'white' else [pale, other, pale][i]), scale=(w, 1.02, 0.52 + 0.05 * i))
    # A thread along each seam.
    for w in (0.62, 0.24):
        for s in (-1, 1):
            seam = []
            for a in range(-84, 85, 14):
                x, y = s * 0.722 * w * math.cos(math.radians(a)), 0.735 * math.sin(math.radians(a))
                seam.append((x, y + 0.28, 0.2 + 0.4 * math.sqrt(max(0, 1 - (x / 0.72) ** 2 - (y / 0.735) ** 2))))
            twine(seam, 0.018, thread(t.cotton))
    # The ropes, and a basket with somebody in it.
    for x0, x1 in ((-0.44, -0.2), (-0.15, -0.08), (0.15, 0.08), (0.44, 0.2)):
        tube([(x0, 0.3 - math.sqrt(0.72 ** 2 - x0 ** 2), 0.18), (x1, -0.72, 0.16)], 0.015, thread(t.cotton), smooth=False)
    straw = yarn({'white': '#c9ab7a', 'black': '#a08c70'}.get(t.kind, '#e2c48e'))
    for i in range(5):
        twine([(-0.2 + 0.012 * i, -0.74 - i * 0.055, 0.12), (0, -0.755 - i * 0.055, 0.2), (0.2 - 0.012 * i, -0.74 - i * 0.055, 0.12)], 0.036, straw, plies=2)
    slab([(-0.19, -0.72), (-0.15, -1.0), (0.15, -1.0), (0.19, -0.72)], 0.12, mat=felt('#8a6a42'), round=0.03)
    for s in (-1, 1):
        ball(0.05, at=(s * 0.055, -0.56, 0.14), mat=felt(pale), scale=(0.7, 1.7, 0.7), turn=(0, 0, -s * 12))
        _eye((s * 0.04, -0.655, 0.24), 0.017)
    ball(0.1, at=(0, -0.66, 0.14), mat=felt(pale))
    sewn_on(t, (0, 0.28), 0.38, 0.58)


def horse(t):
    """On wheels, to be pulled along."""
    pale = t.pale if t.kind != 'white' else '#fffdf7'
    main = felt(t.light if t.kind != 'white' else '#e2d9c8')
    body = soft([(-0.52, -0.46), (-0.32, -0.46), (-0.26, -0.12), (0.26, -0.12), (0.32, -0.46), (0.52, -0.46), (0.56, 0.1), (0.42, 0.3), (0.0, 0.26), (-0.22, 0.34), (-0.34, 0.68), (-0.52, 0.86), (-0.86, 0.66), (-0.96, 0.46), (-0.84, 0.34), (-0.62, 0.4), (-0.6, 0.1)], 3)
    parts = [stuffed(body, 0.32, main, soft_=14)]
    parts += blanket(moved(body, (0, 0), 0.97), thread(t.cotton), z=0.2, deep=0.07, gap=0.1, thick=0.014)
    for x in (-0.44, 0.44):
        parts.append(rod(0.22, 0.12, at=(x, -0.62, 0.2), mat=paint({'white': '#d9c39c', 'black': '#8d8780'}.get(t.kind, t.pale), rough=0.5, coat=0.3), round=0.03))
        parts.append(rod(0.06, 0.06, at=(x, -0.62, 0.29), mat=plastic(t.deep), round=0.02))
    parts.append(slab(_strip((-0.66, -0.52), (0.66, -0.52), 0.07), 0.1, at=(0, 0, 0.12), mat=felt(t.deep), round=0.03))
    # An ear, before the mane.
    ear = soft([(-0.64, 0.68), (-0.62, 0.9), (-0.52, 1.1), (-0.4, 0.9), (-0.42, 0.68)][::-1], 2)
    parts.append(slab(ear, 0.1, at=(0, 0, 0.31), mat=main, round=0.04))
    parts.append(slab(moved(ear, (-0.52 * 0.48, 0.87 * 0.48), 0.52), 0.04, at=(0, 0, 0.4), mat=felt(pale), round=0.015))
    # Its mane and its tail are of wool.
    wool_ = [yarn(c) for c in ((pale, t.main) if t.kind != 'white' else ('#9fb0cf', '#c6d0e2'))]
    rand = random.Random(3)
    for i in range(15):
        k = i / 14
        x, y = -0.46 + 0.3 * k, 0.88 - 0.6 * k
        parts += twine(eased([(x, y, 0.3), (x + 0.12, y + 0.02 - 0.06 * rand.random(), 0.3), (x + 0.2 + 0.08 * rand.random(), y - 0.16, 0.24)], 2), 0.036, wool_[i % 2])
    for i in range(7):
        parts += twine(eased([(0.5, 0.18, 0.22), (0.7 + 0.03 * i, 0.22 - 0.02 * i, 0.2), (0.78 + 0.025 * i, -0.05 - 0.03 * i, 0.12), (0.74 + 0.03 * i, -0.3 + 0.03 * i, 0.1)], 2), 0.036, wool_[i % 2])
    parts.append(slab(soft([(-0.2, 0.3), (0.24, 0.3), (0.26, -0.04), (-0.22, -0.04)][::-1], 2), 0.06, at=(0, 0, 0.29), mat=felt(t.main if t.kind != 'white' else '#9fb0cf'), round=0.025))
    parts.append(_eye((-0.68, 0.58, 0.3), 0.05))
    group(parts, at=(0.02, 0.0, 0), turn=(0, 0, 3), scale=0.98)
    sewn_on(t, (0.05, 0.14), 0.32, 0.35)


def _strip(a, b, wide):
    (x1, y1), (x2, y2) = a, b
    d = math.hypot(x2 - x1, y2 - y1)
    nx, ny = -(y2 - y1) / d * wide / 2, (x2 - x1) / d * wide / 2
    return [(x1 - nx, y1 - ny), (x2 - nx, y2 - ny), (x2 + nx, y2 + ny), (x1 + nx, y1 + ny)]


TIERS = [[needle, spool, scissors, cushion], [mitten, hat, cardigan, boot], [teddy, whale, balloon, horse]]


def stage():
    """Lying on the card in daylight, with its shadow."""
    world('#ffffff', '#d8c4a4', 0.75)
    area((-3, 4, 6), (0, 0, 0), 2.0, 300, '#fff4e2')
    area((4, -2, 4), (0, 0, 0), 3, 30, '#cfe0ff')
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
    camera((0, 0, 8), ortho=2.3)
