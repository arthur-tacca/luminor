"""Figures that are sculpted: lumps of clay that run into one another, hollows
pressed into them, and paint on it all. They are worked out as how far each point
of a block of clay is from the surface, and only made into a mesh in the end.

    pip install scikit-image scipy

A shape is a function that says of some points, an array of (x, y, z), how far
each is outside of it, or inside if that is less than nothing.
"""
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes

from stuff import *


def turn3(x=0, y=0, z=0):
    return np.array(Euler(tuple(math.radians(a) for a in (x, y, z))).to_matrix())


# ---- shapes. Each knows the box that it is in, too, as (low, high).

class Shape:
    def __init__(self, far, low, high):
        self.far, self.low, self.high = far, np.array(low, float), np.array(high, float)


def _boxed(points, reach):
    p = np.array(points, float)
    return p.min(0) - reach, p.max(0) + reach


def lump(at, r, turn=(0, 0, 0)):
    """An egg: [r] is how far it goes to each side."""
    at, r = np.array(at, float), np.array((r,) * 3 if np.isscalar(r) else r, float)
    m = turn3(*turn)

    def far(p):
        q = (p - at) @ m / r
        k = np.linalg.norm(q, axis=-1)
        g = np.linalg.norm(q / r, axis=-1)
        return np.where(k > 1e-6, k * (k - 1) / np.maximum(g, 1e-6), -r.min())
    big = np.abs(m) @ r
    return Shape(far, at - big, at + big)


def bar(a, b, r, s=None):
    """From one point to another, [r] thick at the first and [s] at the second."""
    a, b, s = np.array(a, float), np.array(b, float), r if s is None else s
    d = b - a

    def far(p):
        t = np.clip((p - a) @ d / max(d @ d, 1e-9), 0, 1)
        return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (r + (s - r) * t)
    return Shape(far, np.minimum(a - r, b - s), np.maximum(a + r, b + s))


def limb(points, radii):
    """Along a line of points, as thick at each as [radii] say."""
    line = np.array(points, float)
    r = np.array(radii, float) if not np.isscalar(radii) else np.full(len(line), float(radii))
    # Finer, and round at its bends.
    from scipy.interpolate import CubicSpline
    if len(line) > 2:
        t = np.linspace(0, 1, len(line))
        u = np.linspace(0, 1, 7 * (len(line) - 1) + 1)
        line, r = CubicSpline(t, line)(u), np.maximum(np.interp(u, t, r), 0.001)
    bars = [bar(a, b, p, q) for a, b, p, q in zip(line, line[1:], r, r[1:])]

    def far(p):
        return np.min([b.far(p) for b in bars], axis=0)
    return Shape(far, np.min([b.low for b in bars], 0), np.max([b.high for b in bars], 0))


def block(at, size, round=0.05, turn=(0, 0, 0)):
    at, half, m = np.array(at, float), np.array(size, float) / 2 - round, turn3(*turn)

    def far(p):
        q = np.abs((p - at) @ m) - half
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - round
    big = np.abs(m) @ (half + round)
    return Shape(far, at - big, at + big)


def spike(a, b, r, tip=0.01):
    return bar(a, b, r, tip)


def hoop(at, r, thick, turn=(0, 0, 0)):
    """A ring that lies in the plane until it is [turn]ed."""
    at, m = np.array(at, float), turn3(*turn)

    def far(p):
        q = (p - at) @ m
        return np.hypot(np.hypot(q[..., 0], q[..., 1]) - r, q[..., 2]) - thick
    return Shape(far, at - r - thick, at + r + thick)


def leaf(at, long, wide, thick, turn=(0, 0, 0), bend=0.0):
    """Flat and pointed at both ends, as an ear or a feather: it stands up from
    [at], and is bent towards the viewer."""
    at, m = np.array(at, float), turn3(*turn)

    def far(p):
        q = (p - at) @ m
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        t = np.clip(z / long, 0, 1)
        w = wide * np.sin(math.pi * np.clip(t, 0.0, 1.0) ** 0.75) ** 0.8 + 1e-3
        y = y + bend * t * t
        k = np.sqrt((x / w) ** 2 + (y / thick) ** 2)
        d = (k - 1) * thick * 0.9
        return np.maximum(d, np.maximum(-z, z - long) - 0.001)
    big = np.abs(m) @ np.array([wide, thick + abs(bend), long])
    return Shape(far, at - big, at + big)


