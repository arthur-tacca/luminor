"""What every picture is built with: a few solid shapes, a few materials, the
lights, and the way a picture is taken.

Runs inside Blender as a Python module (`pip install bpy`).
"""
import math
import bpy
from mathutils import Vector

# ---- colours

def rgb(hex_colour):
    """A colour as it is written on the screen, as Blender counts light."""
    h = hex_colour.lstrip('#')
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(h[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


# ---- the scene

def fresh(samples=64, size=(512, 512), transparent=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 8
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 6
    scene.render.film_transparent = transparent
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    _materials.clear()
    return scene


def world(top='#3a4570', bottom='#0b0d1c', strength=1.0):
    w = bpy.data.worlds.new('sky')
    bpy.context.scene.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    n.clear()
    out = n.new('ShaderNodeOutputWorld')
    bg = n.new('ShaderNodeBackground')
    bg.inputs['Strength'].default_value = strength
    ramp = n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = rgb(bottom)
    ramp.color_ramp.elements[1].color = rgb(top)
    sep = n.new('ShaderNodeSeparateXYZ')
    tex = n.new('ShaderNodeTexCoord')
    m = n.new('ShaderNodeMapRange')
    m.inputs['From Min'].default_value = -1
    l.new(tex.outputs['Generated'], sep.inputs[0])
    l.new(sep.outputs['Z'], m.inputs['Value'])
    l.new(m.outputs[0], ramp.inputs[0])
    l.new(ramp.outputs[0], bg.inputs[0])
    l.new(bg.outputs[0], out.inputs[0])


def area(at, to, size, power, colour='#ffffff', size_y=None):
    d = bpy.data.lights.new('area', 'AREA')
    d.energy = power
    d.color = rgb(colour)[:3]
    d.size = size
    if size_y:
        d.shape = 'RECTANGLE'
        d.size_y = size_y
    o = bpy.data.objects.new('area', d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
    o.visible_camera = False
    return o


def camera(at, to=(0, 0, 0), lens=70, ortho=None, up='Y'):
    d = bpy.data.cameras.new('cam')
    if ortho:
        d.type = 'ORTHO'
        d.ortho_scale = ortho
    else:
        d.lens = lens
    o = bpy.data.objects.new('cam', d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', up).to_euler()
    bpy.context.scene.camera = o
    return o


def shoot(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def shoot_only(path, seen):
    """What there is to be seen of a few materials: each is in the colour that
    [seen] has under its name, and all else is black. The scene is of no more
    use afterwards."""
    colours = {name: glow(colour, 1.0) for name, colour in seen.items()}
    hidden = paint('#000000', rough=1, coat=0)
    for o in bpy.context.scene.objects:
        if o.type == 'LIGHT':
            o.hide_render = True
        elif hasattr(o.data, 'materials'):
            for i, m in enumerate(list(o.data.materials)):
                o.data.materials[i] = colours.get(m.name.split('.')[0], hidden)
    scene = bpy.context.scene
    scene.world = None
    scene.cycles.samples = min(scene.cycles.samples, 24)
    scene.cycles.use_denoising = False
    shoot(path)


# ---- materials

_materials = {}

def _set(node, name, value):
    if name in node.inputs:
        node.inputs[name].default_value = value


def paint(colour, rough=0.35, metal=0.0, coat=0.6, glow=None, power=0.0, clear=0.0, ior=1.45, bump=None):
    key = ('paint', colour, rough, metal, coat, glow, power, clear, ior, bump)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new('paint')
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    _set(b, 'Base Color', rgb(colour))
    _set(b, 'Roughness', rough)
    _set(b, 'Metallic', metal)
    _set(b, 'Coat Weight', coat)
    _set(b, 'Coat Roughness', 0.08)
    _set(b, 'IOR', ior)
    _set(b, 'Transmission Weight', clear)
    if glow:
        _set(b, 'Emission Color', rgb(glow))
        _set(b, 'Emission Strength', power)
    if bump:
        scale, amount = bump
        n, l = m.node_tree.nodes, m.node_tree.links
        noise = n.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = scale
        bp = n.new('ShaderNodeBump')
        bp.inputs['Strength'].default_value = amount
        l.new(noise.outputs[0], bp.inputs['Height'])
        l.new(bp.outputs[0], b.inputs['Normal'])
    _materials[key] = m
    return m


def metal(colour='#8d96a8', rough=0.28):
    return paint(colour, rough=rough, metal=1.0, coat=0.0)


def glow(colour, power=4.0):
    key = ('glow', colour, power)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new('glow')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    e = n.new('ShaderNodeEmission')
    e.inputs[0].default_value = rgb(colour)
    e.inputs[1].default_value = power
    out = n.new('ShaderNodeOutputMaterial')
    l.new(e.outputs[0], out.inputs[0])
    _materials[key] = m
    return m


def named(material, name):
    """[material], to be told from the others by its [name]."""
    if material.name.split('.')[0] != name:
        material.name = name
    return material


# What gives off light has the first of these names. What gives off the dark,
# and the frame round the light that does, have the others. A picture is taken
# of them alone, for the light or the dark to spread from (shine and gloom in
# finish.py).
LAMP, DARK, FRAME = 'lamp', 'dark', 'frame'


def dark(tone='#000000'):
    """What a black light is made of. It shows no light but its own [tone]."""
    return named(glow(tone, 1.0), DARK)


def glass(colour='#ffffff', rough=0.02, ior=1.4):
    return paint(colour, rough=rough, coat=0.0, clear=1.0, ior=ior)


# ---- solids

def _finish(o, mat, smooth=True, bevel=0, segments=4, subdivide=0):
    if mat:
        o.data.materials.append(mat)
    if bevel:
        b = o.modifiers.new('bevel', 'BEVEL')
        b.width = bevel
        b.segments = segments
        b.limit_method = 'ANGLE'
        b.angle_limit = math.radians(35)
    if subdivide:
        s = o.modifiers.new('sub', 'SUBSURF')
        s.levels = s.render_levels = subdivide
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
        if not subdivide:
            w = o.modifiers.new('norm', 'WEIGHTED_NORMAL')
            w.keep_sharp = True
    return o


def _turn(o, turn):
    o.rotation_euler = tuple(math.radians(a) for a in turn)
    return o


def box(size, at=(0, 0, 0), mat=None, round=0.08, turn=(0, 0, 0), segments=5):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    r = min(round, min(size) * 0.499)
    return _turn(_finish(o, mat, bevel=r, segments=segments), turn)


def ball(radius, at=(0, 0, 0), mat=None, scale=(1, 1, 1), turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=at, segments=64, ring_count=32)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _turn(_finish(o, mat), turn)


def rod(radius, length, at=(0, 0, 0), mat=None, turn=(0, 0, 0), round=0.0, top=None, sides=64):
    """A cylinder along z, or a cone where it is [top] wide at the top."""
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if top is None else top,
                                    depth=length, location=at)
    o = bpy.context.object
    return _turn(_finish(o, mat, bevel=round, segments=4), turn)


def ring(radius, thick, at=(0, 0, 0), mat=None, turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=thick, location=at,
                                     major_segments=96, minor_segments=20)
    return _turn(_finish(bpy.context.object, mat), turn)


def slab(points, depth, at=(0, 0, 0), mat=None, round=0.02, turn=(0, 0, 0), holes=(), segments=4):
    """An outline in the plane, [depth] thick, standing on z = 0."""
    curve = bpy.data.curves.new('outline', 'CURVE')
    curve.dimensions = '2D'
    curve.fill_mode = 'BOTH'
    for line in (points, *holes):
        s = curve.splines.new('POLY')
        s.points.add(len(line) - 1)
        for p, (x, y) in zip(s.points, line):
            p.co = (x, y, 0, 1)
        s.use_cyclic_u = True
    curve.extrude = max(0.0001, depth / 2 - round)
    curve.bevel_depth = round
    curve.bevel_resolution = segments
    # Drawn in by the bevel, so that the outline is the outline.
    curve.offset = -round
    o = bpy.data.objects.new('slab', curve)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.object
    for v in o.data.vertices:
        v.co.z += depth / 2
    o.location = at
    if mat:
        o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = abs(p.normal.z) < 0.999 and abs(p.normal.z) > 0.001
    return _turn(o, turn)


def lathe(profile, at=(0, 0, 0), mat=None, turn=(0, 0, 0), steps=96, smooth=True):
    """What [profile], a line of (radius, height), makes turned round z."""
    mesh = bpy.data.meshes.new('lathe')
    verts, faces = [], []
    for i in range(steps):
        a = 2 * math.pi * i / steps
        for r, z in profile:
            verts.append((r * math.cos(a), r * math.sin(a), z))
    n = len(profile)
    for i in range(steps):
        j = (i + 1) % steps
        for k in range(n - 1):
            faces.append((i * n + k, j * n + k, j * n + k + 1, i * n + k + 1))
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    o = bpy.data.objects.new('lathe', mesh)
    bpy.context.collection.objects.link(o)
    o.location = at
    if mat:
        mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = smooth
    bpy.context.view_layer.objects.active = o
    return _turn(o, turn)


def tube(points, thick, mat=None, smooth=True, closed=False):
    """A round bar along a line of points in space."""
    curve = bpy.data.curves.new('tube', 'CURVE')
    curve.dimensions = '3D'
    s = curve.splines.new('NURBS' if smooth else 'POLY')
    s.points.add(len(points) - 1)
    for p, c in zip(s.points, points):
        p.co = (*c, 1)
    s.use_cyclic_u = closed
    if smooth:
        s.order_u = min(4, len(points))
        s.use_endpoint_u = True
        s.resolution_u = 12
    curve.bevel_depth = thick
    curve.bevel_resolution = 6
    curve.use_fill_caps = True
    o = bpy.data.objects.new('tube', curve)
    bpy.context.collection.objects.link(o)
    if mat:
        curve.materials.append(mat)
    return o


def cut(o, tool):
    """Takes [tool] out of [o]."""
    b = o.modifiers.new('cut', 'BOOLEAN')
    b.operation = 'DIFFERENCE'
    b.object = tool
    b.solver = 'EXACT'
    # Before the bevel, if there is one, would round the cut as well.
    tool.hide_render = True
    tool.hide_viewport = False
    tool.display_type = 'WIRE'
    return o


def group(objects, at=(0, 0, 0), turn=(0, 0, 0), scale=1.0):
    """Puts [objects] together, to move, turn and size as one."""
    e = bpy.data.objects.new('group', None)
    bpy.context.collection.objects.link(e)
    for o in objects:
        if o.parent is None:
            o.parent = e
    e.location = at
    e.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return _turn(e, turn)
