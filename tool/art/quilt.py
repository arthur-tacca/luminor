"""What is behind the table in Homespun: hills of patchwork under a sky with
clouds of cotton wool. It is all sewn on, one layer on another, and lies in
the plane, seen from straight above.

In the fields grow buttons, those of one resource in each. The sun is a ball
of the golden wool, and one of the sheep has a fleece of it.
"""
import math
import random

import bpy
import numpy as np
from PIL import Image
from mathutils import Vector

import grounds
from buttons import BUTTONS, _circle, button, wool
from cloth import *
from kit import *

# How far it goes across and up.
WIDE, HIGH = 12.0, 5.0

# Cottons for the fields: the ground, what is printed on it, and which way.
FIELDS = [
    ('#a8b987', '#c0cda0', 'dots', 0.13), ('#e6d39a', '#f2e5bb', 'stripes', 0.11), ('#8ba069', '#9fb27d', 'checks', 0.15),
    ('#f0e4c6', '#d9c79c', 'dots', 0.17), ('#dcaaa0', '#ebc6bd', 'checks', 0.16), ('#a9c7bd', '#c3dbd2', 'stripes', 0.12),
    ('#b9c794', '#d0dab2', 'stripes', 0.1), ('#d9b777', '#e8cd97', 'dots', 0.12), ('#bba9c6', '#d0c2d8', 'dots', 0.15),
    ('#94a878', '#a9ba8f', 'plain', 0.1), ('#cf9a78', '#deb497', 'stripes', 0.13), ('#c6d3a4', '#b3c28c', 'checks', 0.14),
]


