"""The buttons of Homespun: one for each resource, in its shape and colour,
sewn on with thread, and the ball of golden wool that stands for any of them.
Each lies in the plane, facing up, about one unit from its middle to its
furthest point.
"""
import math
import random

from mathutils import Matrix, Vector

from cloth import *
from kit import *
from leds import TILT, outline

# What a button is of, its rim, the thread that it is sewn on with, and the
# holes that go through it.
BUTTONS = {
    'white': ('#ece8df', '#fbfaf5', '#5478b0', [(0, 0.2), (-0.17, -0.1), (0.17, -0.1)]),
    'blue': ('#0d45c4', '#2a6cf0', '#eaf2ff', [(-0.24, 0), (0.24, 0)]),
    'green': ('#07702a', '#169a41', '#f0ffe6', [(-0.19, 0.13), (0.19, 0.13), (-0.19, -0.13), (0.19, -0.13)]),
    'red': ('#b80c18', '#e4222d', '#fff0e2', [(-0.17, 0.17), (0.17, 0.17), (-0.17, -0.17), (0.17, -0.17)]),
    'black': ('#0b0c10', '#1e2027', '#f4f1ea', [(-0.24, 0), (0.24, 0)]),
}


def _circle(x, y, r, steps=28):
    return [(x + r * math.cos(i * math.tau / steps), y + r * math.sin(i * math.tau / steps)) for i in range(steps)]


def button(kind, tilt=True):
    body, rim, cotton, holes = BUTTONS[kind]
    pearl = 380 if kind == 'white' else 0
    base, edge = plastic(body, pearl=pearl), plastic(rim, pearl=pearl)
    r = 0.085
    cut = [_circle(x, y, r)[::-1] for x, y in holes]
    parts = [
        # Hollowed out a little, with a round edge.
        slab(outline(kind, 0.05), 0.15, at=(0, 0, 0.0), mat=base, round=0.03, holes=cut),
        slab(outline(kind), 0.24, at=(0, 0, 0.0), mat=edge, round=0.085, holes=[outline(kind, 0.17)[::-1]], segments=8),
        # What is seen through the holes.
        slab(outline(kind, 0.2), 0.02, at=(0, 0, 0.0), mat=paint('#1c1712', rough=1, coat=0), round=0.002),
    ]
    white = thread(cotton)

    def over(a, b, wide=0.0):
        (x1, y1), (x2, y2) = a, b
        d = math.hypot(x2 - x1, y2 - y1)
        nx, ny = -(y2 - y1) / d * wide, (x2 - x1) / d * wide
        line = [(x1 + nx, y1 + ny, 0.05)]
        for k in range(1, 6):
            t = k / 6
            line.append((x1 + (x2 - x1) * t + nx, y1 + (y2 - y1) * t + ny, 0.17 + 0.05 * math.sin(math.pi * t)))
        line.append((x2 + nx, y2 + ny, 0.05))
        return twine(line, 0.034, white)

    if len(holes) == 2:
        for wide in (-0.036, 0.036):
            parts += over(*holes, wide)
    elif len(holes) == 3:
        for i in range(3):
            parts += over(holes[i], holes[(i + 1) % 3])
    elif kind == 'red':
        parts += over(holes[0], holes[3]) + over(holes[1], holes[2])
    else:
        parts += over(holes[0], holes[1]) + over(holes[2], holes[3])
    return group(parts, turn=(0, 0, -TILT[kind] if tilt else 0))


def wool(colour='#f0a818', dark='#d98a10', r=0.72, seed=4, tail=True):
    """A ball of wool, wound this way and that."""
    rand = random.Random(seed)
    shades = [thread(c) for c in (colour, '#f7bb35', dark)]
    parts = [ball(r * 0.93, at=(0, 0, 0), mat=felt(dark))]
    thick = 0.043
    # The last windings lie on top, each a few threads side by side.
    ways = [(20, -35), (-50, 20), (75, 30), (-15, 62), (50, -15), (110, 40), (-80, -30)]
    for turn_, (about, tilt_) in enumerate(ways):
        n = Matrix.Rotation(math.radians(about), 3, 'Z') @ Matrix.Rotation(math.radians(tilt_ + 90), 3, 'X') @ Vector((0, 0, 1))
        u = n.orthogonal().normalized()
        v = n.cross(u)
        count = 11 if turn_ < 5 else 7
        for i in range(count):
            off = (i - (count - 1) / 2) * thick * 1.75 + rand.uniform(-0.2, 0.2) * thick
            big = r * (0.955 + 0.013 * turn_)
            rr = math.sqrt(max(0.0, big * big - off * off))
            start = rand.uniform(0, math.tau)
            line = [tuple(n * off + (u * math.cos(start + k * math.tau / 40) + v * math.sin(start + k * math.tau / 40)) * rr) for k in range(40)]
            parts += twine(line, thick, rand.choice(shades[:2] if turn_ > 2 else shades), closed=True, turns=round(rr * 60))
    if tail:
        line = [(r * 0.72, -r * 0.55, -r * 0.35), (r * 1.05, -r * 0.75, -r * 0.8), (r * 1.2, -r * 0.45, -r * 0.9), (r * 1.28, -r * 0.05, -r * 0.92), (r * 1.18, r * 0.3, -r * 0.92)]
        soft = []
        for i in range(len(line) - 1):
            for k in range(6):
                t = k / 6
                soft.append(tuple(a + (b - a) * t for a, b in zip(line[i], line[i + 1])))
        parts += twine(soft, thick, shades[0])
    return group(parts)


def by_day():
    """Daylight from a window at the upper left."""
    world('#ffffff', '#d8c4a4', 0.62)
    area((-3, 4, 6), (0, 0, 0), 2.2, 330, '#fff4e2')
    area((4, -2, 4), (0, 0, 0), 3, 30, '#cfe0ff')


# The felt under each, the thread round its edge, and the cloth in the middle.
ROUNDS = {
    'white': ('#f1ece0', '#7f93b8', '#8c97ab'),
    'blue': ('#2456b8', '#dbe8ff', '#efe4cd'),
    'green': ('#1b7a3d', '#ddf5d4', '#efe4cd'),
    'red': ('#c02630', '#ffe3d4', '#efe4cd'),
    'black': ('#26272d', '#f2ede2', '#efe4cd'),
    'wild': ('#e39a1a', '#fff3cf', '#fbf3df'),
}


def round_(kind):
    """What a token is under its button: a round of felt, sewn about its edge."""
    below, cotton, middle = ROUNDS[kind]
    slab(_circle(0, 0, 1.0, 96), 0.12, at=(0, 0, -0.12), mat=felt(below), round=0.05)
    blanket(_circle(0, 0, 0.985, 120), thread(cotton), z=0.0, deep=0.17, gap=0.258, thick=0.02)
    slab(_circle(0, 0, 0.74, 96), 0.05, at=(0, 0, -0.01), mat=felt(middle), round=0.02)
