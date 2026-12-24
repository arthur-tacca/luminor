"""The pictures on the fronts of the cards. What they show grows with the
tier: a light being made, then a part of a machine that has it in it, and
then a whole machine.

Each is a function that builds the picture in the colours of a resource, about
the middle and one unit to every side of it, seen from in front (-y).
"""
import math
import bpy
from kit import *
from leds import led, outline, SHADES, TILT


class Tones:
    """The colours of a picture: all of them shades of the one resource."""
    def __init__(self, kind):
        self.kind = kind
        self.body, self.light, self.dark, self.steel, self.lamp, self.ground, self.foot = {
            'white': ('#c9d0e2', '#f4f6ff', '#56607c', '#9aa5c0', '#ffffff', '#939fbb', '#566080'),
            'blue': ('#3563c4', '#a9c8ff', '#122560', '#6d8fd6', '#5fc0ff', '#2a53b0', '#13296a'),
            'green': ('#2c8a4c', '#aef0bc', '#0b3a1e', '#68b483', '#6dff8e', '#22753f', '#0c3f20'),
            'red': ('#bb3a3e', '#ffbfb0', '#4c0e15', '#d57d78', '#ff6a50', '#9a2a30', '#4f1118'),
            'black': ('#6b7389', '#cbd2e2', '#262a35', '#949db3', '#e9efff', '#424859', '#15171f'),
            'purple': ('#7038b8', '#d2b2ff', '#2c1056', '#a084d2', '#b46cff', '#57239c', '#270f52'),
        }[kind]

    def main(self, rough=0.35): return paint(self.body, rough=rough, coat=0.5)
    def pale(self, rough=0.35): return paint(self.light, rough=rough, coat=0.5)
    def deep(self, rough=0.45): return paint(self.dark, rough=rough, coat=0.3)
    def bare(self, rough=0.3): return metal(self.steel, rough)
    def lit(self, power=1.6): return dark() if self.kind == 'black' else glow(self.lamp, power)
    def hot(self, power): return dark() if self.kind == 'black' else glow('#ffffff', power)

    def behind(self):
        """What the light itself is set in, for it to stand out."""
        return self.pale() if self.kind == 'black' else self.deep()

    def screen(self):
        """What the eyes of a machine are set in: dark, for them to shine, but
        for those that shine black."""
        return paint('#c9d0e2', rough=0.15, coat=1, glow='#c9d0e2', power=0.35) if self.kind == 'black' else paint('#07080d', rough=0.08, coat=1)


