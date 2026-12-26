"""What Plunder and Bazaar are made of, beyond what the kit has: flat areas that
can be cut and joined, wood, salt, skins and other things that are not the same
all over, solids made out of numbers, and many copies of a thing.

    pip install shapely scipy
"""
import math
import os
import random

import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from PIL import Image, ImageDraw
from shapely import affinity
from shapely.geometry import Point, Polygon, box as rect
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

import bench
from kit import *

TAU = math.tau
KEPT = os.path.join(bench.ROOT, 'build', 'art', 'kept')


def lin(colour):
    """A colour as light, to be reckoned with."""
    return np.array(rgb(colour)[:3], np.float64)


# ---- areas

def turned(area, degrees, about=(0, 0)):
    return affinity.rotate(area, degrees, origin=about)


def moved(area, x, y):
    return affinity.translate(area, x, y)


def circle(r, x=0, y=0):
    return Point(x, y).buffer(r, 48)


def lens(length, width):
    """A leaf, standing up, with its middle in the middle."""
    r = (length ** 2 + width ** 2) / (4 * width)
    return Point(r - width / 2, 0).buffer(r, 96).intersection(Point(width / 2 - r, 0).buffer(r, 96))


def smoothed(points, times=2):
    """A line of points with its corners cut off, again and again."""
    p = np.array(points, np.float64)
    for _ in range(times):
        n = np.roll(p, -1, 0)
        p = np.stack([p * 0.75 + n * 0.25, p * 0.25 + n * 0.75], 1).reshape(-1, 2)
    return p


def star(points, far, near, turn=0.0):
    return Polygon([((far if i % 2 == 0 else near) * math.sin(math.radians(turn) + math.pi * i / points),
                     (far if i % 2 == 0 else near) * math.cos(math.radians(turn) + math.pi * i / points)) for i in range(2 * points)])


def parts(area):
    return [orient(p, 1.0) for p in getattr(area, 'geoms', [area]) if p.geom_type == 'Polygon' and p.area > 1e-5]


def solid(area, depth, at=(0, 0, 0), mat=None, round=0.01, turn=(0, 0, 0)):
    """An area, holes and all, as something [depth] thick."""
    return [slab(list(p.exterior.coords)[:-1], depth, at, mat, round, turn,
                 [list(h.coords)[:-1] for h in p.interiors]) for p in parts(area)]


def mask(area, n, reach):
    """Where an area is, as a picture that goes [reach] to every side."""
    k = 3
    im = Image.new('L', (n * k, n * k), 0)
    d = ImageDraw.Draw(im)
    px = lambda c: [((x / reach + 1) * n * k / 2, (1 - y / reach) * n * k / 2) for x, y in c]
    for p in parts(area):
        d.polygon(px(p.exterior.coords), fill=255)
        for h in p.interiors:
            d.polygon(px(h.coords), fill=0)
    return np.asarray(im.resize((n, n), Image.LANCZOS)).astype(np.float32) / 255


def rough_field(n, scale, seed=0):
    """Hills and hollows from -1 to 1, each about [scale] points across."""
    r = np.random.default_rng(seed)
    out = np.zeros((n, n), np.float32)
    amp = 1.0
    for _ in range(4):
        k = max(2, int(n / scale) + 2)
        small = Image.fromarray(r.uniform(-1, 1, (k, k)).astype(np.float32))
        out += amp * np.asarray(small.resize((n, n), Image.BICUBIC))
        scale, amp = scale / 2, amp / 2
        if scale < 1:
            break
    return out / np.abs(out).max()


# ---- materials

_mats = {}


def forget():
    """The materials are gone with the scene that they were made for."""
    _mats.clear()


def mat(name, make):
    """A material that is made once for a scene."""
    if name not in _mats:
        _mats[name] = make()
    return _mats[name]


def nodes(name, **inputs):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    for k, v in inputs.items():
        b.inputs[k.replace('_', ' ')].default_value = v
    return m, n, l, b


