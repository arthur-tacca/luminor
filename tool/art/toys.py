"""The soft toys of Homespun: twelve of them, head and shoulders, looking out
of the picture.

A toy faces -y, with x to the right as it is seen and z up. Its eyes are about
at z = 0.8. Whatever matters is within a circle of [ACROSS] units, as that is
how an avatar is shown.
"""
import math
import random

import bpy

from buttons import _circle
from cloth import *
from kit import *

# How much of a toy an avatar shows, and how much of it there is a picture of.
ACROSS = 2.64
FRAME = 3.3


def plush(radius, at, colour, scale=(1, 1, 1), turn=(0, 0, 0), long=0.06, count=None, tip=None, thick=1.0, seed=1,
          children=10, clump=0.15, rough=0.05, curl=0.0, root=0.68):
    """A stuffed ball."""
    o = ball(radius, at=at, scale=scale, turn=turn)
    o.data.materials.append(felt(colour))
    size = radius * radius * (scale[0] * scale[1] + scale[1] * scale[2] + scale[0] * scale[2]) / 3
    return fur(o, colour, long=long, count=count or int(9500 * size) + 300, tip=tip, thick=thick, seed=seed, children=children,
               clump=clump, rough=rough, curl=curl, root=root)


def eye(at, r=0.17, colour='#15131a', cotton='#f6f1e6', turn=(90, 0, 0), holes=2, about=0):
    """A round button for an eye."""
    angles = (0, 180) if holes == 2 else (45, 225, 135, 315)
    spots = [(0.3 * r * math.cos(math.radians(about + a)), 0.3 * r * math.sin(math.radians(about + a))) for a in angles]
    mat = plastic(colour, rough=0.08)
    parts = [
        slab(_circle(0, 0, r * 0.9, 40), 0.3 * r, mat=mat, round=0.05 * r, holes=[_circle(x, y, 0.13 * r, 14)[::-1] for x, y in spots]),
        slab(_circle(0, 0, r, 48), 0.5 * r, mat=mat, round=0.17 * r, holes=[_circle(0, 0, r * 0.7, 48)[::-1]], segments=6),
        slab(_circle(0, 0, r * 0.7, 32), 0.02 * r, mat=paint('#0c0a08', rough=1, coat=0), round=0.002 * r),
    ]
    if cotton:
        for a, b in zip(spots[::2], spots[1::2]):
            parts += twine([(a[0], a[1], 0.2 * r), (a[0] * 0.5, a[1] * 0.5, 0.42 * r), (b[0] * 0.5, b[1] * 0.5, 0.42 * r), (b[0], b[1], 0.2 * r)],
                           0.1 * r, thread(cotton))
    return group(parts, at=at, turn=turn)


def sewn(points, colour, thick=0.03):
    """A mouth, or whatever else is only thread."""
    return twine(points, thick, thread(colour), turns=len(points) * 1.2)


def arc(a, b, sag, steps=9):
    """A line from [a] to [b] that hangs down by [sag]."""
    return [tuple(p + (q - p) * i / steps - (sag * math.sin(math.pi * i / steps) if k == 2 else 0) for k, (p, q) in enumerate(zip(a, b)))
            for i in range(steps + 1)]


def smile(at, wide, colour, sag=0.07, down=0.14, thick=0.03):
    """A line down from the nose, and one to each side of it."""
    x, y, z = at
    if down:
        sewn([(x, y, z), (x, y - 0.01, z - down / 2), (x, y - 0.01, z - down)], colour, thick)
    for s in (-1, 1):
        sewn(arc((x, y - 0.01, z - down), (x + s * wide, y + wide * 0.42, z - down - 0.01), sag), colour, thick)


def pad(points, depth, at, colour, turn=(90, 0, 0), stitched=None, round=None):
    """A piece of felt cut out along [points], standing up unless [turn]ed."""
    parts = [slab(points, depth, mat=felt(colour), round=round or depth * 0.4)]
    if stitched:
        parts += blanket(points, thread(stitched), z=depth, deep=0.075, gap=0.1, thick=0.012)
    return group(parts, at=at, turn=turn)


def rows(profile, colours, thick=0.045, at=(0, 0, 0), scale=(1, 1, 1), turn=(0, 0, 0)):
    """Something knitted: one ring of wool on another, along a [profile] of
    (radius, height). [colours] says of what each is."""
    parts = []
    for i, (r, z) in enumerate(profile):
        parts += twine([(r * math.cos(k * math.tau / 32), r * math.sin(k * math.tau / 32), z) for k in range(32)], thick, thread(colours(i)), closed=True,
                       turns=max(8, int(r * 26)))
    g = group(parts, at=at, turn=turn)
    g.scale = scale
    return g


