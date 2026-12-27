"""Things that are poured into a vessel of some shape and come to rest there, by
the physics that comes with Blender. Where they came to lie is kept, as it takes
a while."""
import hashlib
import itertools
import json

from stuff import *

# How much larger everything is while it falls. The physics are made for things
# of a few metres.
SCALE = 10.0


def hull(o, corners=36):
    """The same thing with few corners, for falling."""
    import bmesh
    pts = np.array([v.co for v in o.data.vertices])
    i = np.arange(corners) + 0.5
    down, round_ = np.arccos(1 - 2 * i / corners), math.pi * (1 + 5 ** 0.5) * i
    ways = np.stack([np.cos(round_) * np.sin(down), np.sin(round_) * np.sin(down), np.cos(down)])
    b = bmesh.new()
    for k in sorted(set(np.argmax(pts @ ways, axis=0))):
        b.verts.new(pts[k])
    bmesh.ops.convex_hull(b, input=b.verts)
    m = bpy.data.meshes.new('hull')
    b.to_mesh(m)
    b.free()
    return m


def _pour(area, items, floor=0.0, wall=3.0, frames=170, seed=1, drop=0.35, friction=0.5, layers=0.5):
    r = random.Random(seed)
    scene = bpy.context.scene
    for o in list(bpy.context.selected_objects):
        o.select_set(False)
    if scene.rigidbody_world is None:
        bpy.ops.rigidbody.world_add()
    w = scene.rigidbody_world
    w.point_cache.frame_start, w.point_cache.frame_end = 1, frames
    scene.frame_set(1)
    w.substeps_per_frame, w.solver_iterations = 8, 12
    scene.gravity = (0, 0, -9.81 * 2.5)

    def fall(o, kind, shape, mass=1.0):
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.ops.rigidbody.object_add(type=kind)
        b = o.rigid_body
        b.collision_shape, b.friction, b.restitution, b.mass = shape, friction, 0.02, mass
        b.use_margin, b.collision_margin = True, 0.0
        b.linear_damping, b.angular_damping = 0.15, 0.5

    def block(size, at, turn=0.0):
        bpy.ops.mesh.primitive_cube_add(size=1, location=tuple(v * SCALE for v in at))
        o = bpy.context.object
        o.scale = tuple(v * SCALE for v in size)
        o.rotation_euler = (0, 0, turn)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        fall(o, 'PASSIVE', 'BOX')
        return o

    # The floor, and the walls as separate blocks round it.
    p = parts(area)[0]
    made = [block((4, 4, 1), (0, 0, floor - 0.5))]
    line = list(p.simplify(0.006).exterior.coords)
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        far = math.hypot(x1 - x0, y1 - y0)
        if far < 1e-6:
            continue
        nx, ny, thick = (y1 - y0) / far, -(x1 - x0) / far, 0.4
        made.append(block((far + 0.02, thick, wall), ((x0 + x1) / 2 + nx * thick / 2, (y0 + y1) / 2 + ny * thick / 2, wall / 2), math.atan2(y1 - y0, x1 - x0)))
    moving, z, spots, spheres = [], floor + drop, [], {}
    for which, radius, m, turn in items:
        room = p.buffer(-radius * 1.02)
        if room.is_empty:
            room = p.buffer(-radius * 0.9)
        if room.is_empty:
            room = p.centroid.buffer(0.001)
        x0, y0, x1, y1 = room.bounds
        for go in itertools.count():
            x, y = r.uniform(x0, x1), r.uniform(y0, y1)
            if not room.contains(Point(x, y)):
                continue
            if all((x - a) ** 2 + (y - b) ** 2 + (z - c) ** 2 > (radius + d) ** 2 for a, b, c, d in spots[-60:]):
                break
            if go > 40:
                z += radius * layers
        spots.append((x, y, z, radius))
        if m is None:
            key = round(radius, 4)
            if key not in spheres:
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=radius * SCALE)
                spheres[key] = bpy.context.object.data
                bpy.data.objects.remove(bpy.context.object)
        o = bpy.data.objects.new('falling', spheres[round(radius, 4)] if m is None else m)
        bpy.context.collection.objects.link(o)
        o.location = (x * SCALE, y * SCALE, z * SCALE)
        if m is not None:
            o.scale = (SCALE,) * 3
        o.rotation_euler = tuple(r.uniform(0, TAU) for _ in range(3)) if turn is None else tuple(math.radians(a) for a in turn)
        fall(o, 'ACTIVE', 'SPHERE' if m is None else 'CONVEX_HULL', mass=max(0.05, (radius * 10) ** 3))
        moving.append((which, o))
    for f in range(1, frames + 1):
        scene.frame_set(f)
    rest = []
    for which, o in moving:
        at, q, _ = o.matrix_world.decompose()
        rest.append((which, list(at / SCALE), list(q.to_euler())))
    for o in made + [o for _, o in moving]:
        bpy.data.objects.remove(o)
    bpy.ops.rigidbody.world_remove()
    scene.frame_set(1)
    return rest


def pour(area, items, **more):
    """Lets things fall into [area], onto its floor. [items] is a list of (which,
    radius, mesh or None for a ball, turn or None for any). Says where each has
    come to rest: (which, place, turn)."""
    of = [area.wkt, sorted(more.items())] + [(w, r, turn, None if m is None else [tuple(round(c, 5) for c in v.co) for v in m.vertices]) for w, r, m, turn in items]
    path = os.path.join(KEPT, f'pour-{hashlib.sha1(repr(of).encode()).hexdigest()[:16]}.json')
    if not os.path.exists(path):
        os.makedirs(KEPT, exist_ok=True)
        # Only all of it is ever there to be read by another one that needs it.
        part = f'{path}.{os.getpid()}'
        with open(part, 'w') as f:
            json.dump(_pour(area, items, **more), f)
        os.replace(part, path)
    with open(path) as f:
        got = [(w, Vector(a), Euler(q)) for w, a, q in json.load(f)]
    # Whatever has jumped out is left away.
    room, floor = area.buffer(0.04), more.get('floor', 0.0)
    return [g for g in got if room.contains(Point(g[1].x, g[1].y)) and floor - 0.05 < g[1].z < floor + 0.9]