def spill(t, at, power=14, size=0.5):
    """What a light throws on the things round it. The dark that a black one
    throws is laid over the picture afterwards."""
    if t.kind == 'black':
        return None
    d = bpy.data.lights.new('spill', 'POINT')
    d.energy = power * (0.6 if t.kind == 'white' else 1)
    d.color = rgb(t.lamp)[:3]
    d.shadow_soft_size = size
    o = bpy.data.objects.new('spill', d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.visible_camera = False
    return o


def light(t, at, scale=0.5, turn=(90, 0, 0), throw=12, lit=1.0, tilt=True):
    """The light of the resource, facing the viewer unless [turn]ed."""
    g = led(t.kind, tilt=tilt, lit=lit)
    holder = group([g], at=at, turn=turn, scale=scale)
    if throw:
        n = holder.matrix_basis.to_3x3() @ Vector((0, 0, 1))
        spill(t, tuple(Vector(at) + n.normalized() * scale * 1.5), throw)
    return holder


def sparks(t, at, count=9, reach=0.5, size=0.022, seed=3):
    import random
    r = random.Random(seed)
    for _ in range(count):
        a, b, d = r.uniform(0, math.tau), r.uniform(-0.6, 1.3), r.uniform(0.35, 1) * reach
        ball(size * r.uniform(0.6, 1.4), at=(at[0] + math.cos(a) * d, at[1] - 0.2 * d, at[2] + math.sin(a) * d), mat=t.lit(3))


# ---- tier 1: a light is made

def claw(t):
    """A machine sets it down on a belt."""
    box((3.6, 0.9, 0.22), at=(0.3, 0.1, -0.86), mat=t.deep(), round=0.1)
    for i in range(7):
        rod(0.1, 0.94, at=(-1.2 + i * 0.5, 0.1, -0.86), mat=t.bare(), turn=(90, 0, 0), round=0.02)
    box((0.7, 0.62, 0.12), at=(-0.05, 0.05, -0.7), mat=t.main(), round=0.04)
    light(t, (-0.05, -0.02, 0.0), 0.56)
    # Two fingers, the wrist and the arm.
    for s in (-1, 1):
        x = -0.05
        box((0.13, 0.26, 0.62), at=(x + s * 0.66, -0.02, 0.05), mat=t.pale(), round=0.05, turn=(0, s * 6, 0))
        box((0.13, 0.26, 0.6), at=(x + s * 0.5, -0.02, 0.56), mat=t.main(), round=0.05, turn=(0, s * -32, 0))
        rod(0.1, 0.34, at=(x + s * 0.65, -0.02, 0.34), mat=t.bare(), turn=(90, 0, 0), round=0.02)
    rod(0.34, 0.24, at=(-0.05, 0, 0.86), mat=t.bare(), round=0.05)
    rod(0.24, 1.2, at=(-0.05, 0, 1.45), mat=t.main(), round=0.03)
    for i in range(3):
        ring(0.25, 0.04, at=(-0.05, 0, 1.04 + i * 0.13), mat=t.deep())


def weld(t):
    """It is welded to its foot."""
    rod(1.02, 0.16, at=(0, 0, -0.62), mat=t.deep(), round=0.05)
    rod(0.86, 0.14, at=(0, 0, -0.5), mat=t.main(), round=0.04)
    for i in range(12):
        a = i * math.tau / 12
        box((0.16, 0.05, 0.03), at=(0.75 * math.cos(a), 0.75 * math.sin(a), -0.42), mat=t.bare(), round=0.01, turn=(0, 0, math.degrees(a)))
    light(t, (0, 0, -0.42), 0.62, turn=(0, 0, 0), throw=9)
    # The torch comes in from the upper right.
    tip = Vector((0.42, -0.12, -0.2))
    way = Vector((0.62, 0.35, 0.95)).normalized()
    turn = way.to_track_quat('Z', 'Y').to_euler()
    deg = tuple(math.degrees(a) for a in turn)
    def along(d): return tuple(tip + way * d)
    rod(0.012, 0.34, at=along(0.17), mat=t.hot(5), turn=deg, top=0.02)
    rod(0.03, 0.2, at=along(0.4), mat=t.bare(), turn=deg, top=0.09)
    rod(0.12, 0.4, at=along(0.7), mat=t.pale(), turn=deg, round=0.03)
    rod(0.17, 0.5, at=along(1.12), mat=t.main(), turn=deg, round=0.04)
    ring(0.17, 0.035, at=along(0.92), mat=t.bare(), turn=deg)
    tube([along(1.3), along(1.6), tuple(tip + way * 2.0 + Vector((0.1, 0, 0.35))), tuple(tip + way * 2.2 + Vector((0.0, 0, 1.2)))], 0.075, t.deep())
    ball(0.055, at=tuple(tip), mat=t.hot(6))
    sparks(t, tuple(tip), 12, 0.42)


def pour(t):
    """Its glass is poured."""
    box((1.7, 1.5, 0.4), at=(0, 0, -0.62), mat=t.main(), round=0.09)
    big = [(x * 0.72, y * 0.72) for x, y in _tilted(t.kind, -0.06)]
    small = [(x * 0.72, y * 0.72) for x, y in _tilted(t.kind, 0.04)]
    slab(big, 0.06, at=(0, 0, -0.45), mat=t.bare(), round=0.02, holes=[small[::-1]])
    def melt(shade, power): return dark() if t.kind == 'black' else named(glow(SHADES[t.kind][shade], power), LAMP)
    slab(small, 0.03, at=(0, 0, -0.43), mat=melt(1, 1.0), round=0.005)
    ball(0.12, at=(0, 0, -0.4), mat=melt(2, 2.0), scale=(1.5, 1.2, 0.2))
    rod(0.03, 0.62, at=(0, 0, -0.1), mat=melt(2, 2.0), top=0.045)
    spill(t, (0, -0.3, 0.15), 10)
    # The pot it is poured from.
    lathe([(0.0, 0.2), (0.05, 0.2), (0.07, 0.28), (0.3, 0.48), (0.42, 0.72), (0.44, 1.1), (0.5, 1.13), (0.5, 1.2), (0.4, 1.2)], mat=t.pale())
    ring(0.44, 0.05, at=(0, 0, 0.84), mat=t.bare())
    for s in (-1, 1):
        box((1.8, 0.14, 0.14), at=(s * 1.35, 0, 0.84), mat=t.deep(), round=0.04)
        for i in range(2):
            box((0.12, 0.12, 0.05), at=(s * 0.68, -0.6 + i * 1.2, -0.42), mat=t.deep(), round=0.02)


def _tilted(kind, inset):
    a = math.radians(-TILT[kind])
    return [(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in outline(kind, inset)]


def wafer(t):
    """Many are cut from one plate."""
    turn = (62, -10, 14)
    parts = [rod(1.02, 0.06, mat=paint(t.steel, rough=0.3, metal=0.35, coat=0.6), round=0.02), ring(1.03, 0.03, mat=t.pale())]
    for i in range(-3, 4):
        for j in range(-3, 4):
            x, y = i * 0.285, j * 0.285
            if math.hypot(x, y) > 0.86 or (i, j) == (1, 0):
                continue
            line = [(x + px * 0.115, y + py * 0.115) for px, py in outline(t.kind)]
            dim = SHADES[t.kind][1] if t.kind not in ('white', 'black') else {'white': '#e8edff', 'black': '#0a0b10'}[t.kind]
            parts.append(slab(line, 0.03, at=(0, 0, 0.03), mat=paint(t.dark if (i + j) % 2 else t.body, rough=0.15, coat=1, glow=dim, power=0.35), round=0.008))
    group(parts, at=(-0.02, 0.1, -0.12), turn=turn)
    light(t, (0.42, -0.72, 0.5), 0.36, turn=(74, -8, 10), throw=8)
    # The tweezers that hold the one that has been taken.
    for s in (-1, 1):
        tube([(0.42 + s * 0.3, -0.72, 0.56), (0.62 + s * 0.2, -0.6, 0.95), (1.05 + s * 0.05, -0.5, 1.9)], 0.045, t.pale())


# ---- tier 2: it is part of something

def hand(t):
    """A hand, with the light in its palm."""
    box((1.02, 0.34, 0.98), at=(0, 0, -0.28), mat=t.main(), round=0.15)
    light(t, (0, -0.16, -0.26), 0.4, throw=10)
    rod(0.27, 0.3, at=(0, 0.02, -0.9), mat=t.bare(), round=0.04)
    for i in range(2):
        ring(0.3, 0.06, at=(0, 0.02, -0.98 - i * 0.13), mat=t.deep())
    for i, (x, lean, long) in enumerate([(-0.4, -12, 0.92), (-0.135, -4, 1.06), (0.135, 4, 1.02), (0.4, 12, 0.86)]):
        a = math.radians(lean)
        def on(d): return (x + math.sin(a) * d, 0, 0.24 + math.cos(a) * d)
        ball(0.115, at=on(0), mat=t.bare())
        box((0.2, 0.24, 0.32 * long), at=on(0.22 * long), mat=t.pale(), round=0.07, turn=(0, lean, 0))
        ball(0.1, at=on(0.42 * long), mat=t.bare())
        box((0.185, 0.22, 0.27 * long), at=on(0.6 * long), mat=t.main(), round=0.07, turn=(0, lean, 0))
        ball(0.09, at=on(0.76 * long), mat=t.bare())
        box((0.17, 0.2, 0.2 * long), at=on(0.89 * long), mat=t.pale(), round=0.07, turn=(0, lean, 0))
    ball(0.14, at=(0.56, -0.02, -0.5), mat=t.bare())
    box((0.24, 0.26, 0.4), at=(0.72, -0.05, -0.3), mat=t.pale(), round=0.09, turn=(0, 42, 0))
    ball(0.1, at=(0.88, -0.08, -0.13), mat=t.bare())
    box((0.2, 0.22, 0.3), at=(0.97, -0.1, 0.04), mat=t.main(), round=0.08, turn=(0, 24, 0))


def core(t):
    """The engine in the middle of a machine."""
    turn = (90, 0, 0)
    for i in range(12):
        a = i * math.tau / 12
        box((0.24, 0.32, 0.26), at=(0.93 * math.cos(a), 0.1, 0.93 * math.sin(a)), mat=t.main(), round=0.05, turn=(0, -math.degrees(a), 0))
    rod(0.88, 0.36, at=(0, 0.08, 0), mat=t.main(), turn=turn, round=0.06)
    ring(0.74, 0.07, at=(0, -0.12, 0), mat=t.pale(), turn=turn)
    rod(0.66, 0.1, at=(0, -0.1, 0), mat=t.behind(), turn=turn, round=0.02)
    for i in range(8):
        a = (i + 0.5) * math.tau / 8
        rod(0.045, 0.06, at=(0.74 * math.cos(a), -0.2, 0.74 * math.sin(a)), mat=t.bare(), turn=turn, sides=6, round=0.01)
        box((0.16, 0.05, 0.035), at=(0.565 * math.cos(a), -0.16, 0.565 * math.sin(a)), mat=t.lit(1.5), round=0.012, turn=(0, -math.degrees(a), 0))
    light(t, (0, -0.14, 0), 0.47, throw=12)
    for s, z in ((-1, 0.62), (1, -0.62)):
        tube([(s * 0.5, 0.2, z), (s * 0.95, 0.1, z * 1.5), (s * 1.5, 0.2, z * 1.3), (s * 1.9, 0.3, z * 1.9)], 0.1, t.deep())
        tube([(s * 0.62, 0.2, z * 0.6), (s * 1.1, 0.0, z * 1.1), (s * 1.5, 0.1, z * 0.8), (s * 2, 0.2, z * 1.1)], 0.06, t.pale())


def board(t):
    """A board, with everything on it led to the light."""
    box((2.3, 2.0, 0.1), at=(0, 0, -0.42), mat=t.deep(0.35), round=0.04)
    top = -0.365
    lamp = t.lit(1.5)
    rows = [((-1.02, -0.72), (-0.5, -0.72), (-0.28, -0.4)), ((-1.02, -0.1), (-0.5, -0.1)), ((-1.02, 0.62), (-0.55, 0.62), (-0.3, 0.38)),
            ((1.02, 0.12), (0.5, 0.12)), ((1.02, -0.5), (0.62, -0.5), (0.34, -0.3)), ((0.14, 0.9), (0.14, 0.4)), ((-0.12, -0.9), (-0.12, -0.4))]
    for row in rows:
        for a, b in zip(row, row[1:]):
            d = math.hypot(b[0] - a[0], b[1] - a[1])
            box((d + 0.03, 0.035, 0.014), at=((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, top), mat=lamp, round=0.005,
                turn=(0, 0, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))))
        rod(0.055, 0.02, at=(*row[0], top), mat=t.bare(), round=0.005)
    box((1.0, 0.86, 0.08), at=(0, 0, -0.34), mat=t.main(), round=0.03)
    light(t, (0, 0, -0.3), 0.52, turn=(0, 0, 0), throw=7)
    for x, y, w, h in [(0.78, 0.62, 0.5, 0.38), (-0.8, 0.28, 0.36, 0.26), (0.72, -0.82, 0.46, 0.24)]:
        box((w, h, 0.13), at=(x, y, -0.31), mat=paint('#0b0c12', rough=0.35, coat=0.4), round=0.02)
        for i in range(4):
            for s in (-1, 1):
                box((0.04, 0.08, 0.03), at=(x + (i - 1.5) * w / 4.4, y + s * (h / 2 + 0.03), -0.35), mat=t.bare(), round=0.008)
    for x, y, r, z in [(-0.72, -0.42, 0.12, 0.34), (-0.42, 0.78, 0.1, 0.26), (0.98, -0.24, 0.08, 0.2)]:
        rod(r, z, at=(x, y, -0.36 + z / 2), mat=t.pale(), round=0.03)
        rod(r * 0.86, 0.01, at=(x, y, -0.355 + z), mat=t.bare())


def lens(t):
    """An eye, before there is a face round it."""
    ball(0.86, at=(0, 0.24, 0.05), mat=t.main())
    turn = (90, 0, 0)
    rod(0.7, 0.2, at=(0, -0.52, 0.05), mat=t.pale(), turn=turn, round=0.05)
    rod(0.6, 0.2, at=(0, -0.56, 0.05), mat=t.behind(), turn=turn, round=0.03)
    ring(0.6, 0.045, at=(0, -0.64, 0.05), mat=t.bare(), turn=turn)
    light(t, (0, -0.62, 0.05), 0.48, throw=11)
    # Two lids, half open, and the fork that holds it.
    for s in (-1, 1):
        tube([(s * 0.88, 0.1, 0.05), (s * 1.02, 0.1, -0.3), (s * 0.8, 0.1, -0.85), (0, 0.1, -1.1)], 0.11, t.deep())
        rod(0.2, 0.2, at=(s * 0.9, 0.1, 0.05), mat=t.bare(), turn=(0, 90, 0), round=0.03, sides=6)
    for i, a in enumerate((58, 90, 122)):
        b = math.radians(a)
        tube([(0.5 * math.cos(b), 0.5, 0.05 + 0.6 * math.sin(b)), (0.7 * math.cos(b), 0.6, 0.05 + 1.05 * math.sin(b)), (0.95 * math.cos(b) + 0.2, 0.7, 0.05 + 1.6 * math.sin(b))],
             0.07, [t.pale(), t.deep(), t.bare()][i])


# ---- tier 3: the whole of it

def walker(t):
    """A robot, pleased to be finished."""
    box((0.98, 0.7, 0.8), at=(0, 0, -0.05), mat=t.main(), round=0.2)
    light(t, (0, -0.33, -0.03), 0.32, throw=8)
    rod(0.13, 0.2, at=(0, 0, 0.42), mat=t.deep())
    box((0.82, 0.62, 0.56), at=(0, 0, 0.76), mat=t.pale(), round=0.2)
    box((0.64, 0.1, 0.32), at=(0, -0.29, 0.77), mat=t.screen(), round=0.12)
    for s in (-1, 1):
        ball(0.075, at=(s * 0.15, -0.34, 0.79), mat=t.lit(1.3), scale=(1, 0.4, 1.35))
        rod(0.12, 0.1, at=(s * 0.44, 0, 0.76), mat=t.bare(), turn=(0, 90, 0), round=0.02)
        ball(0.17, at=(s * 0.6, 0, 0.2), mat=t.bare())
        # One arm up, one at its side.
        if s > 0:
            tube([(0.6, 0, 0.2), (0.9, -0.05, 0.22), (1.0, -0.12, 0.66)], 0.09, t.deep())
            hand_at, tip = (1.0, -0.12, 0.78), 1
        else:
            tube([(-0.6, 0, 0.2), (-0.86, -0.05, -0.1), (-0.8, -0.2, -0.42)], 0.09, t.deep())
            hand_at, tip = (-0.8, -0.22, -0.52), -1
        ball(0.15, at=hand_at, mat=t.pale())
        for k in (-1, 0, 1):
            box((0.07, 0.08, 0.17), at=(hand_at[0] + k * 0.09, hand_at[1], hand_at[2] + tip * 0.16), mat=t.pale(), round=0.03, turn=(0, k * 18 * tip, 0))
        rod(0.15, 0.36, at=(s * 0.25, 0, -0.6), mat=t.deep(), round=0.03)
        box((0.4, 0.62, 0.24), at=(s * 0.27, -0.08, -0.86), mat=t.pale(), round=0.1)
    rod(0.025, 0.2, at=(0, 0, 1.12), mat=t.bare())
    ball(0.07, at=(0, 0, 1.25), mat=t.lit(1.4))


def flame(r, top, long, mat):
    """Widest a little below where it comes out, and drawn out to a point."""
    line = [(r * 0.55, top)]
    for i in range(1, 25):
        u = i / 24
        line.append((r * (0.55 + 0.9 * math.sin(min(1, u * 3.2) * math.pi / 2) * 0.5) * (1 - u) ** 0.85, top - long * u))
    return lathe(line, mat=mat)


def rocket(t):
    """A ship on its way."""
    parts = [lathe([(0.0, 1.28), (0.1, 1.17), (0.2, 1.0), (0.3, 0.79), (0.4, 0.48), (0.45, 0.2), (0.46, 0.0), (0.44, -0.25), (0.4, -0.45), (0.33, -0.62), (0.0, -0.62)], mat=t.pale())]
    parts.append(lathe([(0.0, 1.295), (0.107, 1.175), (0.207, 1.005), (0.307, 0.79), (0.0, 0.79)], mat=t.main()))
    parts.append(ring(0.445, 0.035, at=(0, 0, -0.22), mat=t.main()))
    parts.append(lathe([(0.2, -0.6), (0.3, -0.78), (0.24, -0.78), (0.15, -0.6)], mat=t.bare()))
    for i in range(3):
        fin = slab([(0.3, 0.02), (0.82, -0.52), (0.86, -0.92), (0.3, -0.52)], 0.1, mat=t.main(), round=0.03, turn=(90, 0, 0))
        parts.append(group([fin], turn=(0, 0, 90 + i * 120)))
    parts.append(group([led(t.kind)], at=(0, -0.43, 0.26), turn=(86, 0, 0), scale=0.34))
    parts.append(ring(0.37, 0.05, at=(0, -0.41, 0.26), mat=t.bare(), turn=(86, 0, 0)))
    parts.append(flame(0.3, -0.76, 0.86, t.lit(1.1)))
    parts.append(group([flame(0.17, -0.76, 0.5, t.hot(1.6))], at=(0, -0.16, 0)))
    group(parts, turn=(6, 26, 0), at=(0.0, 0, 0.2), scale=0.9)
    spill(t, (-0.1, -1.0, 0.5), 6)
    spill(t, (-0.45, -0.4, -0.95), 12)
    sparks(t, (0.1, 0.6, 0.1), 14, 1.5, 0.016, seed=8)


def rover(t):
    """It has wheels, and somewhere to be."""
    parts = [box((1.5, 0.8, 0.54), at=(0, 0, -0.06), mat=t.main(), round=0.15),
             box((0.84, 0.66, 0.3), at=(0.2, 0, 0.3), mat=t.pale(), round=0.12)]
    parts.append(group([led(t.kind)], at=(-0.3, -0.4, -0.02), turn=(90, 0, 0), scale=0.29))
    for i in range(3):
        parts.append(box((0.24, 0.03, 0.05), at=(0.32, -0.41, 0.06 - i * 0.1), mat=t.deep(), round=0.01))
    turn = (90, 0, 0)
    for x in (-0.6, 0.06, 0.72):
        parts.append(rod(0.05, 1.0, at=(x, 0, -0.62), mat=t.bare(), turn=turn))
        for y in (-0.52, 0.52):
            parts.append(rod(0.27, 0.24, at=(x, y, -0.66), mat=t.deep(0.7), turn=turn, round=0.06))
            parts.append(rod(0.15, 0.27, at=(x, y, -0.66), mat=t.bare(), turn=turn, round=0.03))
            parts.append(rod(0.055, 0.3, at=(x, y, -0.66), mat=t.pale(), turn=turn, round=0.01))
            for i in range(10):
                a = i * math.tau / 10
                parts.append(box((0.07, 0.26, 0.07), at=(x + 0.26 * math.cos(a), y, -0.66 + 0.26 * math.sin(a)), mat=t.deep(0.7), round=0.02, turn=(0, -math.degrees(a), 0)))
    parts.append(rod(0.055, 0.5, at=(-0.46, 0, 0.4), mat=t.bare()))
    parts.append(box((0.56, 0.36, 0.34), at=(-0.46, -0.04, 0.78), mat=t.pale(), round=0.11))
    for s in (-1, 1):
        parts.append(rod(0.11, 0.1, at=(-0.46 + s * 0.135, -0.23, 0.79), mat=t.screen(), turn=turn, round=0.02))
        parts.append(ball(0.062, at=(-0.46 + s * 0.135, -0.28, 0.79), mat=t.lit(1.3), scale=(1, 0.5, 1)))
    parts.append(lathe([(0.0, 0.0), (0.18, 0.04), (0.33, 0.16), (0.3, 0.16), (0.16, 0.07), (0.0, 0.03)], at=(0.6, 0.1, 0.68), mat=t.pale(), turn=(38, 24, 0)))
    parts.append(rod(0.035, 0.34, at=(0.6, 0.1, 0.56), mat=t.bare()))
    parts.append(ball(0.05, at=(0.67, -0.02, 0.88), mat=t.lit(1.4)))
    group(parts, at=(0, 0, -0.04))
    spill(t, (-0.3, -0.9, 0.0), 7)


def station(t):
    """A place among the stars."""
    parts = [ball(0.42, at=(0, 0.1, 0), mat=t.pale()), rod(0.46, 0.3, at=(0, -0.2, 0), mat=t.main(), turn=(90, 0, 0), round=0.05),
             ring(0.44, 0.04, at=(0, -0.35, 0), mat=t.bare(), turn=(90, 0, 0))]
    parts.append(group([led(t.kind)], at=(0, -0.33, 0), turn=(90, 0, 0), scale=0.38))
    # The wheel, with a light in every room.
    parts.append(ring(0.86, 0.115, mat=t.pale(), turn=(90, 0, 0)))
    for i in range(18):
        a = (i + 0.5) * math.tau / 18
        parts.append(box((0.11, 0.05, 0.07), at=(0.86 * math.cos(a), -0.105, 0.86 * math.sin(a)), mat=t.lit(1.3), round=0.02, turn=(0, 90 - math.degrees(a), 0)))
    for i in range(4):
        a = math.radians(45 + i * 90)
        parts.append(tube([(0.4 * math.cos(a), 0, 0.4 * math.sin(a)), (0.8 * math.cos(a), 0, 0.8 * math.sin(a))], 0.055, t.main(), smooth=False))
    # Its panels, on an arm to either side.
    for s in (-1, 1):
        parts.append(rod(0.04, 0.5, at=(s * 1.15, 0, 0), mat=t.bare(), turn=(0, 90, 0)))
        for k in (-1, 1):
            parts.append(box((0.42, 0.03, 0.62), at=(s * 1.36, 0, k * 0.38), mat=t.bare(), round=0.01))
            for a in range(2):
                for b in range(3):
                    parts.append(box((0.18, 0.02, 0.18), at=(s * 1.36 + (a - 0.5) * 0.195, -0.018, k * 0.38 + (b - 1) * 0.195), mat=paint(t.dark, rough=0.12, coat=1, glow=t.lamp, power=0.12), round=0.008))
    group(parts, turn=(12, 16, -24), scale=0.84)
    spill(t, (0.1, -1.4, 0.2), 8)
    sparks(t, (0, 0.8, 0), 14, 1.5, 0.016, seed=5)


TIERS = [[claw, weld, pour, wafer], [hand, core, board, lens], [walker, rocket, rover, station]]

# Those that lie down are seen from further above.
ABOVE = {'weld': 46, 'pour': 38, 'board': 56, 'wafer': 12, 'claw': 10, 'rover': 14, 'hand': 4, 'core': 6, 'lens': 6, 'walker': 7, 'rocket': 2, 'station': 4}
ASIDE = {'weld': -8, 'pour': -10, 'board': -24, 'claw': -14, 'rover': -24, 'hand': -10, 'core': -18, 'lens': -20, 'walker': -16, 'rocket': 0, 'station': 0, 'wafer': 0}
WIDE = {'board': 2.9, 'rocket': 2.75, 'station': 2.85, 'claw': 2.55, 'pour': 2.6, 'core': 2.5, 'hand': 2.65, 'walker': 2.75}


# There is more in the picture than the subject, so that what comes in from
# above is cut off by the strip of the card and not before it.
ROOM = 1.17


def stage(name, t):
    world('#7a86ad', '#0e101c', 0.6)
    area((-3.5, -4.5, 5), (0, 0, 0), 3, 430, '#fff8f0')
    area((4.5, -3, 1.5), (0, 0, 0), 3, 90, t.light)
    area((3, 3.5, 3), (0, 0, 0), 2, 380, t.light)
    if t.kind == 'black':
        # The others are lit by what they show as well.
        area((-1.5, -6, 1), (0, 0, 0), 4, 120)
    up, side = math.radians(ABOVE[name]), math.radians(ASIDE[name])
    d = 12
    at = (d * math.cos(up) * math.sin(side), -d * math.cos(up) * math.cos(side), d * math.sin(up))
    camera(at, (0, 0, 0), ortho=None, lens=36 * d / (WIDE.get(name, 2.6) * ROOM))