def dashes(points, colour, z=0.0, long=0.075, gap=0.055, thick=0.013, closed=True):
    """Running stitches, so many that each is only a bead, and all of them are
    one mesh."""
    line = [Vector((x, y)) for x, y in points]
    if closed:
        line.append(line[0])
    lengths = [0.0]
    for a, b in zip(line, line[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    count = max(1, round(lengths[-1] / (long + gap)))
    verts, faces = [], []
    around, along = 8, 6
    k = 0
    for i in range(count):
        s = lengths[-1] * (i + 0.5) / count
        while k < len(line) - 2 and lengths[k + 1] < s:
            k += 1
        way = line[k + 1] - line[k]
        p = line[k] + way * ((s - lengths[k]) / max(1e-6, way.length))
        way = way.normalized()
        side = Vector((-way.y, way.x))
        first = len(verts)
        for a in range(along + 1):
            t = math.pi * a / along
            c, r = -math.cos(t) * long / 2, math.sin(t) * thick
            for b in range(around):
                q = math.tau * b / around
                at = p + way * c + side * r * math.cos(q)
                verts.append((at.x, at.y, z + r * math.sin(q)))
        for a in range(along):
            for b in range(around):
                n = (b + 1) % around
                faces.append((first + a * around + b, first + a * around + n, first + (a + 1) * around + n, first + (a + 1) * around + b))
    mesh = bpy.data.meshes.new('dashes')
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(thread(colour))
    for f in mesh.polygons:
        f.use_smooth = True
    o = bpy.data.objects.new('dashes', mesh)
    bpy.context.collection.objects.link(o)
    return o


def stamped(g):
    """What is in a group as one mesh, to be put down as often as is wanted."""
    bpy.context.view_layer.update()
    seen = bpy.context.evaluated_depsgraph_get()
    verts, faces, kinds, mats = [], [], [], []
    for o in [c for c in bpy.context.scene.objects if c.parent == g]:
        mesh = o.evaluated_get(seen).to_mesh()
        first = len(verts)
        way = g.matrix_world.inverted() @ o.matrix_world
        verts += [tuple(way @ v.co) for v in mesh.vertices]
        own = list(o.data.materials)
        for f in mesh.polygons:
            faces.append([first + i for i in f.vertices])
            m = own[f.material_index]
            if m not in mats:
                mats.append(m)
            kinds.append(mats.index(m))
        o.evaluated_get(seen).to_mesh_clear()
    for o in [c for c in bpy.context.scene.objects if c.parent == g]:
        bpy.data.objects.remove(o)
    bpy.data.objects.remove(g)
    mesh = bpy.data.meshes.new('stamped')
    mesh.from_pydata(verts, [], faces)
    for m in mats:
        mesh.materials.append(m)
    for f, k in zip(mesh.polygons, kinds):
        f.material_index = k
        f.use_smooth = True
    mesh.update()
    # Smooth where it is round, and sharp where it has an edge.
    mesh.set_sharp_from_angle(angle=math.radians(40))
    return mesh


def inset(points, by):
    """The outline drawn in by [by]. What would cross itself at a corner is
    left out."""
    n = len(points)
    rim = [Vector(p) for p in points]

    def near(p):
        least = 9.0
        for a, b in zip(rim, rim[1:] + rim[:1]):
            d = b - a
            t = max(0.0, min(1.0, (p - a).dot(d) / max(1e-9, d.length_squared)))
            least = min(least, (a + d * t - p).length)
        return least

    out = []
    for i in range(n):
        a, b, c = rim[i - 1], rim[i], rim[(i + 1) % n]
        u, v = b - a, c - b
        if u.length < 1e-6 or v.length < 1e-6:
            continue
        nu, nv = Vector((-u.y, u.x)).normalized(), Vector((-v.y, v.x)).normalized()
        m = nu + nv
        m = m.normalized() if m.length > 1e-3 else nu
        p = b + m * by / max(0.5, m.dot(nu))
        if near(p) > by * 0.96:
            out.append(tuple(p))
    return out


class Hill:
    """One layer of fields. [top] is the line of its crest. The lines between
    the fields come nearer to one another towards it, as if it went back."""
    def __init__(self, top, foot, z, columns, rows, lean, seed, fields, deep=0.16):
        self.top, self.foot, self.z, self.deep = top, foot, z, deep
        self.columns, self.rows, self.lean, self.fields = columns, rows, lean, fields
        self.rand = random.Random(seed)
        self.marks = [i / rows for i in range(rows + 1)]

    def at(self, u, v):
        """The point [u] of the way across and [v] of the way up."""
        x0 = -WIDE / 2 - 0.6 + u * (WIDE + 1.2)
        # Fields that lie further up look narrower, so their sides lean.
        x = x0 + self.lean * (v - 0.5) * math.sin(u * math.pi * 1.7 + 0.4)
        high = self.top(x) - self.foot
        k = 1 - (1 - v) ** 1.75
        return x, self.foot + high * k + 0.05 * math.sin(x * 2.1 + v * 5) * (1 - v)

    def sew(self, stitched='#fbf3e0'):
        rim = [self.at(i / 80, 1) for i in range(81)]
        slab([*rim[::-1], (-WIDE / 2 - 1, self.foot - 0.2), (WIDE / 2 + 1, self.foot - 0.2)], 0.05, at=(0, 0, self.z - 0.04), mat=felt('#a8a57c'), round=0.01)
        self.cells = {}
        for r in range(self.rows):
            count = self.columns + r
            line = [0.0] + [(i + self.rand.uniform(-0.18, 0.18)) / count for i in range(1, count)] + [1.0]
            for c in range(count):
                u0, u1, v0, v1 = line[c], line[c + 1], self.marks[r], self.marks[r + 1]
                n = 8
                cell = [self.at(u0 + (u1 - u0) * i / n, v0) for i in range(n)] + [self.at(u1, v0 + (v1 - v0) * i / n) for i in range(n)]
                cell += [self.at(u1 + (u0 - u1) * i / n, v1) for i in range(n)] + [self.at(u0, v1 + (v0 - v1) * i / n) for i in range(n)]
                cell = inset(cell, 0.012)
                kind = self.fields[self.rand.randrange(len(self.fields))]
                while kind in (self.cells.get((r, c - 1), (None,))[0], self.cells.get((r - 1, c), (None,))[0], self.cells.get((r - 1, max(0, c - 1)), (None,))[0]):
                    kind = self.fields[self.rand.randrange(len(self.fields))]
                self.cells[r, c] = (kind, cell)
                ground, second, pattern, size = kind
                stuffed(cell, self.deep, printed(ground, second, pattern, size, turn=self.rand.choice((0, 20, 45, 70, -30))), fine=0.035, soft_=9).location.z = self.z
                dashes(inset(cell, 0.1), stitched, z=self.z + self.deep + 0.004, long=0.075, gap=0.055, thick=0.013)
        return self


def pompom(x, y, z, r, colour, seed=1, trunk=0.5):
    twine([(x, y - r - trunk, z - 0.05), (x + 0.02, y - r - trunk / 2, z), (x, y - r * 0.6, z)], 0.045, yarn('#8a6244'))
    o = ball(r * 0.8, at=(x, y, z + r * 0.4), scale=(1, 1, 0.8))
    o.data.materials.append(felt(colour))
    return fur(o, colour, long=r * 0.42, count=1400, children=22, clump=0.35, rough=0.16, seed=seed, thick=1.6)


def fir(x, y, z, size, colour):
    """A tree cut out of felt, in three."""
    twine([(x, y - 0.18 * size, z), (x, y, z + 0.02)], 0.05 * size, yarn('#8a6244'))
    for i in range(3):
        w, h = (0.42 - 0.09 * i) * size, 0.42 * size
        y0 = y + i * 0.24 * size
        points = soft([(x - w, y0), (x + w, y0), (x + 0.03, y0 + h), (x - 0.03, y0 + h)], 2)
        slab(points, 0.05, at=(0, 0, z + 0.03 * i), mat=felt(colour), round=0.02)
        dashes(inset(points, 0.045 * size), '#f3efd6', z=z + 0.03 * i + 0.055, long=0.05, gap=0.04, thick=0.009)


def sheep(x, y, z, size, fleece='#fffaf0', face='#5d4a44', way=1, seed=1):
    parts = []
    for dx in (-0.13, -0.05, 0.07, 0.15):
        parts.append(tube([(dx, -0.1, 0.03), (dx, -0.27, 0.02)], 0.022, yarn(face), smooth=False))
    body = ball(0.19, at=(0, 0, 0.08), scale=(1.25, 0.92, 0.8))
    body.data.materials.append(felt(fleece))
    fur(body, fleece, long=0.055, count=900, children=18, clump=0.75, curl=0.02, rough=0.1, seed=seed, root=0.88)
    parts.append(body)
    parts.append(ball(0.085, at=(0.25, 0.08, 0.16), mat=felt(face), scale=(0.95, 1.15, 0.8), turn=(0, 0, -25)))
    parts.append(ball(0.04, at=(0.19, 0.12, 0.2), mat=felt(face), scale=(1.5, 0.6, 0.6), turn=(0, 0, 20)))
    parts.append(ball(0.014, at=(0.275, 0.11, 0.235), mat=paint('#fffaf0', rough=0.3)))
    return group(parts, at=(x, y, z), scale=(size * way, size, size))


def cottage(x, y, z, size=1.0):
    parts = [
        slab([(-0.36, -0.3), (0.36, -0.3), (0.36, 0.16), (-0.36, 0.16)], 0.09, mat=felt('#f6ecd6'), round=0.02),
        slab([(0.18, 0.2), (0.32, 0.2), (0.32, 0.62), (0.18, 0.62)], 0.06, mat=felt('#b77a5c'), round=0.02),
        slab(soft([(-0.5, 0.1), (0.5, 0.1), (0.3, 0.5), (-0.3, 0.5)], 1), 0.08, at=(0, 0, 0.05), mat=printed('#c9694e', '#dd8a70', 'dots', 0.1), round=0.025),
        slab(soft([(-0.26, -0.3), (-0.06, -0.3), (-0.06, 0.0), (-0.26, 0.0)], 1), 0.05, at=(0, 0, 0.06), mat=felt('#5d8f8a'), round=0.015),
        slab(_circle(0.15, -0.06, 0.1, 24), 0.05, at=(0, 0, 0.06), mat=felt('#f2c65a'), round=0.015),
    ]
    g = group(parts, at=(x, y, z), scale=size)
    g.rotation_euler = (0, 0, math.radians(3))
    # Its smoke is wool.
    s = size
    twine(eased([(x + 0.23 * s, y + 0.62 * s, z + 0.03), (x + 0.34 * s, y + 0.82 * s, z + 0.03), (x + 0.16 * s, y + 0.98 * s, z + 0.03), (x + 0.36 * s, y + 1.16 * s, z + 0.03), (x + 0.24 * s, y + 1.32 * s, z + 0.03)], 3), 0.032 * s, yarn('#fbf6ec'))
    return g


_grown = {}


def crop(cell, kind, z, size=0.085, apart=0.26):
    """A field of buttons, in rows, on stalks of thread."""
    xs, ys = [p[0] for p in cell], [p[1] for p in cell]
    rim = [Vector(p) for p in cell]

    def room(x, y):
        odd, near = False, 9
        for a, b in zip(rim, rim[1:] + rim[:1]):
            if (a.y > y) != (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x:
                odd = not odd
            d = b - a
            t = max(0, min(1, (Vector((x, y)) - a).dot(d) / max(1e-9, d.length_squared)))
            near = min(near, (a + d * t - Vector((x, y))).length)
        return near if odd else -near

    row, y = 0, min(ys) + 0.1
    while y < max(ys):
        x = min(xs) + (row % 2) * apart / 2
        while x < max(xs):
            if room(x, y) > 0.1 + size * 0.8 and room(x, y - 0.13) > 0.1:
                tube([(x, y - 0.13, z), (x, y, z + 0.02)], 0.015, thread('#5f7a45'), smooth=False)
                o = bpy.data.objects.new(kind, _grown[kind])
                bpy.context.collection.objects.link(o)
                o.scale = (size,) * 3
                o.location = (x, y, z + 0.03)
            x += apart
        y += apart * 0.86
        row += 1


def hills():
    far = Hill(lambda x: 3.05 + 0.42 * math.sin(x * 0.62 + 0.6) + 0.12 * math.sin(x * 1.7), 1.2, 0.0, 9, 2, 0.5, 5,
               [(g, s, p, z) for g, s, p, z in (('#b9ccb4', '#cbd9c5', 'dots', 0.12), ('#c9d3b6', '#d8dfc9', 'stripes', 0.1), ('#a9c3b9', '#bdd2c8', 'checks', 0.12), ('#d8d3b8', '#e5e1cb', 'dots', 0.14),
                                                ('#bccbd0', '#cedade', 'stripes', 0.1))], deep=0.1).sew('#f6f3e6')
    middle = Hill(lambda x: 2.05 + 0.55 * math.sin(x * 0.55 - 1.5) + 0.1 * math.sin(x * 1.3 + 1), 0.3, 0.22, 8, 2, 0.9, 11, FIELDS, deep=0.15).sew()
    near = Hill(lambda x: 1.0 + 0.36 * math.sin(x * 0.5 + 2.2) + 0.08 * math.sin(x * 1.1), -1.0, 0.5, 7, 2, 1.2, 23, FIELDS, deep=0.18).sew()
    return far, middle, near


def country():
    far, middle, near = hills()

    def on(h, x, v=1.0):
        """Where a thing stands at [x], [v] of the way up a hill."""
        return h.foot + (h.top(x) - h.foot) * (1 - (1 - v) ** 1.75)

    # The sun comes up behind the hills. Its rays are sewn. It is far to the
    # right, beyond whatever stands in the middle of a screen.
    sx, sy = 4.6, 3.64
    g = wool(r=0.56, tail=False)
    g.location = (sx, sy, -0.35)
    for i in range(22):
        a = math.tau * (i + 0.5) / 22
        r0, r1 = 0.78, 1.32 if i % 2 else 1.1
        dashes([(sx + r0 * math.cos(a), sy + r0 * math.sin(a)), (sx + r1 * math.cos(a), sy + r1 * math.sin(a))], '#f0b23a', z=-0.06, long=0.11, gap=0.05, thick=0.022, closed=False)

    for x, r, c, s in ((-5.3, 0.27, '#8fb08c', 1), (-4.75, 0.22, '#a9c29a', 2), (-1.35, 0.24, '#93b39a', 3), (0.55, 0.2, '#b1c79c', 4), (1.0, 0.26, '#8dad93', 5), (2.75, 0.2, '#a5bf9c', 6)):
        pompom(x, on(far, x) + r + 0.16, 0.1, r, c, seed=s, trunk=0.22)
    for x, r, c, s in ((-3.4, 0.33, '#6f9a58', 7), (-2.75, 0.26, '#d98b52', 8), (2.35, 0.3, '#7da35f', 9), (3.62, 0.35, '#c96f5a', 10), (4.12, 0.25, '#8aa85e', 11)):
        pompom(x, on(middle, x) + r + 0.2, 0.34, r, c, seed=s, trunk=0.3)
    fir(-5.5, on(middle, -5.5) - 0.06, 0.4, 0.95, '#5f8a6a')
    fir(-4.95, on(middle, -4.95) - 0.12, 0.4, 0.75, '#74996f')
    fir(5.4, on(middle, 5.4) - 0.08, 0.4, 0.85, '#5f8a6a')
    fir(5.85, on(middle, 5.85) - 0.14, 0.4, 0.68, '#74996f')
    cottage(0.3, on(middle, 0.3) + 0.12, 0.4, 0.92)

    # What is grown: buttons, each kind in fields of its own.
    _grown.clear()
    _grown.update((kind, stamped(button(kind))) for kind in BUTTONS)
    wanted = {('m', 1): 'red', ('m', 3): 'white', ('m', 6): 'blue', ('n', 1): 'blue', ('n', 2): 'green', ('n', 4): 'red', ('n', 5): 'black', ('m', 5): 'black', ('m', 0): 'green', ('n', 6): 'white', ('n', 0): 'white'}
    for (which, c), kind in wanted.items():
        h = middle if which == 'm' else near
        cell = h.cells.get((1, c))
        if cell:
            crop(cell[1], kind, h.z + h.deep * 0.95, 0.092 if which == 'm' else 0.118, 0.235 if which == 'm' else 0.3)

    # The flock, and one with a golden fleece.
    for i, (x, v, s, way) in enumerate(((-1.95, 0.86, 0.95, 1), (-1.35, 0.72, 1.05, -1), (-0.75, 0.9, 0.9, 1), (3.0, 0.62, 1.0, -1))):
        sheep(x, on(middle, x, v) + 0.1, 0.42, s, way=way, seed=i)
    sheep(1.45, on(middle, 1.45, 0.74) + 0.12, 0.42, 1.15, fleece='#f0b030', way=-1, seed=9)


def cloud(x, y, size, seed):
    """Cotton wool, pulled apart a little."""
    r = random.Random(seed)
    puffs = [(-0.06, 0.16, 0.44), (0.42, 0.1, 0.34), (-0.53, 0.0, 0.33), (0.8, -0.08, 0.25), (-0.9, -0.12, 0.2), (0.12, -0.1, 0.34), (-0.3, -0.12, 0.3), (0.5, -0.14, 0.28)]
    way = r.choice((-1, 1))
    for i, (dx, dy, rr) in enumerate(puffs):
        o = ball(rr * size, at=(x + way * dx * size, y + dy * size * r.uniform(0.8, 1.1), 0.12 * size), scale=(1.05, 1.0, 1.0))
        # Lumpy, as it was pulled.
        lumps = bpy.data.textures.new('lumps', 'CLOUDS')
        lumps.noise_scale, lumps.noise_depth = rr * size * 0.55, 2
        m = o.modifiers.new('lumps', 'DISPLACE')
        m.texture, m.texture_coords = lumps, 'GLOBAL'
        m.strength, m.mid_level = rr * size * 0.5, 0.45
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier='lumps')
        o.data.materials.append(felt('#ffffff'))
        fur(o, '#ffffff', long=0.05 * size, count=700, children=40, thick=0.2, clump=0, rough=0.5, seed=seed * 10 + i, root=0.94, stray=0.003 * size)


# Where they are in a sky that is one unit to every side of its middle. A
# screen shows a part of that, across the whole width or the whole height. In
# each the upper left is clear, for the name of the game.
CLOUDS = [(-0.34, 0.47, 0.2, 1), (0.12, 0.62, 0.17, 2), (0.9, 0.22, 0.24, 3), (-0.16, 0.08, 0.2, 4), (-0.84, 0.04, 0.22, 5), (0.34, -0.17, 0.2, 6), (0.62, 0.76, 0.17, 7)]


def clouds():
    for c in CLOUDS:
        cloud(*c)
    lit(-0.3)
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
    camera((0, 0, 9), ortho=2.0)


def sky(size):
    """What the clouds are on: pale cotton, quilted in diamonds. It needs no
    Blender."""
    # Drawn twice as large, for the seams to have smooth edges.
    n = size * 2
    x, y = grounds.field(n, n)
    apart, lean = 0.118, math.radians(56)
    high = np.ones_like(x)
    sewn = np.zeros_like(x)
    for way in (-1, 1):
        across = (x * math.sin(lean) + way * y * math.cos(lean)) / apart
        far = (x * math.cos(lean) - way * y * math.sin(lean)) / apart
        off = np.abs(across - np.round(across)) * apart
        high *= 1 - 0.85 * np.exp(-off / 0.017)
        # Stitches run along the seams, from one crossing to the next.
        step = far * 7
        dash = np.abs(step - np.floor(step) - 0.5)
        sewn = np.maximum(sewn, grounds.smooth(0.0015, 0.0008, off) * grounds.smooth(0.33, 0.28, dash))
    # The light comes from the upper left.
    down, along = np.gradient(high, 1 / n)
    steep = 0.85 * down + 0.5 * along
    base = grounds.mix(grounds.hexed('#93c9d8')[None, None], grounds.hexed('#deece5')[None, None], grounds.smooth(0.0, 0.95, y))
    a = base * (1 + 0.0021 * steep + 0.05 * (high - 0.9))[..., None]
    a = grounds.mix(a, grounds.hexed('#f9fcf7')[None, None], 0.55 * sewn)
    a = np.clip(a, 0, 1).astype(np.float32)
    return np.dstack([np.asarray(Image.fromarray(a[..., k]).resize((size, size), Image.BOX)) for k in range(3)])


def lit(exposure=0.1):
    bpy.context.scene.view_settings.exposure = exposure
    world('#ffffff', '#e2d6bc', 0.85)
    area((-6, 8, 9), (0, 1.5, 0), 4.0, 900, '#fff2dc')
    area((7, -3, 7), (0, 1.5, 0), 5, 120, '#dbe8ff')


def stage():
    lit()
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.08))
    bpy.context.object.is_shadow_catcher = True
    camera((0, HIGH / 2, 14), (0, HIGH / 2, 0), ortho=WIDE)