def grained(dark, light, scale=(6, 6, 6), bump=0.2, rough=0.6, coat=0.0, spread=(0.32, 0.68), offset=(0, 0, 0),
            metal=0.0, detail=8, deep=0.03, **more):
    """Something that is not the same all over: lighter and darker in places,
    which are as large as [scale] makes them, and uneven with it."""
    m, n, l, b = nodes('grained', Roughness=rough, Coat_Weight=coat, Metallic=metal, **more)
    place, where, spots = n.new('ShaderNodeTexCoord'), n.new('ShaderNodeMapping'), n.new('ShaderNodeTexNoise')
    where.inputs['Scale'].default_value = scale
    where.inputs['Location'].default_value = offset
    spots.inputs['Scale'].default_value = 1
    spots.inputs['Detail'].default_value = detail
    spots.inputs['Roughness'].default_value = 0.62
    l.new(place.outputs['Object'], where.inputs[0])
    l.new(where.outputs[0], spots.inputs['Vector'])
    ramp = n.new('ShaderNodeValToRGB')
    for e, at, c in zip(ramp.color_ramp.elements, spread, (dark, light)):
        e.position, e.color = at, rgb(c)
    l.new(spots.outputs['Fac'], ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Base Color'])
    if bump:
        up = n.new('ShaderNodeBump')
        up.inputs['Strength'].default_value = bump
        up.inputs['Distance'].default_value = deep
        l.new(spots.outputs['Fac'], up.inputs['Height'])
        l.new(up.outputs[0], b.inputs['Normal'])
    return m


def wood(seed=0, dark='#6b4426', light='#a9784a', along='x', rough=0.55, coat=0.1, fine=1.0, uneven=0.14):
    """With its grain [along] one way. No two pieces are quite the same colour."""
    r = random.Random(seed)
    stretch = {'x': (0.7, 11, 11), 'y': (11, 0.7, 11), 'z': (11, 11, 0.7)}[along]
    k = r.uniform(1 - uneven, 1 + uneven)
    tone = lambda c: '#' + ''.join(f'{min(255, int(int(c[i:i + 2], 16) * k)):02x}' for i in (1, 3, 5))
    return grained(tone(dark), tone(light), tuple(s * fine for s in stretch), 0.35, rough, coat,
                   offset=tuple(r.uniform(-50, 50) for _ in range(3)), deep=0.02)


def pictured(im, reach, rough=0.4, coat=0.0, bump=None, deep=0.02, **more):
    """What has a picture printed on it, that goes [reach] (across, up) from the
    middle of the solid. [bump] is one of how much of it stands up."""
    m, n, l, b = nodes('pictured', Roughness=rough, Coat_Weight=coat, **more)
    place, where = n.new('ShaderNodeTexCoord'), n.new('ShaderNodeMapping')
    where.inputs['Scale'].default_value = (0.5 / reach[0], 0.5 / reach[1], 1)
    where.inputs['Location'].default_value = (0.5, 0.5, 0)
    l.new(place.outputs['Object'], where.inputs[0])

    def loaded(im, colour):
        os.makedirs(KEPT, exist_ok=True)
        path = os.path.join(KEPT, f'{len(bpy.data.images)}-{os.getpid()}.png')
        im.save(path)
        t = n.new('ShaderNodeTexImage')
        t.image = bpy.data.images.load(path)
        t.image.pack()
        os.remove(path)
        t.interpolation, t.extension = 'Cubic', 'EXTEND'
        if not colour:
            t.image.colorspace_settings.name = 'Non-Color'
        l.new(where.outputs[0], t.inputs[0])
        return t.outputs[0]

    l.new(loaded(im, True), b.inputs['Base Color'])
    if bump is not None:
        up = n.new('ShaderNodeBump')
        up.inputs['Distance'].default_value = deep
        l.new(loaded(bump, False), up.inputs['Height'])
        l.new(up.outputs[0], b.inputs['Normal'])
    return m


def shaded(material):
    """The same, darker or lighter by the tone that each part of a mesh has."""
    n, l = material.node_tree.nodes, material.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    was = b.inputs['Base Color']
    a, mix = n.new('ShaderNodeAttribute'), n.new('ShaderNodeMix')
    a.attribute_name = 'tone'
    mix.data_type, mix.blend_type = 'RGBA', 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1
    if was.links:
        l.new(was.links[0].from_socket, mix.inputs[6])
    else:
        mix.inputs[6].default_value = was.default_value
    l.new(a.outputs['Color'], mix.inputs[7])
    l.new(mix.outputs[2], was)
    return material


def toned(rough=0.6, coat=0.0, bump=None, **more):
    """Of whatever colour each part of a mesh has."""
    m, n, l, b = nodes('toned', Base_Color=(1, 1, 1, 1), Roughness=rough, Coat_Weight=coat, **more)
    if bump:
        place, spots, up = n.new('ShaderNodeTexCoord'), n.new('ShaderNodeTexNoise'), n.new('ShaderNodeBump')
        spots.inputs['Scale'].default_value, spots.inputs['Detail'].default_value = bump[0], 6
        up.inputs['Strength'].default_value, up.inputs['Distance'].default_value = bump[1], 0.02
        l.new(place.outputs['Object'], spots.inputs['Vector'])
        l.new(spots.outputs['Fac'], up.inputs['Height'])
        l.new(up.outputs[0], b.inputs['Normal'])
    return shaded(m)


def worn(material, tone, share=0.7, soft=(0.51, 0.6)):
    """Lighter, or whatever [tone] is, along its edges."""
    n, l = material.node_tree.nodes, material.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    was = b.inputs['Base Color']
    geo, ramp, mix = n.new('ShaderNodeNewGeometry'), n.new('ShaderNodeValToRGB'), n.new('ShaderNodeMix')
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = soft
    ramp.color_ramp.elements[1].color = (share, share, share, 1)
    mix.data_type = 'RGBA'
    l.new(geo.outputs['Pointiness'], ramp.inputs[0])
    l.new(ramp.outputs[0], mix.inputs['Factor'])
    if was.links:
        l.new(was.links[0].from_socket, mix.inputs[6])
    else:
        mix.inputs[6].default_value = was.default_value
    mix.inputs[7].default_value = rgb(tone)
    l.new(mix.outputs[2], was)
    return material


def brass(colour='#f2b93c', rough=0.24):
    return mat(f'brass {colour} {rough}', lambda: nodes('brass', Base_Color=rgb(colour), Metallic=1.0, Roughness=rough)[0])


# ---- solids

def mesh(verts, faces, mat, at=(0, 0, 0), smooth=False, turn=(0, 0, 0)):
    m = bpy.data.meshes.new('mesh')
    m.from_pydata(verts, [], faces)
    m.update()
    if smooth:
        m.polygons.foreach_set('use_smooth', [True] * len(m.polygons))
    if mat:
        m.materials.append(mat)
    o = bpy.data.objects.new('mesh', m)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = tuple(math.radians(a) for a in turn)
    return o


def sheet(points, quads, tones, mat, sharp=None, at=(0, 0, 0)):
    """A mesh with a colour at every corner."""
    o = mesh(np.asarray(points).reshape(-1, 3).tolist(), [tuple(int(i) for i in q) for q in quads], mat, at, smooth=True)
    if sharp:
        o.data.set_sharp_from_angle(angle=math.radians(sharp))
    tone = o.data.color_attributes.new('tone', 'FLOAT_COLOR', 'POINT')
    c = np.ones((len(o.data.vertices), 4), np.float32)
    c[:, :3] = np.clip(np.asarray(tones).reshape(-1, 3), 0, 1.6)
    tone.data.foreach_set('color', c.ravel())
    return o


def net(points, tones, mat, around=(False, False), sharp=None):
    """A surface through a grid of points."""
    a, b = points.shape[:2]
    i = np.arange(a * b).reshape(a, b)
    if around[0]:
        i = np.concatenate([i, i[:1]])
    if around[1]:
        i = np.concatenate([i, i[:, :1]], axis=1)
    quads = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], axis=-1).reshape(-1, 4)
    return sheet(points, quads, np.broadcast_to(tones, points.shape), mat, sharp)