def _edge(line):
    """How far points of a plane are from being inside of a closed line."""
    a = np.array(line, float)
    b = np.roll(a, -1, 0)
    d = b - a
    dd = np.maximum((d * d).sum(1), 1e-12)

    def far(u, v):
        x, y = u[..., None] - a[:, 0], v[..., None] - a[:, 1]
        t = np.clip((x * d[:, 0] + y * d[:, 1]) / dd, 0, 1)
        near = np.sqrt(((x - t * d[:, 0]) ** 2 + (y - t * d[:, 1]) ** 2).min(-1))
        above = v[..., None] >= a[:, 1]
        cross = (above != (v[..., None] >= b[:, 1])) & (u[..., None] < d[:, 0] * y / np.where(np.abs(d[:, 1]) < 1e-12, 1e-12, d[:, 1]) + a[:, 0])
        return np.where(cross.sum(-1) % 2 == 1, -near, near)
    return far


def sheet_(line, thick, bend=None, at=(0, 0, 0), turn=(0, 0, 0), round=0.012, ease=1.0):
    """What is cut along a [line] of (x, z) and stands up at [at]. [bend] says how far
    away from the viewer each part of it is. Where that is steep, [ease] is less."""
    at, m, edge = np.array(at, float), turn3(*turn), _edge(line)
    bend = bend or (lambda x, z: 0 * x)
    p = np.array(line, float)

    def far(q):
        q = (q - at) @ m
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        w = np.stack([edge(x, z), np.abs(y - bend(x, z)) * ease - thick / 2], -1) + round
        return np.linalg.norm(np.maximum(w, 0), axis=-1) + np.minimum(w.max(-1), 0) - round
    x, z = np.meshgrid(np.linspace(p[:, 0].min(), p[:, 0].max(), 12), np.linspace(p[:, 1].min(), p[:, 1].max(), 12))
    y = bend(x, z)
    corners = np.array([(a, b, c) for a in (p[:, 0].min(), p[:, 0].max()) for b in (y.min() - thick, y.max() + thick) for c in (p[:, 1].min(), p[:, 1].max())]) @ m.T + at
    return Shape(far, corners.min(0), corners.max(0))


def also(a, *more, k=0.0):
    """Only what is in all of them."""
    def far(p):
        d = a.far(p)
        for b in more:
            e = b.far(p)
            d = np.maximum(d, e) if not k else (lambda h: e + (d - e) * h + k * h * (1 - h))(np.clip(0.5 + 0.5 * (d - e) / k, 0, 1))
        return d
    return Shape(far, np.max([s.low for s in (a, *more)], 0), np.min([s.high for s in (a, *more)], 0))


def without(a, *more):
    def far(p):
        return np.max([a.far(p)] + [-b.far(p) for b in more], axis=0)
    return Shape(far, a.low, a.high)


def side(at, way):
    """All that is on this side of a plane: beyond it, the way that it looks, is out."""
    at, way = np.array(at, float), np.array(way, float)
    way = way / np.linalg.norm(way)
    return Shape(lambda p: (p - at) @ way, (-9,) * 3, (9,) * 3)


def grown(a, by):
    return Shape(lambda p: a.far(p) - by, a.low - by, a.high + by)


def shell(a, inner, outer):
    """What lies on something, from so far out to so far."""
    return Shape(lambda p: np.abs(a.far(p) - (inner + outer) / 2) - (outer - inner) / 2, a.low - outer, a.high + outer)


def swung(a, degrees, down=0.0):
    """Turned about the line that goes up through the middle, and then so much lower."""
    m, by = turn3(0, 0, degrees), np.array([0, 0, down])
    corners = np.array([(x, y, z) for x in (a.low[0], a.high[0]) for y in (a.low[1], a.high[1]) for z in (a.low[2], a.high[2])]) @ m.T - by
    return Shape(lambda p: a.far((p + by) @ m), corners.min(0), corners.max(0))


def strip(at, way, wide):
    """What is near to a plane."""
    at, way = np.array(at, float), np.array(way, float)
    way = way / np.linalg.norm(way)
    return Shape(lambda p: np.abs((p - at) @ way) - wide / 2, (-9,) * 3, (9,) * 3)


def both(make):
    """One at the left and one at the right: [make] is told which side."""
    return [make(-1), make(1)]


# ---- noise

_rnd = np.random.default_rng(12).uniform(-1, 1, (48, 48, 48)).astype(np.float32)


def rough(p, scale=1.0, seed=0, octaves=3):
    """From -1 to 1, with [scale] hills to a unit."""
    out, amp, total = 0.0, 1.0, 0.0
    q = np.moveaxis(np.asarray(p, np.float32), -1, 0) * scale + 7.3 * seed + 100
    for _ in range(octaves):
        out = out + amp * map_coordinates(_rnd, q.reshape(3, -1), order=1, mode='grid-wrap').reshape(q.shape[1:])
        total += amp
        q, amp = q * 2.03 + 11.7, amp / 2
    return out / total * 1.6


# ---- the clay

