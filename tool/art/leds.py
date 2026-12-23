"""The lights: one for each resource, in its shape and colour, and the bulb
that stands for any of them. Each lies in the plane, facing up, about one
unit from its middle to its furthest point."""
import math
import bpy
from kit import *

# There is a purple one as well, which Ultraviolet has in the place of the black.
KINDS = ['white', 'blue', 'green', 'red', 'black']

# How far each is turned clockwise on what it is printed on (tiltOf in
# lib/ui/shapes.dart).
TILT = {'white': 14, 'blue': -22, 'green': 16, 'red': -13, 'black': -18, 'purple': -18, 'wild': 12}

# The colour of a light: its deepest, its own, and where it is hottest.
SHADES = {
    'white': ('#8b9ac0', '#eef2ff', '#ffffff'),
    'blue': ('#06237e', '#1f63ff', '#c4ecff'),
    'green': ('#02461d', '#14b84a', '#d6ffd0'),
    'red': ('#5a0410', '#f0202c', '#ffd9b8'),
    'black': ('#050609', '#0c0e14', '#dfe6ff'),
    'purple': ('#2a0660', '#7a1fdc', '#f0d8ff'),
    'wild': ('#a34e00', '#ffb41e', '#fff6cf'),
}


def _corners(x, y, cut=0.0):
    if not cut:
        return [(-x, -y), (x, -y), (x, y), (-x, y)]
    return [(-x + cut, -y), (x - cut, -y), (x, -y + cut), (x, y - cut),
            (x - cut, y), (-x + cut, y), (-x, y - cut), (-x, -y + cut)]


# How many points the round of each corner of the triangle has.
ROUND = 8


def _triangle(inset):
    """It stands on one of its sides, and its corners are a little rounded.
    Every one has as many points, however far it is drawn in."""
    r = max(0.14 - inset, 0.012)
    far = 0.85 + 2 * (0.14 - inset - r)
    points = []
    for corner in (90, 210, 330):
        x, y = (far * f(math.radians(corner)) for f in (math.cos, math.sin))
        for i in range(ROUND):
            a = math.radians(corner - 60 + 120 * i / (ROUND - 1))
            points.append((x + r * math.cos(a), y + r * math.sin(a)))
    return points


