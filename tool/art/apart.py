"""Whether any barrel of Plunder or basket of Bazaar goes into the one beside it, where
the game has them stand (`Cluster._shapes` in lib/ui/clusters.dart). Only the models can
tell, as the silk hangs down over the side of a barrel and goes further than its outline.

    pip install bpy numpy pillow fonttools shapely scipy
    python tool/art/apart.py [plunder | bazaar] [<colour> ...]

For any two that stand side by side it says how much there is between them, in widths of a
token. Less than nothing is how far the one goes into the other.
"""
import sys

from shapely import contains_xy

import barrels
import baskets
from bench import ROOT
from vessels import *
from mathutils.bvhtree import BVHTree

LOOKS = {
    'plunder': lambda kind: barrels.vessel(kind, barrels.Sight(*barrels.SEEN[kind][0]), True),
    'bazaar': baskets.vessel,
}

# How far it is looked for, and how closely. The faces of them all but touch.
FAR, NEAR = 0.2, 0.005


def places():
    """Where three of each colour stand and where four do, as the game has it."""
    code = open(os.path.join(ROOT, 'lib/ui/clusters.dart')).read()
    shapes = code[code.index('_shapes = ['):]
    def of(name):
        return [[(float(x or 0), float(y or 0)) for x, y in re.findall(r'Offset(?:\.zero|\((-?[\d.]+), (-?[\d.]+)\))', block)]
                for block in re.findall(name + r': \[(.*?)\]', shapes, re.S)]
    return dict(zip(KINDS, zip(of('three'), of('four'))))


def outside(made, inner):
    """The corners and the faces of all that is not well inside a vessel."""
    points, faces, count = [], [], 0
    bpy.context.view_layer.update()
    seen = bpy.context.evaluated_depsgraph_get()
    for thing in made:
        thing = thing.evaluated_get(seen)
        mesh = thing.to_mesh()
        at = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get('co', at)
        turned = np.array(thing.matrix_world)
        at = at.reshape(-1, 3) @ turned[:3, :3].T + turned[:3, 3]
        mesh.calc_loop_triangles()
        three = np.empty(len(mesh.loop_triangles) * 3, np.int32)
        mesh.loop_triangles.foreach_get('vertices', three)
        three = three.reshape(-1, 3)
        used, three = np.unique(three[(~contains_xy(inner, at[:, 0], at[:, 1]))[three].any(1)], return_inverse=True)
        points.append(at[used])
        faces.append(three.reshape(-1, 3) + count)
        count += len(used)
        thing.to_mesh_clear()
    return np.concatenate(points), np.concatenate(faces).tolist()


def between(points, faces, x, y):
    """How much there is between a vessel and one that is so far to the right of it and so
    much nearer, or nothing if that is more than FAR."""
    here = BVHTree.FromPolygons(points.tolist(), faces)
    far = math.hypot(x, y)
    def touch(closer):
        less = 2 * (1 - closer / far)
        return bool(here.overlap(BVHTree.FromPolygons((points + (x * less, -y * less, 0)).tolist(), faces)))
    if not touch(FAR):
        return None
    fits, too_much = -FAR, FAR
    while too_much - fits > NEAR:
        tried = (fits + too_much) / 2
        fits, too_much = (fits, tried) if touch(tried) else (tried, too_much)
    return fits


if __name__ == '__main__':
    asked = sys.argv[1:]
    fine = True
    for look in [look for look in LOOKS if look in asked] or LOOKS:
        for kind, (three, four) in places().items():
            if any(kind in KINDS for kind in asked) and kind not in asked:
                continue
            fresh(8, (64, 64), False)
            forget()
            model = outside(LOOKS[look](kind).made, outline_of(kind).area(0.14))
            ways = {(round(b[0] - a[0], 3), round(b[1] - a[1], 3))
                    for spots in (three, four) for i, a in enumerate(spots) for b in spots[i + 1:]}
            for way in sorted(ways):
                space = between(*model, *way)
                if space is not None:
                    fine &= space > -NEAR
                    print(f'{look}, {kind}: {space:+.3f} at {way}', flush=True)
    sys.exit(0 if fine else 'Some go into others.')