class Clay:
    """What is done to it is done in order, and once more to every corner of the mesh
    for its colour."""

    def __init__(self, colour='#c8b090'):
        self.does, self.colour = [], colour

    def add(self, shapes, colour=None, k=0.06, soft=None, grain=None):
        """More clay, that runs into what there is over a width of [k], and its colour
        over [soft]."""
        for s in shapes if isinstance(shapes, (list, tuple)) else [shapes]:
            self.does.append(('add', s, None if colour is None else lin(colour), k, k if soft is None else soft, grain))
        return self

    def cut(self, shapes, colour=None, k=0.03):
        """Presses a shape into it."""
        for s in shapes if isinstance(shapes, (list, tuple)) else [shapes]:
            self.does.append(('cut', s, None if colour is None else lin(colour), k, k, None))
        return self

    def dye(self, shapes, colour, soft=0.05, much=1.0):
        """Only paint, wherever the surface is in there."""
        for s in shapes if isinstance(shapes, (list, tuple)) else [shapes]:
            self.does.append(('dye', s, lin(colour), much, soft, None))
        return self

    def worked(self, amount, where=None):
        """Raised and lowered by what [amount] says of each point."""
        self.does.append(('work', where, amount, 0, 0, None))
        return self

    def dyed(self, do):
        """[do] is given the points, the colours and which way is out, and gives colours."""
        self.does.append(('hue', None, do, 0, 0, None))
        return self

    def shape(self):
        """All that there is by now, as a shape."""
        now = Clay()
        now.does = list(self.does)
        adds = [s for what, s, *_ in now.does if what == 'add']
        return Shape(lambda p: now._at(p.reshape(-1, 3)).reshape(p.shape[:-1]) if p.size > 60000 else now._far(p),
                     np.min([s.low for s in adds], 0) - 0.05, np.max([s.high for s in adds], 0) + 0.05)

    def _far(self, p):
        """For the points of a small block."""
        d = np.full(p.shape[:-1], 9.0, np.float32)
        lo, hi = p.reshape(-1, 3).min(0), p.reshape(-1, 3).max(0)
        for what, s, c, k, _, _ in self.does:
            if what in ('add', 'cut'):
                reach = k + 0.12
                if np.any(s.low - reach > hi) or np.any(s.high + reach < lo):
                    continue
                e = s.far(p).astype(np.float32)
                if what == 'add':
                    h = np.clip(0.5 + 0.5 * (d - e) / max(k, 1e-6), 0, 1)
                    d = d + (e - d) * h - k * h * (1 - h)
                else:
                    h = np.clip(0.5 - 0.5 * (d + e) / max(k, 1e-6), 0, 1)
                    d = d + (-e - d) * h + k * h * (1 - h)
            elif what == 'work':
                near = np.abs(d) < 0.12
                if near.any():
                    q = p[near]
                    a = c(q)
                    if s is not None:
                        a = a * np.clip(0.5 - s.far(q) / 0.12, 0, 1)
                    d[near] -= a
        return d

    def _hue(self, p, out):
        d = np.full(len(p), 9.0)
        c = np.tile(lin(self.colour), (len(p), 1))
        for what, s, colour, k, soft, grain in self.does:
            if what == 'add':
                e = s.far(p)
                if colour is not None:
                    h = np.clip(0.5 + 0.5 * (d - e) / max(soft, 1e-6), 0, 1)[:, None]
                    c = c + (colour - c) * h
                h = np.clip(0.5 + 0.5 * (d - e) / max(k, 1e-6), 0, 1)
                d = d + (e - d) * h - k * h * (1 - h)
            elif what == 'cut':
                e = s.far(p)
                if colour is not None:
                    h = np.clip(0.5 - e / max(soft, 1e-6) / 2, 0, 1)[:, None]
                    c = c + (colour - c) * h
            elif what == 'dye':
                h = np.clip(0.5 - s.far(p) / max(soft, 1e-6), 0, 1)[:, None] * k
                c = c + (colour - c) * h
            elif what == 'hue':
                c = colour(p, c, out)
        return c

    def mesh(self, mat, fine=0.012, low=None, high=None, thin=True, apart=()):
        """As a solid, with a corner about every [fine]. If there are shapes to be [apart],
        whatever lies in one of those is another solid. Nothing shows where the two meet."""
        adds = [s for what, s, *_ in self.does if what == 'add']
        low = np.min([s.low for s in adds], 0) - 0.08 if low is None else np.array(low, float)
        high = np.max([s.high for s in adds], 0) + 0.08 if high is None else np.array(high, float)
        n = np.ceil((high - low) / fine).astype(int) + 1
        # First roughly, so that only what is near the surface is worked out well.
        step = 16
        d = np.full(tuple(n), 9.0, np.float32)
        axes = [low[i] + fine * np.arange(n[i]) for i in range(3)]
        for i in range(0, n[0], step):
            for j in range(0, n[1], step):
                for k in range(0, n[2], step):
                    part = np.s_[i:i + step + 1, j:j + step + 1, k:k + step + 1]
                    a, b, c = axes[0][i:i + step + 1], axes[1][j:j + step + 1], axes[2][k:k + step + 1]
                    middle = np.array([[a[len(a) // 2], b[len(b) // 2], c[len(c) // 2]]])
                    if abs(self._far(middle[None])[0, 0]) > fine * step * 1.1 + 0.12:
                        d[part] = np.sign(self._far(middle[None])[0, 0]) * 9
                        continue
                    p = np.stack(np.meshgrid(a, b, c, indexing='ij'), -1)
                    d[part] = self._far(p)
        v, f, out, _ = marching_cubes(d, 0.0, spacing=(fine,) * 3, gradient_direction='ascent')
        v = v + low
        # Which way is out, better than the mesh knows it.
        e = 0.5 * fine
        g = np.stack([self._at(v + e * np.eye(3)[i]) - self._at(v - e * np.eye(3)[i]) for i in range(3)], -1)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        hue = self._hue(v, g)
        o = _solid(v, f, hue, mat)
        if not apart:
            return o
        # At their edges, too, both of them face the way that the whole does.
        ways = np.empty(3 * len(v), np.float32)
        o.data.vertices.foreach_get('normal', ways)
        bpy.data.meshes.remove(o.data)
        there = (np.min([s.far(v) for s in apart], 0) < 0)[f].any(1)
        parts = [_solid(v, some, hue, mat) for some in (f[~there], f[there])]
        for o in parts:
            o.data.normals_split_custom_set_from_vertices(ways.reshape(-1, 3))
        return parts

    def _at(self, p):
        """The same for points that lie anywhere, in lots of those that are close."""
        out = np.empty(len(p), np.float32)
        key = np.floor(p / 0.25).astype(int)
        order = np.lexsort(key.T)
        key = key[order]
        cuts = np.flatnonzero(np.any(np.diff(key, axis=0), axis=1)) + 1
        for some in np.split(order, cuts):
            out[some] = self._far(p[some])
        return out


def _solid(v, f, colours, mat):
    m = bpy.data.meshes.new('clay')
    m.vertices.add(len(v))
    m.vertices.foreach_set('co', v.astype(np.float32).ravel())
    m.loops.add(3 * len(f))
    m.loops.foreach_set('vertex_index', f[:, ::-1].astype(np.int32).ravel())
    m.polygons.add(len(f))
    m.polygons.foreach_set('loop_start', np.arange(0, 3 * len(f), 3, dtype=np.int32))
    m.polygons.foreach_set('use_smooth', np.ones(len(f), bool))
    m.update(calc_edges=True)
    tone = m.color_attributes.new('tone', 'FLOAT_COLOR', 'POINT')
    c = np.ones((len(v), 4), np.float32)
    c[:, :3] = np.clip(colours, 0, 2)
    tone.data.foreach_set('color', c.ravel())
    m.materials.append(mat)
    o = bpy.data.objects.new('clay', m)
    bpy.context.collection.objects.link(o)
    return o


def painted_clay(rough_=0.42, coat=0.25, wash=0.55, edge=0.3, bump=(60, 0.08), **more):
    """Paint as on a small figure that somebody has painted by hand: it has run into
    the hollows, where it is darker, and is lighter along the edges."""
    m = toned(rough_, coat, bump, **more)
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    was = b.inputs['Base Color'].links[0].from_socket
    dark, mix, light, add = n.new('ShaderNodeAmbientOcclusion'), n.new('ShaderNodeMix'), n.new('ShaderNodeNewGeometry'), n.new('ShaderNodeMix')
    dark.inputs['Distance'].default_value, dark.samples = 0.22, 8
    ramp = n.new('ShaderNodeMapRange')
    ramp.inputs['From Min'].default_value, ramp.inputs['From Max'].default_value = 0.25, 0.9
    ramp.inputs['To Min'].default_value, ramp.inputs['To Max'].default_value = 1 - wash, 1.0
    l.new(dark.outputs['AO'], ramp.inputs['Value'])
    mix.data_type, mix.blend_type = 'RGBA', 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1
    l.new(was, mix.inputs[6])
    l.new(ramp.outputs[0], mix.inputs[7])
    up = n.new('ShaderNodeMapRange')
    up.inputs['From Min'].default_value, up.inputs['From Max'].default_value = 0.52, 0.6
    up.inputs['To Max'].default_value = edge
    l.new(light.outputs['Pointiness'], up.inputs['Value'])
    add.data_type, add.blend_type = 'RGBA', 'SCREEN'
    l.new(up.outputs[0], add.inputs['Factor'])
    l.new(mix.outputs[2], add.inputs[6])
    l.new(mix.outputs[2], add.inputs[7])
    l.new(add.outputs[2], b.inputs['Base Color'])
    return m