def outline(kind, inset=0.0):
    """The shape of a light, drawn in by [inset] all round, anticlockwise."""
    if kind == 'blue':
        a, b = 0.98 - inset, 0.68 - inset
        return [(a * math.cos(t * math.tau / 96), b * math.sin(t * math.tau / 96)) for t in range(96)]
    if kind == 'white':
        return _triangle(inset)
    points = {
        'green': _corners(0.88, 0.62, 0.26),
        'red': _corners(0.78, 0.78, 0.3),
        'black': _corners(0.84, 0.54),
        'purple': _corners(0.84, 0.54),
    }[kind]
    if not inset:
        return points
    # Each side is moved in, and the corners are where they then meet.
    n = len(points)
    lines = []
    for i in range(n):
        (x1, y1), (x2, y2) = points[i], points[(i + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        length = math.hypot(dx, dy)
        nx, ny = -dy / length, dx / length
        lines.append((x1 + nx * inset, y1 + ny * inset, dx, dy))
    moved = []
    for i in range(n):
        x1, y1, dx1, dy1 = lines[i - 1]
        x2, y2, dx2, dy2 = lines[i]
        det = dx1 * dy2 - dy1 * dx2
        t = ((x2 - x1) * dy2 - (y2 - y1) * dx2) / det
        moved.append((x1 + dx1 * t, y1 + dy1 * t))
    return moved


def fading(stops, power=1.0, stretch=(1, 1), rough=0.12, coat=1.0, ribs=0, rings=0, name=''):
    """Lit from its middle: [stops] are colours by how far out they are."""
    m = bpy.data.materials.new('fading' + name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.04
    b.inputs['Base Color'].default_value = (0, 0, 0, 1)
    tex = n.new('ShaderNodeTexCoord')
    mapping = n.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value = (stretch[0], stretch[1], 0)
    length = n.new('ShaderNodeVectorMath')
    length.operation = 'LENGTH'
    ramp = n.new('ShaderNodeValToRGB')
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = stops[0][0], rgb(stops[0][1])
    el[1].position, el[1].color = stops[-1][0], rgb(stops[-1][1])
    for at, c in stops[1:-1]:
        e = el.new(at)
        e.color = rgb(c)
    l.new(tex.outputs['Object'], mapping.inputs['Vector'])
    l.new(mapping.outputs[0], length.inputs[0])
    value = length.outputs['Value']
    if ribs or rings:
        # Ribs run out from the middle, rings run round it.
        sep = n.new('ShaderNodeSeparateXYZ')
        l.new(mapping.outputs[0], sep.inputs[0])
        if ribs:
            angle = n.new('ShaderNodeMath'); angle.operation = 'ARCTAN2'
            l.new(sep.outputs['Y'], angle.inputs[0]); l.new(sep.outputs['X'], angle.inputs[1])
            times = n.new('ShaderNodeMath'); times.operation = 'MULTIPLY'; times.inputs[1].default_value = ribs
            l.new(angle.outputs[0], times.inputs[0])
            source = times.outputs[0]
        else:
            times = n.new('ShaderNodeMath'); times.operation = 'MULTIPLY'; times.inputs[1].default_value = rings * math.tau
            l.new(value, times.inputs[0])
            source = times.outputs[0]
        wave = n.new('ShaderNodeMath'); wave.operation = 'COSINE'
        l.new(source, wave.inputs[0])
        scale = n.new('ShaderNodeMath'); scale.operation = 'MULTIPLY'
        l.new(wave.outputs[0], scale.inputs[0])
        # None of it in the very middle.
        fade = n.new('ShaderNodeMath'); fade.operation = 'MULTIPLY'; fade.inputs[1].default_value = 0.16 if ribs else 0.07
        l.new(value, fade.inputs[0])
        l.new(fade.outputs[0], scale.inputs[1])
        add = n.new('ShaderNodeMath'); add.operation = 'ADD'
        l.new(value, add.inputs[0]); l.new(scale.outputs[0], add.inputs[1])
        value = add.outputs[0]
    l.new(value, ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value = power
    return m


def dome(points, height, at=(0, 0, 0), mat=None, steps=14, flat=0.0):
    """A low dome over an outline, or a cut stone where it is [flat] on top."""
    mesh = bpy.data.meshes.new('dome')
    n = len(points)
    verts, faces = [], []
    if flat:
        levels = [(1.0, 0.0), (0.93, 0.45), (flat, 1.0)]
    else:
        levels = [(math.cos(i / steps * math.pi / 2), math.sin(i / steps * math.pi / 2)) for i in range(steps)]
    cx = sum(p[0] for p in points) / n if flat else 0
    cy = sum(p[1] for p in points) / n if flat else 0
    for s, h in levels:
        for x, y in points:
            verts.append((cx + (x - cx) * s, cy + (y - cy) * s, h * height))
    for k in range(len(levels) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    top = (len(levels) - 1) * n
    if flat:
        faces.append(tuple(top + i for i in range(n)))
    else:
        verts.append((0, 0, height))
        for i in range(n):
            faces.append((top + i, top + (i + 1) % n, len(verts) - 1))
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new('dome', mesh)
    bpy.context.collection.objects.link(o)
    o.location = at
    if mat:
        mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = not flat
    bpy.context.view_layer.objects.active = o
    return o


def steps(levels, sides, top):
    """A triangle that goes up in steps: [levels] are how far in each edge is
    and how high. Each of its three sides has a tone of its own, one for the
    treads and one for what is between them, and [top] is on what is left in
    the middle."""
    mesh = bpy.data.meshes.new('steps')
    n = 3 * ROUND
    verts = [(x, y, z) for inset, z in levels for x, y in _triangle(inset)]
    faces, mats = [], []
    for k in range(len(levels) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
            # A side goes from the middle of one corner to that of the next.
            mats.append(sides[(i + ROUND // 2) // ROUND % 3][k % 2])
    faces.append(tuple((len(levels) - 1) * n + i for i in range(n)))
    mats.append(top)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    kinds = list(dict.fromkeys(mats))
    for m in kinds:
        mesh.materials.append(m)
    for p, m in zip(mesh.polygons, mats):
        p.material_index = kinds.index(m)
        p.use_smooth = False
    o = bpy.data.objects.new('steps', mesh)
    bpy.context.collection.objects.link(o)
    return o


def _dark_light():
    """The black light: steps that go down into the dark it gives off, the
    opposite of the white one, with less and less to be seen of their edges.
    It has only a thin frame, which is all of it that can be seen where there
    is nothing brighter behind it."""
    parts = [slab(outline('black'), 0.3, mat=named(metal('#e2e6f2', 0.24), FRAME), round=0.018, holes=[outline('black', 0.045)[::-1]]),
             slab(outline('black', 0.04), 0.22, mat=dark(), round=0.004)]
    for i, tone in enumerate(['#343946', '#21242e', '#13151b']):
        edge = 0.135 + i * 0.09
        parts.append(slab(outline('black', edge), 0.01, at=(0, 0, 0.218), mat=dark(tone), round=0.002, holes=[outline('black', edge + 0.016)[::-1]]))
    # What throws the dark about casts no shadow of its own.
    for o in parts:
        o.visible_shadow = False
    return parts


def led(kind, tilt=True, lit=1.0, rim=None):
    """The light of a resource, lying on z = 0."""
    deep, own, hot = SHADES[kind]
    parts = []
    # The setting it is held in.
    if kind == 'black':
        return group(_dark_light(), turn=(0, 0, -TILT[kind] if tilt else 0))
    frame = rim or metal({'white': '#aab4cc', 'purple': '#8c78cc'}.get(kind, '#39415a'), 0.22 if kind == 'white' else 0.25)
    parts.append(slab(outline(kind), 0.3, mat=frame, round=0.05, holes=[outline(kind, 0.12)[::-1]]))
    parts.append(slab(outline(kind, 0.08), 0.08, mat=paint('#05060a', rough=0.4), round=0.01))

    inner = outline(kind, 0.115)
    if kind == 'white':
        # Steps that go up into the light. Each side is lit in its own way.
        def lamp(tone, power): return paint('#000000', rough=0.08, coat=1.0, glow=tone, power=power * lit)
        parts.append(steps([(0.115, 0.08), (0.145, 0.17), (0.215, 0.18), (0.245, 0.27), (0.315, 0.28), (0.345, 0.37)],
                           [(lamp(tone, 0.62), lamp(tone, 1.1)) for tone in ('#c6d3f6', '#a3b3de', '#f0f3ff')],
                           lamp('#ffffff', 1.3)))
    elif kind == 'blue':
        # A round lens with rings in it.
        mat = fading([(0, '#ffffff'), (0.13, '#d4f4ff'), (0.3, '#54b4ff'), (0.62, own), (1.0, '#0a34b8')],
                     power=1.15 * lit, stretch=(1 / 0.87, 1 / 0.57), rings=3.4, name=kind)
        parts.append(dome(inner, 0.34, at=(0, 0, 0.08), mat=mat))
    elif kind == 'green':
        # Rows of small lights under one plate.
        parts.append(slab(inner, 0.1, at=(0, 0, 0.08), mat=paint('#02451c', rough=0.25, coat=1, glow='#0a8f38', power=0.85 * lit), round=0.01))
        cell = fading([(0, '#f4ffe9'), (0.35, '#9bff9a'), (0.8, '#22d85c'), (1.0, own)], power=1.15 * lit, stretch=(8, 8), name=kind)
        for i in range(4):
            for j in range(3):
                x, y = (i - 1.5) * 0.36, (j - 1) * 0.33
                if abs(x) > 0.5 and abs(y) > 0.3:
                    continue
                parts.append(box((0.27, 0.24, 0.12), at=(x, y, 0.2), mat=cell, round=0.045))
    elif kind == 'purple':
        # Two tubes in a shallow case, like the lamps that are there to make
        # other things shine in the dark.
        pane = fading([(0, '#8426ea'), (0.55, '#7620de'), (1.0, '#6818ca')], power=1.0 * lit, stretch=(1 / 0.76, 1 / 0.46), name='pane')
        parts.append(slab(inner, 0.08, at=(0, 0, 0.08), mat=pane, round=0.01))
        thick = 0.085
        gas = fading([(0, '#f8eaff'), (0.3, '#d79bff'), (0.68, '#a64cfa'), (1.0, '#741cdc')], power=1.15 * lit, stretch=(0.9, 1 / thick), name='gas')
        for y in (-0.19, 0.19):
            parts.append(box((1.16, 2 * thick, 0.14), at=(0, y, 0.2), mat=gas, round=thick * 0.9))
            for s in (-1, 1):
                parts.append(box((0.07, 2.3 * thick, 0.17), at=(s * 0.6, y, 0.2), mat=metal('#8f86b8', 0.3), round=0.02))
    else:
        # A deep reflector with ribs, like the lamp of a train.
        mat = fading([(0, '#fff6e0'), (0.16, '#ffc48a'), (0.32, '#ff4a34'), (0.62, '#e8101f'), (1.0, '#7d0612')],
                     power=1.2 * lit, stretch=(1 / 0.75, 1 / 0.75), ribs=8, name=kind)
        parts.append(dome(inner, 0.3, at=(0, 0, 0.08), mat=mat, flat=0.72))
        parts.append(ring(0.27, 0.035, at=(0, 0, 0.38), mat=paint('#5a0410', rough=0.2, glow='#ff2a2a', power=0.5 * lit)))
    return group(parts, turn=(0, 0, -TILT[kind] if tilt else 0))


def bulb(tilt=True, lit=1.0, foot=None):
    """The bulb: an old one, with a wire in it and a screw at its foot, which
    is of brass if nothing else is given. It lies on its back, its foot towards
    the viewer, and its middle is at the middle of the picture."""
    parts = []
    glass_line = [(0.0, 1.0), (0.1, 0.995), (0.2, 0.975), (0.32, 0.93), (0.42, 0.86), (0.5, 0.77), (0.555, 0.65),
                  (0.575, 0.53), (0.56, 0.4), (0.515, 0.27), (0.445, 0.14), (0.37, 0.01), (0.31, -0.12), (0.285, -0.24)]
    warm = fading([(0, '#fff8cc'), (0.3, '#ffe564'), (0.62, '#ffc628'), (0.86, '#ff9c10'), (1.0, '#cf6a00')],
                  power=1.0 * lit, stretch=(1.6, 1.6), rough=0.05, name='wild')
    at = next(n for n in warm.node_tree.nodes if n.type == 'MAPPING')
    at.inputs['Scale'].default_value = (1.62, 1.62, 1.3)
    at.inputs['Location'].default_value = (0, 0, -0.52 * 1.3)
    parts.append(lathe(glass_line, mat=warm))
    # The screw, and the foot it stands on.
    line = [(0.27, -0.2)]
    for i in range(4):
        z = -0.235 - i * 0.105
        line += [(0.3, z), (0.31, z - 0.025), (0.3, z - 0.05), (0.262, z - 0.075), (0.262, z - 0.09)]
    line += [(0.26, -0.66), (0.16, -0.74), (0.0, -0.74)]
    parts.append(lathe(line, mat=foot or metal('#c79a4a', 0.24)))
    parts.append(lathe([(0.0, -0.735), (0.15, -0.735), (0.12, -0.8), (0.0, -0.82)], mat=paint('#20222c', rough=0.3)))
    # The wire stands before the glass, or it could not be seen in its light.
    wire = glow('#ffffff', 3.0 * lit)
    front = -0.6
    for s in (-1, 1):
        parts.append(tube([(s * 0.07, front + 0.17, 0.0), (s * 0.09, front + 0.08, 0.2), (s * 0.24, front + 0.02, 0.46)], 0.017,
                          paint('#7a3c00', rough=0.4)))
    n = 5
    zig = [(-0.24, front + 0.02, 0.46)]
    for i in range(n):
        x = -0.24 + (i + 0.5) * 0.48 / n
        zig.append((x, front, 0.66 if i % 2 == 0 else 0.42))
    zig.append((0.24, front + 0.02, 0.46))
    parts.append(tube(zig, 0.026, wire, smooth=False))
    tipped = group(parts, turn=(-90, 0, 0), at=(0, -0.09, 0.58), scale=1.0)
    return group([tipped], turn=(0, 0, -TILT['wild'] if tilt else 0))


def plate(kind, colour, shine):
    """The token the light is set in: a rim in its colour round a dark plate.
    It is one unit from the middle to the edge."""
    parts = []
    body = paint(colour, rough=0.24, metal=0.55, coat=1.0) if kind == 'wild' else paint(colour, rough=0.3, coat=1.0)
    parts.append(lathe([(0.0, 0.0), (0.985, 0.0), (1.0, 0.02), (1.0, 0.1), (0.985, 0.125), (0.955, 0.135),
                        (0.835, 0.135), (0.815, 0.125), (0.805, 0.1), (0.8, 0.06)], mat=body))
    parts.append(lathe([(0.8, 0.06), (0.78, 0.075), (0.74, 0.08), (0.72, 0.07), (0.7, 0.05), (0.0, 0.05)],
                       # Under the black light the plate is bright instead,
                       # for the dark to have something to spread over.
                       mat=paint('#aeb4c4', rough=0.45, coat=0.3, glow='#dfe4f2', power=0.5) if kind == 'black' else metal('#2b3147', 0.42)))
    # Eight lamps let into the rim.
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        parts.append(box((0.105, 0.2, 0.05), at=(0.893 * math.cos(a), 0.893 * math.sin(a), 0.128),
                         mat=paint(shine, rough=0.2, coat=1.0, glow=shine, power=0.5), round=0.024,
                         turn=(0, 0, math.degrees(a))))
    return group(parts)