def strands(lines, mat, thick=0.02, at=(0, 0, 0), fine=3, smooth=True):
    """Many round bars as one. Each point may have a fourth number: how thick
    the bar is there, as a share of [thick]."""
    c = bpy.data.curves.new('strands', 'CURVE')
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.resolution_u, c.use_fill_caps = '3D', thick, 2, fine, True
    for line in lines:
        curved = smooth and len(line) > 2
        s = c.splines.new('NURBS' if curved else 'POLY')
        s.points.add(len(line) - 1)
        for p, q in zip(s.points, line):
            p.co, p.radius = (*q[:3], 1), q[3] if len(q) > 3 else 1
        if curved:
            s.order_u, s.use_endpoint_u = min(4, len(line)), True
    o = bpy.data.objects.new('strands', c)
    bpy.context.collection.objects.link(o)
    c.materials.append(mat)
    o.location = at
    return o


def relief(height, reach, mat, at=(0, 0, 0), keep=None):
    """A surface as high as [height] says, which is a picture with its top at the top."""
    n = height.shape[0]
    line = np.linspace(-reach, reach, n)
    x, y = np.meshgrid(line, line[::-1])
    verts = np.stack([x, y, height], axis=-1).reshape(-1, 3)
    i = np.arange(n * n).reshape(n, n)
    quads = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], axis=-1).reshape(-1, 4)
    if keep is not None:
        k = keep.reshape(-1)
        quads = quads[k[quads].all(axis=1)]
    return mesh(verts.tolist(), quads.tolist(), mat, at, smooth=True)


# ---- many of them

def _alike(o, at, turn, size):
    c = bpy.data.objects.new('copy', o.data)
    bpy.context.collection.objects.link(c)
    c.location, c.rotation_euler, c.scale = at, turn, (size,) * 3 if np.isscalar(size) else size
    _rounded_as(o, c)
    return c


def _rounded_as(o, c):
    for slot in o.modifiers:
        if slot.type == 'BEVEL':
            b = c.modifiers.new('bevel', 'BEVEL')
            b.width, b.segments, b.limit_method, b.angle_limit = slot.width, slot.segments, slot.limit_method, slot.angle_limit


def laid(o, places):
    """Copies of [o] in those places, each with its turn in radians and its size.
    What was copied is not seen itself."""
    o.hide_render = True
    return [_alike(o, at, turn, size) for at, turn, size in places]


def collected(do, *a):
    """All that [do] makes, taken out of the picture: only copies of it are seen."""
    before = set(bpy.data.objects)
    do(*a)
    bpy.context.view_layer.update()
    made = [o for o in bpy.data.objects if o not in before and o.type in ('MESH', 'CURVE') and not o.hide_render]
    for o in bpy.data.objects:
        if o not in before:
            o.hide_render = True
    return made


def copied(made, where, size=1.0):
    """Everything in [made] once more, moved and turned by the matrix [where]."""
    out = []
    for o in made:
        c = bpy.data.objects.new('copy', o.data)
        bpy.context.collection.objects.link(c)
        c.matrix_world = where @ Matrix.Scale(size, 4) @ o.matrix_world
        _rounded_as(o, c)
        out.append(c)
    return out
