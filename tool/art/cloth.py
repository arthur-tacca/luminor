"""What Homespun is made of: felt, thread, wool, buttons and the fur of soft
toys.

Whatever is flat lies in the plane, facing up, as in the rest of the kit.
"""
import math
import random

import bpy
from mathutils import Vector

from kit import *

# ---- materials

_cloths = {}


def forget():
    """Materials do not outlive the scene that they were made in."""
    _cloths.clear()
    _stitches.clear()


def _cloth(name, colour, spots, bumps, sheen=0.6, rough=1.0, tint=None):
    """Something soft. [spots] are how large its lighter and darker places are
    and how much they differ, and [bumps] are the same of what stands up."""
    key = (name, colour, spots, bumps, sheen, rough)
    if key in _cloths:
        return _cloths[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Roughness'].default_value = rough
    b.inputs['Specular IOR Level'].default_value = 0.1
    b.inputs['Sheen Weight'].default_value = sheen
    b.inputs['Sheen Roughness'].default_value = 0.5
    b.inputs['Sheen Tint'].default_value = rgb(tint or colour)
    place = n.new('ShaderNodeTexCoord')
    seen = n.new('ShaderNodeTexNoise')
    seen.inputs['Scale'].default_value = spots[0]
    seen.inputs['Detail'].default_value = 6
    l.new(place.outputs['Object'], seen.inputs['Vector'])
    ramp = n.new('ShaderNodeValToRGB')
    c = rgb(colour)
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.3, 0.7
    ramp.color_ramp.elements[0].color = tuple(x * (1 - spots[1]) for x in c[:3]) + (1,)
    ramp.color_ramp.elements[1].color = tuple(min(1, x * (1 + spots[1]) + 0.02 * spots[1]) for x in c[:3]) + (1,)
    l.new(seen.outputs['Fac'], ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Base Color'])
    felt_ = n.new('ShaderNodeTexNoise')
    felt_.inputs['Scale'].default_value = bumps[0]
    felt_.inputs['Detail'].default_value = 8
    felt_.inputs['Roughness'].default_value = 0.7
    l.new(place.outputs['Object'], felt_.inputs['Vector'])
    up = n.new('ShaderNodeBump')
    up.inputs['Strength'].default_value = bumps[1]
    up.inputs['Distance'].default_value = 0.02
    l.new(felt_.outputs['Fac'], up.inputs['Height'])
    l.new(up.outputs[0], b.inputs['Normal'])
    _cloths[key] = m
    return m


def felt(colour, much=1.0):
    return _cloth('felt', colour, (9, 0.14 * much), (38, 0.55 * much))


def thread(colour):
    """Cotton, twisted: it shines a little."""
    return _cloth('thread', colour, (20, 0.08), (30, 0.2), sheen=0.3, rough=0.6)


def plastic(colour, rough=0.12, pearl=0.0):
    """What buttons are of."""
    key = ('plastic', colour, rough, pearl)
    if key in _cloths:
        return _cloths[key]
    m = bpy.data.materials.new('plastic')
    m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = rgb(colour)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = 1.0
    b.inputs['Coat Roughness'].default_value = 0.05
    b.inputs['Subsurface Weight'].default_value = 0.12
    b.inputs['Subsurface Radius'].default_value = (0.1, 0.1, 0.1)
    if pearl:
        b.inputs['Thin Film Thickness'].default_value = pearl
        b.inputs['Thin Film IOR'].default_value = 1.5
        b.inputs['Metallic'].default_value = 0.25
    _cloths[key] = m
    return m


# ---- thread

def twine(points, thick, mat, turns=None, plies=2, closed=False):
    """A thread along a line of points: as many [plies] as it has, wound round
    each other."""
    line = [Vector(p) for p in points]
    if closed:
        line.append(line[0])
    lengths = [0.0]
    for a, b in zip(line, line[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    whole = lengths[-1]
    if turns is None:
        turns = whole / (thick * 5.5)
    steps = max(6, int(turns * 7))
    parts = []

    def at(s):
        for i in range(len(line) - 1):
            if s <= lengths[i + 1] or i == len(line) - 2:
                span = max(1e-6, lengths[i + 1] - lengths[i])
                return line[i].lerp(line[i + 1], (s - lengths[i]) / span), (line[i + 1] - line[i]).normalized()

    for ply in range(plies):
        round_ = []
        for i in range(steps + 1):
            s = whole * i / steps
            p, way = at(s)
            side = way.cross(Vector((0, 0, 1)))
            side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
            up = side.cross(way).normalized()
            a = math.tau * (turns * i / steps + ply / plies)
            p = p + (side * math.cos(a) + up * math.sin(a)) * thick * 0.42
            round_.append(tuple(p))
        parts.append(tube(round_, thick * 0.62, mat))
    return parts


def _along(points, closed=True):
    """The line round an outline, by how far along it one is."""
    line = [Vector((x, y, 0)) for x, y in points]
    if closed:
        line.append(line[0])
    lengths = [0.0]
    for a, b in zip(line, line[1:]):
        lengths.append(lengths[-1] + (b - a).length)

    def at(s):
        s = s % lengths[-1] if closed else min(max(s, 0), lengths[-1])
        for i in range(len(line) - 1):
            if s <= lengths[i + 1] + 1e-9:
                span = max(1e-6, lengths[i + 1] - lengths[i])
                way = (line[i + 1] - line[i]).normalized()
                return line[i].lerp(line[i + 1], (s - lengths[i]) / span), way
        return line[-1], (line[-1] - line[-2]).normalized()

    return at, lengths[-1]


def running(points, mat, z=0.0, long=0.09, gap=0.06, thick=0.014, closed=True, seed=1):
    """Stitches one after another along a line, each going into the cloth at
    both of its ends."""
    at, whole = _along(points, closed)
    count = max(1, round(whole / (long + gap)))
    step = whole / count
    share = long / (long + gap)
    r = random.Random(seed)
    parts = []
    for i in range(count):
        s0 = i * step + step * (1 - share) / 2 + r.uniform(-0.04, 0.04) * step
        s1 = s0 + step * share
        line = []
        for k in range(5):
            p, _ = at(s0 + (s1 - s0) * k / 4)
            line.append((p.x, p.y, z + thick * (0.9 - 1.9 * abs(k / 2 - 1) ** 3)))
        parts += twine(line, thick, mat)
    return parts


def blanket(points, mat, z, deep=0.12, gap=0.13, thick=0.016, seed=1):
    """The stitch round the edge of felt: a thread along the edge, and from it
    one after another into the cloth. [points] go round anticlockwise."""
    at, whole = _along(points)
    count = round(whole / gap)
    r = random.Random(seed)
    parts = []
    edge = []
    for i in range(count * 3):
        p, _ = at(whole * i / (count * 3))
        edge.append((p.x, p.y, z - thick * 0.6))
    parts += twine(edge, thick, mat, closed=True)
    for i in range(count):
        s = whole * (i + 0.5) / count
        p, way = at(s)
        inward = Vector((-way.y, way.x, 0))
        d = deep * r.uniform(0.9, 1.1)
        q = p + inward * d + way * r.uniform(-0.06, 0.06) * gap
        parts += twine([(p.x, p.y, z), (p.x + (q.x - p.x) * 0.5, p.y + (q.y - p.y) * 0.5, z + thick * 1.1), (q.x, q.y, z - thick * 1.2)], thick, mat)
    return parts


# ---- fur

def fur(o, colour, long=0.05, count=9000, children=12, thick=1.0, rough=0.05, tip=None, seed=1, clump=0.15, curl=0.0, root=0.68, stray=0.012):
    """Makes [o] of plush. Each hair stands up from it, not quite straight: it
    goes astray by up to [stray], however [long] it is."""
    m = bpy.data.materials.new('fur')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Roughness'].default_value = 0.85
    b.inputs['Specular IOR Level'].default_value = 0.15
    b.inputs['Sheen Weight'].default_value = 0.4
    info = n.new('ShaderNodeHairInfo')
    ramp = n.new('ShaderNodeValToRGB')
    c = rgb(colour)
    t = rgb(tip) if tip else tuple(min(1, x * 1.25 + 0.015) for x in c[:3]) + (1,)
    ramp.color_ramp.elements[0].color = tuple(x * root for x in c[:3]) + (1,)
    ramp.color_ramp.elements[1].color = t
    ramp.color_ramp.elements[1].position = 0.8
    l.new(info.outputs['Intercept'], ramp.inputs[0])
    # No two hairs are quite the same.
    vary = n.new('ShaderNodeHueSaturation')
    span = n.new('ShaderNodeMapRange')
    span.inputs['To Min'].default_value, span.inputs['To Max'].default_value = 0.82, 1.14
    l.new(info.outputs['Random'], span.inputs['Value'])
    l.new(span.outputs[0], vary.inputs['Value'])
    l.new(ramp.outputs[0], vary.inputs['Color'])
    l.new(vary.outputs[0], b.inputs['Base Color'])
    if root >= 0.8:
        # The shade that hairs throw on one another makes grey of white.
        l.new(vary.outputs[0], b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value = 0.16
    o.data.materials.append(m)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.particle_system_add()
    p = o.particle_systems[-1]
    p.seed = seed
    s = p.settings
    s.type = 'HAIR'
    s.use_advanced_hair = True
    s.count = count
    s.hair_length = long
    s.hair_step = 3
    s.display_step = s.render_step = 3
    s.material = len(o.data.materials)
    s.child_type = 'INTERPOLATED'
    s.rendered_child_count = children
    s.child_length = 1.0
    s.roughness_1 = rough * long
    s.roughness_1_size = 0.4
    s.roughness_endpoint = rough * long * 1.4
    s.roughness_2 = rough * long
    s.clump_factor = clump
    s.root_radius = 0.9 * thick
    s.tip_radius = 0.35 * thick
    s.radius_scale = 0.004
    s.brownian_factor = stray
    if curl:
        s.kink = 'CURL'
        s.kink_amplitude = curl
        s.kink_frequency = 2.2
        s.hair_step = 5
        s.display_step = s.render_step = 5
    return o


# ---- lines

def soft(points, steps=5):
    """An outline with its corners rounded off."""
    for _ in range(steps):
        n = len(points)
        points = [q for i in range(n) for q in (
            tuple(0.75 * a + 0.25 * b for a, b in zip(points[i], points[(i + 1) % n])),
            tuple(0.25 * a + 0.75 * b for a, b in zip(points[i], points[(i + 1) % n])))]
        if n > 200:
            break
    return points


def eased(line, steps=3):
    """A line in space with its corners rounded off, its ends where they were."""
    for _ in range(steps):
        out = [line[0]]
        for a, b in zip(line, line[1:]):
            out.append(tuple(0.75 * x + 0.25 * y for x, y in zip(a, b)))
            out.append(tuple(0.25 * x + 0.75 * y for x, y in zip(a, b)))
        out.append(line[-1])
        line = out
    return line


# ---- stuffed, and knitted

def stuffed(points, depth, mat, fine=0.022, soft_=14, holes=()):
    """An outline cut out twice, sewn together and filled: it is thickest in
    the middle and has no edges. It stands on z = 0."""
    o = slab(points, depth, mat=mat, round=0.01, holes=holes, segments=1)
    r = o.modifiers.new('remesh', 'REMESH')
    r.mode = 'VOXEL'
    r.voxel_size = fine
    r.use_smooth_shade = True
    m = o.modifiers.new('smooth', 'SMOOTH')
    m.factor = 0.5
    m.iterations = soft_
    return o


_stitches = {}


def _half(mat, wide, high, thick):
    """Half of a knitted stitch: a bit of wool that leans to the right. Its
    foot is under the one below it, and its head over the next."""
    key = (mat.name, wide, high, thick)
    if key in _stitches:
        return _stitches[key]
    mesh = bpy.data.meshes.new('stitch')
    along, about = 16, 10
    verts, faces = [], []
    foot, head = Vector((0.05 * wide, -0.62 * high, 0)), Vector((0.44 * wide, 0.86 * high, 0))
    way = (head - foot).normalized()
    side = Vector((way.y, -way.x, 0))
    for i in range(along + 1):
        t = i / along
        r = thick * (math.sin(math.pi * min(1, 0.05 + 0.92 * t ** 0.85)) ** 0.6)
        c = foot.lerp(head, t) + side * (0.07 * wide * math.sin(math.pi * t))
        rise = min(1, t / 0.72)
        z = thick * (0.1 + 1.0 * rise * rise * (3 - 2 * rise) - 0.35 * max(0, (t - 0.8) / 0.2))
        for k in range(about):
            a = math.tau * k / about
            # Wool is spun: it has ridges that wind round it.
            rr = r * (1 + 0.09 * math.cos(3 * a - 9 * t))
            p = c + side * rr * math.cos(a)
            verts.append((p.x, p.y, z + rr * math.sin(a)))
    for i in range(along):
        for k in range(about):
            q = (k + 1) % about
            faces.append((i * about + k, i * about + q, (i + 1) * about + q, (i + 1) * about + k))
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    _stitches[key] = mesh
    return mesh


def knitted(across, up, wide, high, inside, colour, thick=None, lift=None, seed=1):
    """Stitches in rows, from the middle outward: [across] and [up] say how far
    they go to each side, [inside] whether there is one at a place, and
    [colour] what its wool is, by its column and row. [lift] is how high the
    cloth is there."""
    r = random.Random(seed)
    thick = thick or wide * 0.25
    parts = []
    for row in range(-up, up + 1):
        for col in range(-across, across + 1):
            x, y = col * wide, row * high
            if not inside(x, y):
                continue
            mesh = _half(colour(col, row), wide, high, thick)
            z = lift(x, y) if lift else 0.0
            for s in (-1, 1):
                o = bpy.data.objects.new('stitch', mesh)
                bpy.context.collection.objects.link(o)
                o.scale = (s * r.uniform(0.95, 1.05), r.uniform(0.96, 1.04), 1)
                o.location = (x + r.uniform(-0.03, 0.03) * wide, y + r.uniform(-0.03, 0.03) * high, z + r.uniform(-0.1, 0.1) * thick)
                parts.append(o)
    return parts


def yarn(colour):
    """Thicker than thread, and it does not shine."""
    return _cloth('yarn', colour, (14, 0.1), (60, 0.5), sheen=0.5, rough=0.95)


def printed(ground, second, pattern, size=0.12, turn=0.0):
    """Cotton with something printed on it: `dots`, `stripes`, `checks`, or
    `plain`. [size] is how far one is from the next."""
    key = ('printed', ground, second, pattern, size, turn)
    if key in _cloths:
        return _cloths[key]
    m = bpy.data.materials.new('printed')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Roughness'].default_value = 0.95
    b.inputs['Specular IOR Level'].default_value = 0.1
    b.inputs['Sheen Weight'].default_value = 0.3
    place = n.new('ShaderNodeTexCoord')
    mapping = n.new('ShaderNodeMapping')
    mapping.inputs['Rotation'].default_value = (0, 0, math.radians(turn))
    mapping.inputs['Scale'].default_value = (1 / size,) * 3
    l.new(place.outputs['Object'], mapping.inputs['Vector'])
    sep = n.new('ShaderNodeSeparateXYZ')
    l.new(mapping.outputs[0], sep.inputs[0])

    def math_(op, a, c=None):
        x = n.new('ShaderNodeMath')
        x.operation = op
        for i, v in enumerate((a, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                x.inputs[i].default_value = v
            else:
                l.new(v, x.inputs[i])
        return x.outputs[0]

    def across(v):
        """How far from the middle of its own one, from 0 to 0.5."""
        return math_('ABSOLUTE', math_('SUBTRACT', math_('FRACT', v), 0.5))

    x, y = sep.outputs['X'], sep.outputs['Y']
    if pattern == 'dots':
        # Every other row half a step along.
        row = math_('FLOOR', y)
        moved = math_('ADD', x, math_('MULTIPLY', math_('MODULO', row, 2), 0.5))
        dx, dy = across(moved), across(y)
        far = math_('SQRT', math_('ADD', math_('MULTIPLY', dx, dx), math_('MULTIPLY', dy, dy)))
        k = math_('LESS_THAN', far, 0.22)
    elif pattern == 'stripes':
        k = math_('LESS_THAN', across(x), 0.2)
    elif pattern == 'checks':
        k = math_('MULTIPLY', math_('ADD', math_('LESS_THAN', across(x), 0.25), math_('LESS_THAN', across(y), 0.25)), 0.5)
    else:
        k = math_('MULTIPLY', x, 0.0)
    mix_ = n.new('ShaderNodeMix')
    mix_.data_type = 'RGBA'
    mix_.inputs[6].default_value, mix_.inputs[7].default_value = rgb(ground), rgb(second)
    l.new(k, mix_.inputs[0])
    # Woven, and a little uneven.
    noise = n.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 5
    l.new(place.outputs['Object'], noise.inputs['Vector'])
    vary = n.new('ShaderNodeHueSaturation')
    span = n.new('ShaderNodeMapRange')
    span.inputs['To Min'].default_value, span.inputs['To Max'].default_value = 0.88, 1.1
    l.new(noise.outputs['Fac'], span.inputs['Value'])
    l.new(span.outputs[0], vary.inputs['Value'])
    l.new(mix_.outputs[2], vary.inputs['Color'])
    l.new(vary.outputs[0], b.inputs['Base Color'])
    weave = n.new('ShaderNodeTexNoise')
    weave.inputs['Scale'].default_value = 90
    l.new(place.outputs['Object'], weave.inputs['Vector'])
    up = n.new('ShaderNodeBump')
    up.inputs['Strength'].default_value = 0.25
    up.inputs['Distance'].default_value = 0.01
    l.new(weave.outputs['Fac'], up.inputs['Height'])
    l.new(up.outputs[0], b.inputs['Normal'])
    _cloths[key] = m
    return m