def scarf(colour, second, z=-0.18, r=0.56, thick=0.17, end=1):
    """Knitted in ribs, and tied to one side."""
    ribs = 72
    for i in range(ribs):
        a = math.tau * (i + 0.5) / ribs
        line = []
        for k in range(10):
            b = math.tau * k / 10
            rr = r + thick * math.cos(b)
            line.append((rr * math.cos(a) * 1.08, rr * math.sin(a) * 0.92 - 0.02, z + thick * 0.8 * math.sin(b)))
        tube(line, 0.03, thread(second if i // 6 % 3 == 2 else colour), closed=True)
    ring(r, thick * 0.7, at=(0, -0.02, z), mat=felt(colour))
    if end:
        # The end that hangs down, with a fringe.
        for i in range(7):
            x = end * 0.28 + (i - 3) * 0.05
            for part in range(5):
                top, foot = z - 0.1 - part * 0.13, z - 0.1 - (part + 1) * 0.13
                tube([(x, -0.72 - 0.05 * math.cos((i - 3) / 3) - part * 0.012, top), (x, -0.74 - 0.05 * math.cos((i - 3) / 3) - part * 0.014, foot)], 0.031,
                     thread(second if part % 3 == 2 else colour), smooth=False)
        ball(0.17, at=(end * 0.27, -0.68, z), mat=felt(colour), scale=(1.1, 0.8, 0.95))


def bow(colour, second, at, size=1.0, turn=(90, 0, 0)):
    """A bow of cloth, with spots on it."""
    parts = []
    for s in (-1, 1):
        wing = soft([(0, -0.03), (s * 0.18, -0.17), (s * 0.4, -0.2), (s * 0.4, 0.2), (s * 0.18, 0.17), (0, 0.03)][::s], 3)
        parts.append(slab(wing, 0.12, mat=felt(colour), round=0.05))
        for x, y in ((0.18, 0.05), (0.3, -0.07), (0.31, 0.1), (0.2, -0.09)):
            parts.append(slab(_circle(s * x, y, 0.028, 16), 0.135, mat=felt(second), round=0.004))
    parts.append(ball(0.09, at=(0, 0, 0.08), mat=felt(colour), scale=(1, 1.15, 0.8)))
    return group(parts, at=at, turn=turn, scale=size)


def patch(outline_, middle, radii, colours, cotton, cells=0.09, lift=0.075):
    """A piece of checked cloth sewn onto a head, whose [middle] and [radii]
    say how it is rounded. The outline is as it is seen from in front."""
    (cx, cy, cz), (rx, ry, rz) = middle, radii

    def on(x, z, up):
        k = max(0.0, 1 - ((x - cx) / rx) ** 2 - ((z - cz) / rz) ** 2)
        return (x + (x - cx) / rx * up, cy - ry * math.sqrt(k) - up, z + (z - cz) / rz * up)

    def inside(x, z):
        odd = False
        for (x1, z1), (x2, z2) in zip(outline_, outline_[1:] + outline_[:1]):
            if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
                odd = not odd
        return odd

    fine = cells / 6
    x0, x1 = min(p[0] for p in outline_), max(p[0] for p in outline_)
    z0, z1 = min(p[1] for p in outline_), max(p[1] for p in outline_)
    verts, faces, kinds, seen = [], [], [], {}

    def corner(i, j):
        if (i, j) not in seen:
            seen[i, j] = len(verts)
            verts.append(on(x0 + i * fine, z0 + j * fine, lift))
        return seen[i, j]

    for i in range(int((x1 - x0) / fine) + 1):
        for j in range(int((z1 - z0) / fine) + 1):
            if inside(x0 + (i + 0.5) * fine, z0 + (j + 0.5) * fine):
                faces.append((corner(i, j), corner(i + 1, j), corner(i + 1, j + 1), corner(i, j + 1)))
                kinds.append((i // 6 % 2) + (j // 6 % 2))
    mesh = bpy.data.meshes.new('patch')
    mesh.from_pydata(verts, [], faces)
    for c in colours:
        mesh.materials.append(felt(c))
    for p, k in zip(mesh.polygons, kinds):
        p.material_index = k
        p.use_smooth = True
    o = bpy.data.objects.new('patch', mesh)
    bpy.context.collection.objects.link(o)
    # Sewn on in stitches that go over its edge.
    line = [Vector((x, z)) for x, z in outline_]
    whole = sum((b - a).length for a, b in zip(line, line[1:] + line[:1]))
    count, s, step = 0, 0.0, 0.1
    for a, b in zip(line, line[1:] + line[:1]):
        way = b - a
        while count * step < s + way.length and count * step < whole - step / 2:
            p = a + way * ((count * step - s) / way.length)
            n = Vector((-way.y, way.x)).normalized() * 0.055
            twine([on(p.x + n.x, p.y + n.y, lift), on(p.x, p.y, lift + 0.03), on(p.x - n.x, p.y - n.y, lift - 0.01)], 0.014, thread(cotton))
            count += 1
        s += way.length


# ---- the twelve

def bear():
    """The one that everybody has."""
    c, pale = '#c98a4e', '#f3d9ac'
    plush(0.88, (0, 0, 0.72), c, (1.06, 0.92, 0.95))
    for s in (-1, 1):
        plush(0.33, (s * 0.68, 0.05, 1.36), c, (1, 0.55, 1), seed=3)
        plush(0.2, (s * 0.67, -0.11, 1.35), pale, (1, 0.45, 1), long=0.03, seed=4)
        eye((s * 0.33, -0.81, 0.93), 0.15, turn=(84, 0, s * 14))
    plush(0.42, (0, -0.66, 0.5), pale, (1.08, 0.82, 0.82), long=0.04, seed=5)
    ball(0.13, at=(0, -1.03, 0.66), mat=paint('#3a2018', rough=0.3, coat=0.6), scale=(1.25, 0.6, 0.85))
    smile((0, -1.04, 0.58), 0.2, '#3a2018')
    plush(0.95, (0, 0.05, -0.92), c, (1.12, 0.72, 0.9), seed=6)
    scarf('#2f8f90', '#f2e3c2')


def bunny():
    """With an ear that will not stay up."""
    c, pale, pink = '#cdc2d2', '#f6eff2', '#f0a7b4'
    plush(0.76, (0, 0, 0.42), c, (1.06, 0.92, 0.96), long=0.075)
    group([plush(0.5, (0, 0, 0), c, (0.42, 0.2, 1.0), long=0.06, seed=8), plush(0.36, (0, -0.075, -0.02), pink, (0.36, 0.14, 1.0), long=0.025, seed=9)], at=(0.3, 0.06, 1.46), turn=(0, 10, 0))
    # The other one is folded in the middle.
    group([plush(0.32, (0, 0, 0), c, (0.62, 0.32, 1.0), long=0.06, seed=8)], at=(-0.33, 0.06, 1.24), turn=(0, -14, 0))
    group([plush(0.36, (0, 0, 0), c, (0.55, 0.3, 1.0), long=0.06, seed=10), plush(0.27, (0, -0.075, -0.02), pink, (0.5, 0.2, 1.0), long=0.025, seed=9)], at=(-0.63, -0.12, 1.24), turn=(0, 58, 0))
    for s in (-1, 1):
        eye((s * 0.32, -0.66, 0.6), 0.145, colour='#3a2a3a', turn=(84, 0, s * 18))
        plush(0.22, (s * 0.15, -0.68, 0.24), pale, (1, 0.75, 0.85), long=0.04, seed=11, root=0.85)
        for i in (-1, 0, 1):
            sewn([(s * 0.26, -0.84, 0.25 + i * 0.045), (s * 0.5, -0.86, 0.27 + i * 0.09), (s * 0.72, -0.78, 0.26 + i * 0.13)], '#8f7f95', 0.011)
    ball(0.075, at=(0, -0.88, 0.37), mat=paint('#e0708a', rough=0.35, coat=0.5), scale=(1.3, 0.6, 0.9))
    for s in (-1, 1):
        pad(soft([(-0.045, 0), (0.045, 0), (0.045, -0.17), (-0.045, -0.17)][::-1], 2), 0.05, (s * 0.049, -0.84, 0.15), '#fffaf0')
    plush(0.9, (0, 0.05, -1.05), c, (1.05, 0.72, 0.9), seed=6, long=0.075)
    plush(0.5, (0, -0.42, -1.0), pale, (1.0, 0.6, 1.0), seed=7, root=0.85)
    bow('#e8a13c', '#fff3d8', (0, -0.72, -0.35), 0.8)


def elephant():
    c, lining, dot = '#8fa3b5', '#f0b8a8', '#fff0e0'
    plush(0.74, (0, 0, 0.82), c, (1.0, 0.95, 1.0), long=0.035)
    for s in (-1, 1):
        plush(0.62, (s * 0.88, 0.12, 0.86), c, (0.92, 0.18, 1.05), turn=(0, s * -8, s * 16), long=0.035, seed=3)
        plush(0.47, (s * 0.86, 0.0, 0.84), lining, (0.9, 0.12, 1.05), turn=(0, s * -8, s * 16), long=0.014, seed=4)
        for x, z in ((0, 0.24), (0.2, 0.05), (-0.18, 0.02), (0.04, -0.2), (0.24, -0.2), (-0.12, -0.36), (0.22, 0.3)):
            ball(0.045, at=(s * (0.86 + x), -0.075 + 0.1 * x, 0.84 + z), mat=felt(dot), scale=(1, 0.3, 1))
        eye((s * 0.29, -0.65, 0.98), 0.12, turn=(80, 0, s * 20))
        tube([(s * 0.3, -0.6, 0.5), (s * 0.36, -0.86, 0.4), (s * 0.34, -1.0, 0.5)], 0.055, paint('#fff6e0', rough=0.4, coat=0.4))
    line = [(0, -0.55, 0.72), (0, -0.86, 0.56), (0.0, -0.98, 0.26), (0.04, -0.98, -0.02), (0.2, -0.98, -0.2), (0.42, -1.0, -0.18), (0.52, -1.02, 0.02)]
    path = eased(line)
    for i, p in enumerate(path):
        k = i / (len(path) - 1)
        plush(0.25 - 0.115 * k, p, c, long=0.03, count=500, seed=20 + i, children=8)
    for i in range(3, len(path) - 5, 4):
        k = i / (len(path) - 1)
        r = 0.25 - 0.115 * k + 0.028
        p, q = Vector(path[i]), Vector(path[i + 1])
        way = (q - p).normalized()
        side = Vector((0, -1, 0)) - way * way.dot(Vector((0, -1, 0)))
        side.normalize()
        over = way.cross(side)
        sewn([tuple(p + side * r * math.cos(a) + over * r * math.sin(a)) for a in (math.radians(d) for d in range(-60, 61, 20))], '#62788c', 0.014)
    plush(0.95, (0, 0.05, -0.85), c, (1.05, 0.72, 0.9), long=0.035, seed=6)


def fox():
    c, white, dark = '#e8803a', '#fff4e4', '#4a2c22'
    plush(0.8, (0, 0, 0.72), c, (1.14, 0.9, 0.9))
    for s in (-1, 1):
        ear = soft([(-0.3, 0), (0.3, 0), (0.06, 0.62), (-0.06, 0.62)], 2)
        for colour, k, y in ((c, 1.0, 0.0), (white, 0.58, -0.1)):
            o = slab([(x * k, z * k) for x, z in ear], 0.16 if k == 1 else 0.05, mat=felt(colour), round=0.06 if k == 1 else 0.02)
            fur(o, colour, long=0.05, count=1500 if k == 1 else 700, seed=5)
            group([o], at=(s * 0.58, 0.08 + y, 1.22), turn=(90, s * 16, 0))
        tip = slab([(x * 0.5, 0.36 + z * 0.5) for x, z in ear], 0.19, mat=felt(dark), round=0.07)
        fur(tip, dark, long=0.05, count=700, seed=6)
        group([tip], at=(s * 0.58, 0.095, 1.22), turn=(90, s * 16, 0))
        plush(0.42, (s * 0.46, -0.42, 0.45), white, (1.0, 0.72, 0.72), turn=(0, s * -24, 0), long=0.07, seed=7, root=0.85)
        eye((s * 0.34, -0.68, 0.84), 0.13, turn=(80, 0, s * 18))
    plush(0.32, (0, -0.72, 0.5), white, (0.85, 1.1, 0.68), long=0.045, seed=8, root=0.85)
    plush(0.24, (0, -0.78, 0.66), c, (0.72, 1.25, 0.55), long=0.04, seed=9)
    ball(0.105, at=(0, -1.09, 0.64), mat=paint('#2a1a18', rough=0.25, coat=0.8), scale=(1.2, 0.7, 0.9))
    smile((0, -1.1, 0.55), 0.17, dark, down=0.12, thick=0.026)
    plush(0.95, (0, 0.05, -0.95), c, (1.05, 0.72, 0.9), seed=10)
    plush(0.5, (0, -0.5, -0.85), white, (0.95, 0.5, 1.1), seed=11, long=0.08, root=0.85)
    scarf('#7a4a86', '#e9c7dc')


def sheep():
    face, wool_ = '#7a625a', '#fffaf0'
    plush(0.62, (0, -0.12, 0.62), face, (0.9, 0.85, 1.08), long=0.03)
    spots = [(0, -0.28, 1.28, 0.34), (-0.36, -0.2, 1.22, 0.31), (0.36, -0.2, 1.22, 0.31), (-0.6, 0, 0.98, 0.32), (0.6, 0, 0.98, 0.32), (-0.68, 0.08, 0.62, 0.3), (0.68, 0.08, 0.62, 0.3),
             (0.2, 0.05, 1.42, 0.34), (-0.2, 0.05, 1.42, 0.34), (-0.6, 0.12, 0.28, 0.3), (0.6, 0.12, 0.28, 0.3), (0, 0.3, 1.0, 0.7)]
    for i, (x, y, z, r) in enumerate(spots):
        plush(r, (x, y, z), wool_, long=0.13, count=int(5200 * r * r) + 260, children=26, clump=0.75, curl=0.045, seed=30 + i, rough=0.1, root=0.9)
    for s in (-1, 1):
        plush(0.27, (s * 0.72, -0.24, 0.74), face, (1.25, 0.4, 0.62), turn=(0, s * 28, 0), long=0.03, seed=5)
        eye((s * 0.23, -0.62, 0.76), 0.15, colour='#fdf6e6', cotton='#2a1c1a', turn=(84, 0, s * 16), holes=4)
    plush(0.3, (0, -0.52, 0.34), '#8a736a', (1.0, 0.7, 0.75), long=0.025, seed=6)
    for s in (-1, 1):
        ball(0.028, at=(s * 0.07, -0.745, 0.42), mat=paint('#2a1c1a', rough=0.6, coat=0), scale=(1, 0.6, 1.3))
    smile((0, -0.76, 0.33), 0.15, '#2a1c1a', down=0.04, thick=0.022)
    plush(0.8, (0, 0.1, -0.9), wool_, (1.1, 0.7, 0.95), long=0.13, count=1500, children=24, clump=0.75, curl=0.045, seed=50, rough=0.1, root=0.9)
    for i, (x, y, z) in enumerate([(-0.8, -0.1, -0.75), (-0.5, -0.4, -0.5), (0, -0.5, -0.42), (0.5, -0.4, -0.5), (0.8, -0.1, -0.75), (-0.85, -0.2, -1.1),
                                   (-0.4, -0.55, -0.85), (0.1, -0.6, -0.8), (0.5, -0.5, -0.95), (0.9, -0.2, -1.1), (-0.15, -0.55, -1.15)]):
        plush(0.31, (x, y, z), wool_, long=0.13, count=700, children=24, clump=0.75, curl=0.045, seed=60 + i, rough=0.1, root=0.9)
    # Round its neck, where the lambs of the best families have it.
    ring(0.4, 0.05, at=(0, -0.28, -0.12), mat=felt('#c8567c'), turn=(12, 0, 0))
    ball(0.13, at=(0, -0.92, -0.26), mat=metal('#e8b23a', 0.25))


def sock():
    """A sock with a hand in it, as anybody can see."""
    bands = ['#e4573d', '#fbe9c6', '#2f7f86', '#fbe9c6', '#e9a63a', '#fbe9c6']
    head = []
    for i in range(23):
        z = -0.72 + i * 0.075
        head.append((0.78 * math.sqrt(max(0.02, 1 - (z / 0.95) ** 2)) if z > 0 else 0.78 - 0.18 * (z / 0.72) ** 2, z))
    rows(head, lambda i: bands[i // 3 % 6], 0.052, at=(0, 0, 0.92), scale=(1.12, 0.95, 1))
    ball(0.7, at=(0, 0, 0.92), mat=felt('#8a3a2c'), scale=(1.08, 0.93, 1.15))
    # The leg.
    rows([(0.6 + 0.02 * math.sin(i), i * 0.075) for i in range(20)], lambda i: bands[(i + 1) // 3 % 6], 0.052, at=(0, 0.08, -1.27), scale=(1.12, 0.95, 1))
    ball(0.56, at=(0, 0.08, -0.6), mat=felt('#8a3a2c'), scale=(1.08, 0.93, 2.0))
    # A mouth that is open as wide as a hand can.
    lip = [(0.62 * math.cos(math.radians(a)), 0.27 * math.sin(math.radians(a))) for a in range(0, 360, 6)]
    group([slab(lip, 0.22, mat=felt('#8d2438'), round=0.08)] + twine([(x, y, 0.2) for x, y in lip], 0.07, thread('#fbe9c6'), closed=True)
          + [slab(soft([(-0.26, -0.14), (0.26, -0.14), (0.24, -0.4), (0, -0.52), (-0.24, -0.4)], 3), 0.09, at=(0.04, 0.02, 0.2), mat=felt('#f08a92'), round=0.03)],
          at=(0, -0.72, 0.52), turn=(90, 0, 0))
    eye((-0.33, -0.72, 1.16), 0.25, colour='#fdf6e6', cotton='#23202a', turn=(80, 0, -10), holes=4, about=20)
    eye((0.32, -0.74, 1.2), 0.19, colour='#3d9aa0', cotton='#fdf6e6', turn=(80, 0, 10), holes=2, about=35)
    rand = random.Random(5)
    for i in range(34):
        a, h = rand.uniform(-1.2, 1.2), rand.uniform(0.34, 0.5)
        x, y = 0.24 * math.sin(a), rand.uniform(-0.2, 0.15)
        twine(eased([(x, y, 1.72), (x + 0.1 * math.sin(a), y - 0.05, 1.8 + h * 0.6), (x + 0.36 * math.sin(a), y - 0.12, 1.78 + h * (0.55 + 0.4 * math.cos(a))),
                     (x + 0.52 * math.sin(a), y - 0.16, 1.72 + h * (0.2 + 0.6 * math.cos(a)))], 2), 0.034, thread('#7b4a9a' if i % 3 else '#a873c4'))


def pig():
    """Its snout is a button. What else would it be?"""
    c, deep = '#f2a3ab', '#e07f8e'
    plush(0.86, (0, 0, 0.68), c, (1.08, 0.92, 0.96), long=0.035)
    for s in (-1, 1):
        ear = soft([(-0.27, 0), (0.27, 0), (0.05, -0.52), (-0.05, -0.52)][::-1], 2)
        o = slab(ear, 0.09, mat=felt(c), round=0.035)
        fur(o, c, long=0.035, count=1200, seed=5)
        inner = slab([(x * 0.62, -0.03 + y * 0.62) for x, y in ear], 0.02, at=(0, 0, 0.09), mat=felt(deep), round=0.008)
        group([o, inner], at=(s * 0.55, -0.42, 1.52), turn=(62, s * -14, s * 20))
        eye((s * 0.38, -0.74, 0.94), 0.115, turn=(82, 0, s * 18))
        ball(0.15, at=(s * 0.58, -0.62, 0.5), mat=felt('#f48f9c'), scale=(1, 0.35, 0.8), turn=(0, 0, s * 35))
    eye((0, -0.9, 0.6), 0.36, colour='#f08496', cotton=None, turn=(88, 0, 0))
    sewn(arc((-0.24, -0.92, 0.2), (0.24, -0.92, 0.2), 0.1), '#a04a5c', 0.03)
    plush(0.95, (0, 0.05, -0.98), c, (1.12, 0.72, 0.9), long=0.035, seed=6)
    bow('#4f8f6f', '#f6efd0', (0, -0.76, -0.24), 0.85)


def lion():
    c, pale = '#e9b45c', '#fdeccb'
    rand = random.Random(2)
    for ring_, (count, near, far, y) in enumerate(((34, 0.6, 1.24, 0.12), (30, 0.55, 1.08, -0.08), (26, 0.5, 0.92, -0.24))):
        for i in range(count):
            a = math.tau * (i + 0.5 * (ring_ % 2)) / count + rand.uniform(-0.05, 0.05)
            f = far + rand.uniform(-0.08, 0.05)
            w = 0.11
            def at(r, off):
                return (r * math.cos(a) - off * math.sin(a), y, 0.68 + r * math.sin(a) + off * math.cos(a))
            twine(eased([at(near, -w * 0.4), at((near + f) / 2, -w), at(f, -w * 0.6), at(f, w * 0.6), at((near + f) / 2, w), at(near, w * 0.4)], 2), 0.042,
                  thread(('#b8562a', '#cf6a30', '#a34822')[(i + ring_) % 3]))
    plush(0.7, (0, -0.1, 0.68), c, (1.04, 0.9, 0.98), long=0.045)
    for s in (-1, 1):
        plush(0.2, (s * 0.52, -0.38, 1.22), c, (1, 0.6, 1), long=0.045, seed=3)
        eye((s * 0.26, -0.72, 0.84), 0.12, turn=(82, 0, s * 14))
        plush(0.22, (s * 0.14, -0.72, 0.46), pale, (1.05, 0.7, 0.85), long=0.035, seed=4)
        for i in range(3):
            ball(0.018, at=(s * (0.16 + 0.07 * (i % 2)), -0.905 + 0.01 * i, 0.5 - 0.05 * i), mat=felt('#8a5a34'))
    pad(soft([(-0.13, 0.07), (0.13, 0.07), (0.02, -0.09), (-0.02, -0.09)][::-1], 2), 0.07, (0, -0.86, 0.62), '#7a3b2a')
    smile((0, -0.89, 0.54), 0.17, '#5a2a1c', down=0.1, thick=0.024)
    plush(0.95, (0, 0.15, -1.0), c, (1.0, 0.66, 0.9), long=0.045, seed=6)


def frog():
    c, pale = '#93a63c', '#e6e7a8'
    plush(0.82, (0, 0, 0.5), c, (1.22, 0.92, 0.82), long=0.03)
    for s in (-1, 1):
        plush(0.34, (s * 0.5, -0.12, 1.16), c, (1, 0.95, 1), long=0.03, seed=3)
        eye((s * 0.5, -0.44, 1.2), 0.21, colour='#f4b43a', cotton='#2a2418', turn=(86, 0, s * 6), about=s * 12)
        ball(0.16, at=(s * 0.67, -0.67, 0.44), mat=felt('#e79a86'), scale=(1, 0.3, 0.75), turn=(0, 0, s * 38))
        ball(0.026, at=(s * 0.1, -0.8, 0.72), mat=paint('#3f4a18', rough=0.8, coat=0))
    sewn(eased([(-0.72, -0.62, 0.5), (-0.4, -0.78, 0.3), (0, -0.85, 0.24), (0.4, -0.78, 0.3), (0.72, -0.62, 0.5)], 3), '#4c5a1c', 0.032)
    plush(0.95, (0, 0.05, -0.98), c, (1.08, 0.72, 0.9), long=0.03, seed=6)
    plush(0.62, (0, -0.42, -0.98), pale, (1.0, 0.55, 1.05), long=0.03, seed=7)
    bow('#c8567c', '#ffe9ef', (0, -0.8, -0.2), 0.85)


def cat():
    """Mended more than once."""
    c, pink = '#ece0cc', '#eba4a4'
    plush(0.82, (0, 0, 0.68), c, (1.1, 0.92, 0.94), long=0.045)
    for s in (-1, 1):
        ear = soft([(-0.3, 0), (0.3, 0), (0.05, 0.5), (-0.05, 0.5)], 2)
        colour = c if s < 0 else '#5d7f8c'
        o = slab(ear, 0.15, mat=felt(colour), round=0.06)
        fur(o, colour, long=0.045, count=1400, seed=5)
        inner = slab([(x * 0.58, 0.03 + z * 0.58) for x, z in ear], 0.02, at=(0, 0, 0.17), mat=felt(pink), round=0.008)
        group([o, inner], at=(s * 0.56, 0.02, 1.2), turn=(90, s * 16, 0))
        plush(0.2, (s * 0.13, -0.76, 0.46), '#fffaf0', (1, 0.7, 0.8), long=0.035, seed=6, root=0.85)
        for i in (-1, 0, 1):
            sewn([(s * 0.26, -0.9, 0.48 + i * 0.04), (s * 0.55, -0.88, 0.5 + i * 0.09), (s * 0.86, -0.72, 0.48 + i * 0.15)], '#6b5c52', 0.013)
    patch([(0.06, 0.72), (0.62, 0.66), (0.72, 1.16), (0.36, 1.34), (0.08, 1.2)], (0, 0, 0.68), (0.902, 0.754, 0.771), ('#fbeedd', '#e9a7a0', '#d9776f'), '#5a3a3a')
    eye((-0.35, -0.77, 0.86), 0.16, colour='#4f8f86', turn=(83, 0, -16), holes=4, about=10)
    eye((0.36, -0.83, 0.88), 0.14, colour='#23202a', turn=(83, 0, 16))
    ball(0.07, at=(0, -0.94, 0.58), mat=paint('#d9707c', rough=0.35, coat=0.5), scale=(1.3, 0.6, 0.85))
    smile((0, -0.94, 0.53), 0.16, '#5a3a3a', down=0.08, thick=0.022)
    plush(0.95, (0, 0.05, -0.98), c, (1.06, 0.72, 0.9), long=0.045, seed=8)
    ring(0.52, 0.055, at=(0, -0.05, -0.16), mat=felt('#5d7f8c'))
    ball(0.13, at=(0, -0.66, -0.26), mat=metal('#e8b23a', 0.25))


def monster():
    """Nobody knows what it is meant to be."""
    c = '#8a5aa8'
    plush(0.85, (0, 0, 0.62), c, (1.12, 0.92, 1.0), long=0.24, count=5200, children=22, clump=0.55, tip='#c79be0', rough=0.16, seed=2, thick=1.3)
    for s in (-1, 1):
        for i in range(6):
            k = i / 5
            rod(0.17 - 0.15 * k * 0.85, 0.11, at=(s * (0.5 + 0.17 * k), 0, 1.4 + 0.46 * k), mat=felt('#f7e3b4' if i % 2 else '#e8935a'), turn=(0, s * 18, 0), top=0.17 - 0.15 * min(1, k + 0.2) * 0.85, round=0.01)
    eye((0, -0.98, 0.92), 0.36, colour='#fdf6e6', cotton=None, turn=(86, 0, 0), holes=4)
    eye((0.02, -1.14, 0.93), 0.19, colour='#1d1a22', cotton='#fdf6e6', turn=(86, 0, 0), holes=2, about=30)
    mouth = soft([(-0.44, 0.1), (-0.38, -0.12), (0, -0.24), (0.38, -0.12), (0.44, 0.1), (0, 0.03)], 3)
    pad(mouth, 0.08, (0, -0.96, 0.36), '#3a1c3e')
    for x, h in ((-0.17, 0.15), (0.2, 0.13)):
        pad([(-0.075, 0), (0.075, 0), (0.0, -h)][::-1], 0.05, (x, -1.03, 0.41), '#fffaf0')
    plush(0.95, (0, 0.05, -1.0), c, (1.05, 0.72, 0.9), long=0.24, count=4200, children=20, clump=0.55, tip='#c79be0', rough=0.16, seed=3, thick=1.3)


def dino():
    """A dinosaur, from before there were buttons."""
    c, frill, spike = '#5fb3ac', '#f2b66a', '#fdf0cf'
    n = 9
    for i in range(n):
        a = math.radians(-12 + i * 204 / (n - 1))
        tip = pad(soft([(-0.15, 0), (0.15, 0), (0.0, 0.3)], 1), 0.1, (1.03 * math.cos(a), 0.3, 0.72 + 1.0 * math.sin(a) * 0.98), spike)
        tip.rotation_euler = (math.radians(90), a * -1 + math.radians(90), 0)
    disc = [(1.08 * math.cos(math.radians(i * 6)), 1.04 * math.sin(math.radians(i * 6))) for i in range(60)]
    group([slab(disc, 0.16, mat=felt(c), round=0.06)] + [slab([(x * 0.86, y * 0.86) for x, y in disc], 0.05, at=(0, 0, 0.15), mat=felt(frill), round=0.02)]
          + running([(x * 0.78, y * 0.78) for x, y in disc], thread('#fff6e0'), z=0.2, long=0.1, gap=0.08, thick=0.016), at=(0, 0.36, 0.72), turn=(90, 0, 0))
    plush(0.66, (0, -0.05, 0.62), c, (1.0, 0.95, 1.0), long=0.035)
    plush(0.44, (0, -0.62, 0.36), c, (1.05, 0.9, 0.78), long=0.035, seed=3)
    for s in (-1, 1):
        for i in range(5):
            k = i / 4
            rod(0.115 - 0.095 * k, 0.125, at=(s * (0.3 + 0.05 * k), -0.5 - 0.16 * k, 1.08 + 0.42 * k), mat=felt(spike), turn=(18, s * 8, 0), top=0.115 - 0.095 * min(1, k + 0.25), round=0.008)
        eye((s * 0.3, -0.66, 0.8), 0.12, turn=(82, 0, s * 18))
        ball(0.03, at=(s * 0.13, -1.0, 0.44), mat=paint('#1f4a48', rough=0.8, coat=0))
        ball(0.12, at=(s * 0.4, -0.86, 0.26), mat=felt('#f29b8a'), scale=(1, 0.3, 0.75), turn=(0, 0, s * 40))
    rod(0.1, 0.24, at=(0, -0.93, 0.68), mat=felt(spike), turn=(30, 0, 0), top=0.02, round=0.01)
    sewn(eased([(-0.32, -0.92, 0.26), (0, -1.02, 0.14), (0.32, -0.92, 0.26)], 3), '#1f4a48', 0.026)
    plush(0.95, (0, 0.05, -1.0), c, (1.02, 0.72, 0.9), long=0.035, seed=6)
    plush(0.6, (0, -0.42, -1.0), frill, (0.95, 0.55, 1.05), long=0.03, seed=7)


TOYS = [bear, elephant, bunny, monster, fox, frog, sheep, sock, pig, lion, cat, dino]


def in_daylight():
    bpy.context.scene.view_settings.exposure = 0.28
    world('#ffffff', '#cdb795', 0.8)
    area((-3.0, -4.5, 4.5), (0, 0, 0.6), 2.4, 330, '#fff1dc')
    area((3.5, -3.0, 1.5), (0, 0, 0.6), 3, 60, '#d6e4ff')
    area((0.5, 3.5, 4), (0, 0, 1.0), 2.5, 190, '#fff8ea')
    camera((0, -9, 0.85), (0, 0, 0.62), ortho=FRAME, up='Y')
