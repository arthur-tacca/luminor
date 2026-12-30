"""The twelve captains of Plunder, head and shoulders, like small figures that
somebody has painted by hand. They look out of the picture.

A captain faces -y, with x to the right as it is seen and z up. The middle of what
is seen of one is at z = 0.55, and whatever matters is within a circle of [ACROSS]
units about that.
"""
from sculpt import *

ACROSS = 2.7
MIDDLE = 0.55
FINE = 0.011

GOLD, LINEN, INK_ = '#e0a02c', '#efe4cc', '#17141a'


# ---- what they are made of

def clay(**more):
    return mat('clay' + repr(sorted(more.items())), lambda: painted_clay(**more))


def cloth():
    return mat('cloth', lambda: painted_clay(0.72, 0.0, 0.6, 0.22, (90, 0.12)))


def gold():
    return brass('#f0b03a', 0.26)


# ---- eyes

def eye(at, r, iris='#c98a1e', look=(0, 0), white='#f4efe2', pupil=0.36, wide=0.68):
    """A ball that looks at whoever looks at it, or [look] degrees past them, to the
    right and up."""
    n, m = 72, 48
    # Where its colours change there is a ring of corners on both sides.
    edges = [math.asin(min(1, wide * pupil)), math.asin(wide * 0.93), math.asin(wide)]
    rings = sorted(set(list(np.linspace(0, math.pi, m)) + [e + s for e in edges for s in (-0.004, 0.004)]))
    p, tone = [], []
    for a in rings:
        c = '#0b0a0d' if a < edges[0] else iris if a < edges[1] else '#231a12' if a < edges[2] else white
        c = lin(c)
        if edges[0] <= a < edges[1]:
            c = c * (0.62 + 0.75 * (a - edges[0]) / (edges[1] - edges[0]))
        for i in range(n):
            b = TAU * i / n
            p.append((r * math.sin(a) * math.cos(b), -r * math.cos(a), r * math.sin(a) * math.sin(b)))
            tone.append(c * (1 + 0.16 * math.sin(b * 11) * (edges[0] <= a < edges[1])))
    o = net(np.array(p).reshape(len(rings), n, 3), np.array(tone).reshape(len(rings), n, 3), mat('eye', lambda: toned(0.06, 1.0)), (False, True))
    o.location = at
    o.rotation_euler = (math.radians(look[1]), 0, math.radians(look[0]))
    return o


def lid(at, r, open_=20, lean=0, up=True, thick=0.03):
    """The skin over an eye, or [up] is not true under it, that leaves it [open_] so many
    degrees from the level. It leans in towards the nose for a hard look."""
    a = math.radians(open_)
    way = turn3(0, lean, 0) @ np.array([0, math.sin(a), math.cos(a) if up else -math.cos(a)])
    return also(lump(at, r + thick), side(at, -way))


# ---- hats and other clothes

def bent(depth=0.55, back=0.42):
    """Round the head: the further from the middle, the further away."""
    return lambda x, z: -depth + back * x * x


def mirrored(line):
    """The right half of an outline, and the left with it."""
    return [(x, z) for x, z in line] + [(-x, z) for x, z in line[::-1] if x > 1e-6]


def skull_and_bones(k=1.0):
    from barrels import skull
    head = moved(affinity.scale(skull(), 0.6 * k, 0.6 * k, origin=(0, 0)), 0, 0.12 * k)
    bones = []
    for a in (24, -24):
        bone = unary_union([rect(-0.85, -0.075, 0.85, 0.075)] + [circle(0.125, s * 0.87, t * 0.09) for s in (-1, 1) for t in (-1, 1)])
        bones.append(moved(turned(affinity.scale(bone, k, k, origin=(0, 0)), a), 0, -0.36 * k))
    return unary_union([head] + [b.difference(head.buffer(0.07 * k)) for b in bones])


def on(area_, bend, at, mat_, out=0.02, thick=0.03, turn=(0, 0, 0)):
    """An emblem on something that is [bend]ed like that."""
    made = solid(area_, thick, (0, 0, 0), mat_, 0.006)
    for o in made:
        for v in o.data.vertices:
            x, z, up = v.co
            v.co = (x, bend(x + at[0], z + at[2]) - out - up, z)
        o.location = (at[0], at[1], at[2])
        o.data.update()
    return made


def pirate_hat(z=1.0, colour='#1d1a20', trim=GOLD, wide=1.12, high=0.62, sign='skull', lean=0, y=0.0, plume=None, quill=None, lined=False, skull_=LINEN, size=0.36):
    """With its front turned up, wide and pointed at both ends. If its [plume] has a [quill]
    of another colour it is a curled one at the right, or else a plain one at the left."""
    c = Clay(colour)
    bend = bent(0.62, 0.36 / wide ** 2 * 1.2)
    top = smoothed(mirrored([(0, z + high), (0.2, z + high * 0.97), (0.46, z + high * 0.66), (0.72, z + high * 0.34), (wide * 0.92, z + 0.13), (wide, z - 0.06), (wide * 0.93, z - 0.13), (0.7, z - 0.05), (0.36, z - 0.02), (0, z - 0.02)]), 3)
    c.add(lump((0, 0.05, z + 0.03), (0.68, 0.66, 0.5)), colour)
    c.cut(side((0, 0, z - 0.02), (0, 0, 1)))
    front = sheet_([tuple(p) for p in top], 0.05, bend, ease=0.8)
    c.add(front, colour, 0.03)
    back = sheet_([(x * 0.9, zz - 0.04) for x, zz in top], 0.05, lambda x, q: 0.62 - 0.4 * x * x, ease=0.8)
    c.add(back, colour, 0.03)
    # A cord along the edge.
    edge = Polygon(top)
    line = np.array(edge.buffer(-0.012).exterior.coords)[:-1]
    cord = [(x, float(bend(x, q)) - 0.028, q) for x, q in line]
    made = [c.mesh(cloth(), FINE)]
    if trim:
        made.append(strands([cord + cord[:2]], mat('trim ' + trim, lambda: paint(trim, rough=0.4, coat=0.4, metal=0.5)), 0.026, smooth=False))
    if sign == 'skull':
        made += on(skull_and_bones(size), bend, (0, 0, z + high * 0.4), mat('bone ' + skull_, lambda: paint(skull_, rough=0.6, coat=0.1)), 0.03, 0.03)
    if quill:
        made += curled((0.3, -0.12, z + 0.2), plume, quill, lined=lined)
    elif plume:
        made += feather((-0.42, 0.1, z + 0.25), plume, lined=lined)
    return group(made, (0, y, 0), (0, lean, 0))


def feather(at, colour, long=0.95, turn=(18, -34, 0), lined=False):
    """A plume that bends over."""
    c = Clay(colour)
    spine = [(0, 0, 0), (0.02, 0, 0.3 * long), (-0.06, 0.02, 0.62 * long), (-0.26, 0.05, 0.86 * long), (-0.5, 0.08, 0.9 * long)]
    c.add(limb(spine, [0.03, 0.12, 0.155, 0.13, 0.05]), colour)
    c.worked(lambda p: 0.013 * np.sin((p[:, 0] * 1.3 + p[:, 2]) * 66) - 0.02 * np.clip(1 - np.abs(p[:, 1]) / 0.03, 0, 1) * 0)
    o = c.mesh(cloth(), FINE * 1.3)
    o.scale = (1, 0.45, 1)
    if lined:
        o[LINED] = True
    return [group([o], at, turn)]


def curled(at, colour, quill, long=0.7, wide=0.15, lined=False):
    """A plume that bends over to the right, with a [quill] in it and barbs that are few and
    large."""
    from scipy.interpolate import CubicSpline
    from shapely.geometry import LineString
    line = np.array([(0, 0), (0.1, 0.27), (0.3, 0.47), (0.6, 0.53), (0.88, 0.38), (1.0, 0.12)]) * long
    along = CubicSpline(np.linspace(0, 1, len(line)), line)
    q = np.linspace(0, 1, 241)
    p, d = along(q), along(q, 1)
    d = d / np.linalg.norm(d, axis=1, keepdims=True)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    full = wide * np.clip(np.sin(math.pi * np.clip(q, 0.05, 1) ** 0.8), 0, 1) ** 0.55 * np.clip(q / 0.16, 0.18, 1)
    barb = 1 - 0.34 * (1 - (q * 10) % 1) ** 1.6
    edges = [p + s * n * (full * barb)[:, None] + d * (full * 0.55)[:, None] for s in (1, -1)]
    outline = unary_union([Polygon(np.concatenate([edges[0], edges[1][::-1]])).buffer(0), LineString(p[:60]).buffer(0.028 * long)])
    outline = max(outline.geoms, key=lambda g: g.area) if hasattr(outline, 'geoms') else outline
    bend = lambda x, z: -0.12 * np.clip(x / long, 0, 1) ** 2

    def combed(o):
        far = np.linalg.norm(o[:, None, ::2] - p[None, ::3], axis=2)
        i, off = far.argmin(1) * 3, far.min(1)
        return 0.014 * np.sin((q[i] - 0.22 * off / long) * TAU * 20) * np.clip(off / 0.05, 0, 1)
    c = Clay(colour)
    c.add(sheet_([tuple(e) for e in np.array(outline.simplify(0.004).exterior.coords)[:-1]], 0.07, bend, round=0.03, ease=0.9), colour)
    c.worked(combed)
    c.dye(limb([(x, float(bend(x, z)) - 0.04, z) for x, z in p[::24]], np.linspace(0.034, 0.012, 11) * long), quill, 0.02, 0.9)
    o = c.mesh(clay(rough_=0.6, coat=0.05), FINE)
    if lined:
        o[LINED] = True
    return [group([o], at)]


def flying(line, wide, thick=0.05):
    """The end of a cloth in the wind, along a [line] that goes to the right. It gets as
    [wide] as that, and has a notch at its end."""
    from scipy.interpolate import CubicSpline
    along = CubicSpline(np.linspace(0, 1, len(line)), np.array(line, float))
    q = np.linspace(0, 1, 60)
    p, d = along(q), along(q, 1)[:, [0, 2]]
    d = d / np.linalg.norm(d, axis=1, keepdims=True)
    n = np.stack([-d[:, 1], d[:, 0]], 1) * (wide / 2 * (0.42 + 0.58 * np.clip(q / 0.7, 0, 1)))[:, None]
    middle = p[:, [0, 2]]
    outline = [*(middle + n), middle[-1] - d[-1] * wide * 0.42, *(middle - n)[::-1]]
    bend = lambda x, z: np.interp(x, p[:, 0], p[:, 1])
    return sheet_([tuple(e) for e in outline], thick, bend, round=0.018, ease=0.8)


def scarf(head, colour, spots='#f4ead2', z=0.98, lean=8, knot=1, tail=True, dots=True, wind=False):
    """A cloth tied over the top of a [head], with its knot at one side. The [wind] can
    have its ends, if that is the right one."""
    c = Clay(colour)
    c.add(also(shell(head, -0.02, 0.05), side((0, -0.6, z), (0, math.sin(math.radians(lean)), -math.cos(math.radians(lean)))), k=0.02), colour, 0.01)
    if knot:
        x = 0.62 * knot
        c.add(lump((x, 0.06, z - 0.02), (0.13, 0.13, 0.12)), colour, 0.04)
        if wind:
            for line in (((x + 0.02, 0.06, z + 0.02), (x + 0.23, -0.03, z + 0.08), (x + 0.44, 0.04, z), (x + 0.63, -0.04, z + 0.05), (x + 0.79, 0, z + 0.12)),
                         ((x, 0.03, z - 0.05), (x + 0.18, -0.07, z - 0.17), (x + 0.35, 0, z - 0.19), (x + 0.54, -0.09, z - 0.31), (x + 0.69, -0.05, z - 0.31))):
                c.add(flying(line, 0.22), colour, 0.02)
        elif tail:
            for a, b in (((x + 0.12 * knot, 0.08, z - 0.1), (x + 0.3 * knot, 0.08, z - 0.42)), ((x + 0.05 * knot, 0.0, z - 0.14), (x + 0.12 * knot, -0.02, z - 0.56))):
                c.add(limb([(x, 0.06, z - 0.02), a, b], [0.05, 0.09, 0.11]), colour, 0.03)
    if dots:
        pale = lin(spots)
        i = np.arange(150) + 0.5
        down, about = np.arccos(1 - 2 * i / 150), math.pi * (1 + 5 ** 0.5) * i
        ways = np.stack([np.cos(about) * np.sin(down), np.sin(about) * np.sin(down), np.cos(down)])

        def print_(p, was, out):
            q = p - np.array([0, 0.1, 0.66])
            near = (q / np.linalg.norm(q, axis=1, keepdims=True) @ ways).max(1)
            k = np.clip((near - math.cos(math.radians(5.4))) / 0.0016, 0, 1)[:, None]
            return was + (pale - was) * k
        c.dyed(print_)
    return c.mesh(cloth(), FINE)


def patch(head, at, r=0.17, lean=24, colour='#1a171c'):
    """Over one eye, with the band that holds it."""
    c = Clay(colour)
    c.add(also(shell(head, 0.0, 0.05), lump(at, (r, 0.4, r * 1.08)), k=0.03), colour, 0.02)
    a = math.radians(lean)
    band_ = also(shell(head, 0.0, 0.026), strip(at, (-math.sin(a), 0, math.cos(a)), 0.05))
    c.add(band_, colour, 0.02)
    return c.mesh(clay(rough_=0.4, coat=0.4), FINE)


def coat(colour, lining, collar=None, buttons=True, z=-0.38, wide=1.0, shirt=LINEN, epaulettes=False, deep=0.55, neck=0.36):
    """Shoulders in a coat with its collar up and a cloth at the neck."""
    c = Clay(colour)
    c.add(lump((0, 0.12, z - 0.42), (wide, deep, 0.62)), colour)
    c.add(both(lambda s: lump((s * 0.72 * wide, 0.1, z - 0.3), (0.34, 0.36, 0.34))), colour, 0.16)
    # The shirt, between the two sides of it.
    c.add(sheet_([(-0.3, z - 1.0), (0.3, z - 1.0), (0.34, z + 0.1), (-0.34, z + 0.1)], 0.16, lambda x, q: -deep * 0.86 + 0.5 * x * x + 0.35 * (q - z) * 0 + 0.12, ease=0.9), shirt, 0.02)
    for s in (-1, 1):
        # A lapel turned back, with a line along its edge.
        lap = smoothed([(s * 0.1, z - 1.0), (s * 0.2, z - 0.5), (s * 0.16, z - 0.1), (s * 0.44, z + 0.16), (s * 0.6, z - 0.1), (s * 0.44, z - 0.52), (s * 0.4, z - 1.0)][::s], 2)
        c.add(sheet_([tuple(p) for p in lap], 0.05, lambda x, q: -deep - 0.02 + 0.55 * x * x - 0.12 * (q - z - 0.1), ease=0.85), lining, 0.015)
    c.add(also(shell(lump((0, 0.08, z + 0.1), (0.52, 0.46, 0.5)), -0.03, 0.04), side((0, 0, z + 0.22), (0, 0.25, 1)), side((0, 0, z - 0.2), (0, 0, -1)),
               without(side((0, 0, -9), (0, 0, -1)), lump((0, -0.62, z + 0.1), (0.3, 0.4, 0.6)))), collar or colour, 0.02)
    made = [c.mesh(cloth(), FINE)]
    # The neckcloth: folds, one over another.
    n = Clay(shirt)
    for i, (q, w, d) in enumerate(((z + 0.12, 0.3, 0.44), (z + 0.0, 0.27, 0.5), (z - 0.14, 0.22, 0.54))):
        n.add(limb([(-w, -d + 0.16, q + 0.05), (0, -d - 0.04, q - 0.03), (w, -d + 0.16, q + 0.05)], [0.05, 0.1, 0.05]), shirt, 0.03)
    n.add(lump((0, -0.56, z + 0.02), (0.11, 0.09, 0.1)), shirt, 0.03)
    made.append(n.mesh(cloth(), FINE))
    if buttons:
        for s in (-1, 1):
            for i in range(3):
                q = z - 0.22 - 0.2 * i
                x = s * (0.33 - 0.02 * i)
                made.append(ball(0.045, (x, -deep - 0.06 + 0.55 * x * x - 0.12 * (q - z - 0.1), q), gold(), scale=(1, 0.55, 1)))
    if epaulettes:
        for s in (-1, 1):
            made += epaulette((s * 0.78 * wide, 0.06, z + 0.02), s)
    return made


def epaulette(at, s):
    x, y, z = at
    made = [ball(0.25, (x, y, z), gold(), scale=(1.05, 0.95, 0.32), turn=(0, s * 16, 0))]
    fringe = []
    for i in range(22):
        a = math.radians(-150 + 240 * i / 21) if s > 0 else math.radians(30 - 240 * i / 21 + 180 - 0)
        a = math.radians(-120 + 240 * i / 21) + (0 if s > 0 else math.pi)
        px, py = x + 0.25 * math.cos(a), y + 0.23 * math.sin(a)
        fringe.append([(px, py, z - 0.02), (px + 0.03 * math.cos(a), py + 0.03 * math.sin(a), z - 0.12), (px + 0.03 * math.cos(a), py + 0.03 * math.sin(a), z - 0.24)])
    made.append(strands(fringe, gold(), 0.024))
    made.append(ring(0.235, 0.03, (x, y, z - 0.03), gold(), (0, s * 16, 0)))
    return made


def earring(at, r=0.12):
    return ring(r, 0.024, at, gold(), (90, 0, 78))


# ---- mouths

def ivory():
    return mat('tooth', lambda: paint('#f8efd8', rough=0.3, coat=0.6))


def across(c, points):
    """Each of [points], which are only (x, z), at the front of the face as it is by now."""
    face, ys = c.shape(), np.linspace(-1.5, 0.3, 721)
    made = []
    for x, z in points:
        d = face.far(np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], -1)[None])[0]
        made.append((x, float(ys[(d < 0).argmax()]), z))
    return made


class Mouth:
    """An open one, between the lines [up] and [low]. Each is a few points (x, z), from
    one corner to the other, where both are the same. It goes into [c] as far as [deep],
    with a [lip] of its own round it if there is a colour for that. So the teeth are in
    it, and only their ends are seen: laid on the face, they look stuck on."""

    def __init__(self, c, up, low, inside='#4a151a', deep=0.3, lip=None, fat=0.03, tongue=None):
        from scipy.interpolate import CubicSpline
        self.x0, self.x1 = up[0][0], up[-1][0]
        xs = np.linspace(self.x0, self.x1, 33)
        # The upper line is 1 and the lower one -1: where it is, and how far forward the
        # face is along it.
        self.edge = {s: CubicSpline(*np.transpose(line)) for s, line in ((1, up), (-1, low))}
        self.front = {s: np.poly1d(np.polyfit(xs, [y for _, y, _ in across(c, zip(xs, self.edge[s](xs)))], 4)) for s in (1, -1)}
        if lip:
            for s in (1, -1):
                c.add(limb([(x, self.front[s](x) + fat * 0.55, self.edge[s](x) + s * fat * 0.35) for x in xs[::2]], fat), lip, 0.03, 0.02)
        line = [(x, float(self.edge[1](x))) for x in xs] + [(x, float(self.edge[-1](x))) for x in xs[::-1][1:-1]]
        mid = lambda x, z: (self.front[1](x) + self.front[-1](x)) / 2
        c.cut(sheet_(line, 2 * deep, mid, ease=0.7, round=0.01), inside, 0.012)
        # Where the face goes back further than that, it is as dark there.
        c.dye(sheet_(line, 2 * deep, lambda x, z: mid(x, z) + 1.6 * deep, ease=0.7, round=0.01), inside, 0.01)
        if tongue:
            x = (self.x0 + self.x1) / 2
            z = float(self.edge[-1](x))
            c.add(lump((x, mid(x, z) + deep * 0.62, z + 0.015), ((self.x1 - self.x0) * 0.3, deep * 0.4, 0.06)), tongue, 0.02, 0.01)

    def tooth(self, x, s=1, wide=0.08, long=0.07, root=0.045, back=0.05, mat_=None):
        """One that comes out from behind the upper lip, or for [s] = -1 the lower one."""
        e, f = self.edge[s], self.front[s]
        roll, yaw = -math.atan(float(e(x, 1))), math.atan(float(f.deriv()(x)))
        down = -s * np.array([math.sin(roll), 0, math.cos(roll)]) * (long - root) / 2
        at = np.array([x, f(x) + back, float(e(x))]) + down
        return box((wide, 0.07, long + root), tuple(at), mat_ or ivory(), 0.018, turn=(0, math.degrees(roll), math.degrees(yaw)))

# ---- the captains

# Whatever is marked with this goes over the ring that a captain is seen in.
OVER_RING = 'over-ring'

# And whatever is marked with this gets a thin dark line round it.
LINED = 'lined'


def dog():
    """An old sea dog, with more jaw than anything else."""
    fawn, pale, dark = '#b9793f', '#f0e0c4', '#4a2c1c'
    c = Clay(fawn)
    c.add(lump((0, 0.08, 0.62), (0.68, 0.62, 0.56)), fawn)
    c.add(lump((0, 0.1, 0.05), (0.62, 0.5, 0.5)), fawn, 0.2)
    c.add(both(lambda s: lump((s * 0.42, -0.2, 0.36), (0.32, 0.32, 0.3))), fawn, 0.12)
    # The lower jaw stands out below the lips that hang at both sides.
    c.add(lump((0, -0.42, 0.03), (0.4, 0.33, 0.2)), pale, 0.08, 0.16)
    c.add(both(lambda s: lump((s * 0.24, -0.52, 0.3), (0.27, 0.24, 0.27), (0, s * 12, 0))), pale, 0.05, 0.16)
    c.add(lump((0, -0.56, 0.5), (0.22, 0.2, 0.14)), pale, 0.08, 0.14)
    c.add(both(lambda s: lump((s * 0.24, -0.45, 0.88), (0.24, 0.14, 0.08), (0, s * 22, 0))), fawn, 0.06)
    # Folds over the nose.
    c.add([limb([(-0.24, -0.52, 0.64), (0, -0.66, 0.68), (0.24, -0.52, 0.64)], [0.04, 0.06, 0.04])], fawn, 0.04)
    c.cut(limb(across(c, [(0, 0.22), (0, 0.3), (0, 0.38), (0, 0.44)]), 0.022), dark, 0.035)
    m = Mouth(c, [(-0.43, 0.03), (-0.22, 0.15), (0, 0.235), (0.22, 0.15), (0.43, 0.03)], [(-0.43, 0.03), (-0.22, 0.085), (0, 0.145), (0.22, 0.085), (0.43, 0.03)],
              '#3a1a16', deep=0.16)
    c.add(limb([(x, m.front[-1](x) - 0.015, float(m.edge[-1](x)) - 0.045) for x in np.linspace(-0.38, 0.38, 13)], 0.05), pale, 0.05)
    c.dye(both(lambda s: lump((s * 0.27, -0.52, 0.72), (0.2, 0.2, 0.17))), dark, 0.12, 0.55)
    c.cut(both(lambda s: lump((s * 0.27, -0.55, 0.71), 0.125)), dark, 0.05)
    c.add([lid((s * 0.27, -0.5, 0.71), 0.135, 12, s * 16) for s in (-1, 1)], fawn, 0.03)
    c.add([lid((s * 0.27, -0.5, 0.71), 0.135, 48, s * -8, up=False) for s in (-1, 1)], '#c98d6a', 0.03)
    # Ears that have been in a few fights.
    c.add(both(lambda s: leaf((s * 0.58, -0.02, 0.98), 0.62, 0.2, 0.06, (0, s * 158, 0), 0.12)), dark, 0.05, 0.05)
    c.worked(lambda p: 0.008 * rough(p, 9, 1))
    head = c.shape()
    c.mesh(clay(), FINE)
    n = Clay(INK_)
    n.add(lump((0, -0.76, 0.52), (0.155, 0.11, 0.105)), INK_)
    n.cut(both(lambda s: lump((s * 0.07, -0.87, 0.5), (0.034, 0.05, 0.03))), k=0.02)
    n.mesh(clay(rough_=0.2, coat=0.8, wash=0.3, edge=0.1), FINE * 0.8)
    for s in (-1, 1):
        eye((s * 0.27, -0.5, 0.71), 0.13, '#b87a26')
        # A tusk comes up from behind the lower lip and curves back a little.
        tooth = Clay('#f6ecd2')
        x = s * 0.215
        a, b, tip = (np.array(q) for q in ((x, m.front[-1](x) + 0.035, 0.05), (x * 1.04, m.front[1](x) - 0.012, 0.18), (x * 0.95, m.front[1](x) - 0.06, 0.34)))
        ts = np.linspace(0, 1, 10)
        bend = 2 * b - (a + tip) / 2
        tooth.add(limb([tuple(a * (1 - t) ** 2 + 2 * bend * t * (1 - t) + tip * t * t) for t in ts], [0.064 * (1 - t ** 2.3) + 0.009 for t in ts]))
        tooth.mesh(clay(rough_=0.25, coat=0.6), FINE * 0.8)
    pirate_hat(1.03)
    coat('#243a63', '#8d2f2a')
    return head


def cat():
    """The ship's cat. She has one eye left, and it is enough."""
    fur, pale, dark = '#8b8f98', '#eceae4', '#4c5059'
    c = Clay(fur)
    c.add(lump((0, 0.08, 0.62), (0.66, 0.58, 0.53)), fur)
    c.add(lump((0, 0.12, 0.0), (0.44, 0.42, 0.5)), fur, 0.2)
    c.add(both(lambda s: lump((s * 0.4, -0.12, 0.42), (0.3, 0.3, 0.25))), fur, 0.12)
    c.add(both(lambda s: lump((s * 0.13, -0.52, 0.36), (0.17, 0.15, 0.13))), pale, 0.05, 0.12)
    c.add(lump((0, -0.42, 0.2), (0.18, 0.2, 0.12)), pale, 0.07, 0.12)
    c.add(lump((0, -0.5, 0.55), (0.1, 0.16, 0.16)), fur, 0.09)
    # Ears with a nick in one of them.
    pinna = lambda w, h: [tuple(p) for p in smoothed([(-w, 0), (-w * 0.72, h * 0.45), (-w * 0.2, h * 0.94), (w * 0.2, h * 0.94), (w * 0.72, h * 0.45), (w, 0)], 2)]
    for s in (-1, 1):
        at, turn = (s * 0.43, 0.02, 0.9), (0, s * 15, s * -14)
        c.add(sheet_(pinna(0.27, 0.66), 0.09, lambda x, z: 0.9 * x * x - 0.02, at, turn), fur, 0.07)
        c.dye(sheet_([(x, z + 0.05) for x, z in pinna(0.17, 0.5)], 0.06, lambda x, z: 0.9 * x * x - 0.09, at, turn), '#d9a09a', 0.05)
    c.cut(lump((-0.68, 0.0, 1.3), 0.075), k=0.015)
    c.cut(both(lambda s: limb([(0, -0.66, 0.34), (s * 0.08, -0.68, 0.28), (s * 0.2, -0.6, 0.27)], [0.014, 0.014, 0.01])), '#3a2a2c', 0.02)
    c.cut(lump((0.27, -0.5, 0.66), (0.16, 0.14, 0.14)), dark, 0.04)
    c.add(lid((0.27, -0.45, 0.65), 0.15, 22, -24), fur, 0.03)
    c.add(lid((0.27, -0.45, 0.65), 0.15, 34, -10, up=False), pale, 0.03)

    def stripes(p, was, out):
        x, y, z = p.T
        mask_ = np.clip((z - 0.2) / 0.2, 0, 1) * np.clip((np.linalg.norm(was, axis=1)[:] - 0) / 9, 1, 1)
        a = np.sin(np.abs(x) * 17 + 2.2 * np.sin(z * 5) + 0.6) * np.clip((z - 0.78) / 0.12, 0, 1)
        b = np.sin(z * 19 + np.abs(x) * 6) * np.clip((np.abs(x) - 0.4) / 0.1, 0, 1) * np.clip((0.86 - z) / 0.1, 0, 1)
        k = np.clip((np.maximum(a, b) - 0.25) / 0.3, 0, 1) * mask_ * np.clip((0.62 - was.mean(1)) / 0.15, 0, 1)
        return was + (lin(dark) - was) * (0.85 * k)[:, None]
    c.dyed(stripes)
    c.worked(lambda p: 0.007 * rough(p * np.array([1, 1, 0.5]), 14, 2))
    head = c.shape()
    c.mesh(clay(), FINE)
    n = Clay('#c97f7c')
    n.add(lump((0, -0.665, 0.45), (0.075, 0.05, 0.05)))
    n.mesh(clay(rough_=0.25, coat=0.6), FINE * 0.7)
    eye((0.27, -0.45, 0.65), 0.15, '#f0b51f', pupil=0.4, wide=0.88)
    patch(head, (-0.27, -0.5, 0.67), 0.18, -24)
    white = mat('whisker', lambda: paint('#fbf7ee', rough=0.4, coat=0.2))
    strands([[(s * 0.2, -0.62, 0.36 - 0.05 * i), (s * 0.5, -0.66, 0.4 - 0.1 * i), (s * 0.86, -0.56, 0.42 - 0.17 * i)] for s in (-1, 1) for i in range(3)], white, 0.022)
    earring((0.74, -0.08, 0.98), 0.1)
    coat('#7a2436', '#d9a441', shirt='#efe4cc')
    return head


def crab():
    """She needs no hook."""
    shell_, pale, dark = '#dc6a24', '#f6d9b0', '#7c2a12'
    c = Clay(shell_)
    c.add(lump((0, 0.05, 0.38), (0.92, 0.6, 0.6)), shell_)
    c.add(lump((0, -0.22, 0.2), (0.74, 0.42, 0.42)), pale, 0.08, 0.1)
    c.add(both(lambda s: [spike((s * 0.8, 0.0, q), (s * (0.8 + o), -0.02, q + 0.1), 0.1) for q, o in ((0.3, 0.26), (0.55, 0.22), (0.76, 0.1))][0]), shell_, 0.04)
    for s in (-1, 1):
        for q, o, x in ((0.52, 0.22, 0.8), (0.74, 0.17, 0.7)):
            c.add(spike((s * x, 0.0, q), (s * (x + o), -0.02, q + 0.12), 0.09), shell_, 0.04)
        for x, z, r in ((0.55, 0.62, 0.06), (0.68, 0.44, 0.05), (0.42, 0.74, 0.05), (0.3, 0.68, 0.035), (0.62, 0.72, 0.04)):
            c.add(lump((s * x, -0.32 + 0.35 * x * x, z), r), '#f08a3e', 0.03)
        # Legs, folded under it.
        for i in range(3):
            c.add(limb([(s * 0.6, 0.0, 0.02 - i * 0.1), (s * (0.95 - 0.06 * i), -0.08, 0.06 - 0.17 * i), (s * (1.0 - 0.13 * i), -0.2, -0.28 - 0.17 * i)], [0.1, 0.085, 0.03]), shell_, 0.03)
        # The eyes stand on stalks.
        c.add(limb([(s * 0.26, -0.3, 0.76), (s * 0.29, -0.46, 0.94)], [0.09, 0.075]), shell_, 0.05)
        c.add(lump((s * 0.29, -0.48, 0.98), 0.15), shell_, 0.03)
        c.cut(lump((s * 0.29, -0.62, 0.98), 0.115), dark, 0.02)
        c.add(lid((s * 0.29, -0.54, 0.98), 0.145, 26, s * -20), shell_, 0.02)
    m = Mouth(c, [(-0.42, 0.3), (-0.2, 0.215), (0.05, 0.19), (0.28, 0.25), (0.44, 0.38)], [(-0.42, 0.3), (-0.2, 0.105), (0.05, 0.045), (0.28, 0.14), (0.44, 0.38)],
              '#5a1e14', lip='#eec39a', fat=0.034, tongue='#c4513f')
    c.worked(lambda p: 0.006 * rough(p, 12, 3))
    c.mesh(clay(rough_=0.34, coat=0.5), FINE)
    for s in (-1, 1):
        k = Clay(shell_)
        big = 1.24 if s < 0 else 1.015
        x, y, z = s * 1.03, -0.42, 0.52 if s < 0 else 0.4
        k.add(limb([(s * 0.78, -0.12, 0.2), (s * 1.08, -0.25, 0.12), (x, y, z - 0.1)], [0.11, 0.12, 0.12]), shell_, 0.04)
        k.add(lump((x, y, z + 0.1 * big), (0.23 * big, 0.17 * big, 0.25 * big)), shell_, 0.05)
        out, in_ = s * 0.12 * big, -s * 0.1 * big
        k.add(limb([(x + out, y, z + 0.2 * big), (x + out * 1.7, y - 0.03, z + 0.42 * big), (x + out * 0.6, y - 0.04, z + 0.62 * big), (x - out * 0.1, y - 0.04, z + 0.66 * big)], [0.13 * big, 0.12 * big, 0.075 * big, 0.02]), shell_, 0.03)
        k.add(limb([(x + in_, y, z + 0.22 * big), (x + in_ * 1.9, y - 0.03, z + 0.4 * big), (x + in_ * 1.3, y - 0.04, z + 0.56 * big)], [0.095 * big, 0.085 * big, 0.02]), shell_, 0.03)
        k.dye(lump((x + out * 0.2, y, z + 0.66 * big), (0.2 * big, 0.3, 0.16 * big)), '#4a1a10', 0.16, 0.85)
        k.worked(lambda p: 0.006 * rough(p, 12, 3))
        k.mesh(clay(rough_=0.34, coat=0.5), FINE)
        eye((s * 0.29, -0.54, 0.98), 0.128, '#3b8f86', pupil=0.5, wide=0.8)
    # Teeth, one of them of gold.
    for i, x in enumerate((-0.17, 0.03, 0.22)):
        m.tooth(x, 1, 0.105, (0.085, 0.095, 0.08)[i], mat_=gold() if i == 1 else None)
    pirate_hat(1.1, '#3a2a22', '#c9b089', 0.86, 0.5, lean=7, y=0.1, size=0.29)


def parrot():
    """He gives the orders twice."""
    blue, sun, pale, dark = '#157f92', '#f0a21c', '#f3ecdc', '#23242a'
    c = Clay(blue)
    c.add(lump((0, 0.1, 0.66), (0.6, 0.58, 0.58)), blue)
    c.add(lump((0, 0.12, 0.0), (0.55, 0.46, 0.6)), blue, 0.2)
    c.dye(lump((0, -0.4, 0.08), (0.42, 0.5, 0.3)), sun, 0.2)
    # The bare skin round the eyes, with rows of small feathers.
    c.dye(both(lambda s: lump((s * 0.36, -0.36, 0.6), (0.26, 0.34, 0.28))), pale, 0.07)
    c.cut(both(lambda s: lump((s * 0.33, -0.48, 0.74), (0.115, 0.12, 0.115))), dark, 0.03)
    c.add([lid((s * 0.33, -0.43, 0.74), 0.12, 24, s * -22) for s in (-1, 1)], pale, 0.02)
    c.add([lid((s * 0.33, -0.43, 0.74), 0.12, 40, s * -6, up=False) for s in (-1, 1)], pale, 0.02)

    def rows(p, was, out):
        x, y, z = p.T
        near = np.clip((0.5 - np.linalg.norm((p - np.stack([np.sign(x) * 0.4, 0 * x - 0.36, 0 * x + 0.5], 1)) / np.array([0.5, 0.7, 0.5]), axis=1)) / 0.1, 0, 1)
        k = np.clip((np.sin((z + 0.35 * np.abs(x)) * 62) - 0.55) / 0.25, 0, 1) * near * (z < 0.62)
        return was + (lin(dark) - was) * (0.8 * k)[:, None]
    c.dyed(rows)
    barbs = lambda p: 0.013 * np.abs(np.sin(p[:, 2] * 21 + 1.6 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 7))) * np.clip((np.abs(p[:, 0]) - 0.1) / 0.2, 0, 1)
    c.worked(barbs)
    head = c.shape()
    c.mesh(clay(), FINE)
    b = Clay(dark)
    b.add(limb([(0, -0.42, 0.72), (0, -0.78, 0.68), (0, -0.96, 0.44), (0, -0.9, 0.18)], [0.2, 0.2, 0.13, 0.02]), dark, 0.05)
    b.add(lump((0, -0.5, 0.66), (0.24, 0.2, 0.22)), dark, 0.05)
    b.add(limb([(0, -0.46, 0.34), (0, -0.72, 0.28), (0, -0.78, 0.36)], [0.16, 0.12, 0.05]), '#3a3b42', 0.03)
    b.dye(lump((0, -0.62, 0.9), (0.2, 0.3, 0.14)), '#c9bfae', 0.14, 0.9)
    b.cut(both(lambda s: lump((s * 0.1, -0.68, 0.84), 0.026)), k=0.01)
    b.mesh(clay(rough_=0.22, coat=0.8, wash=0.4, edge=0.12), FINE)
    for s in (-1, 1):
        eye((s * 0.33, -0.43, 0.74), 0.118, '#f2c01e', pupil=0.42, wide=0.9)
    pirate_hat(1.06, '#4b2a5a', GOLD, 1.0, 0.5, sign=None, plume='#f0a21c', lined=True)
    on(circle(0.14).difference(circle(0.1)).union(star(5, 0.085, 0.036)), bent(0.62, 0.43), (0, 0, 1.28), gold(), 0.03, 0.03)
    coat('#22303f', '#d8a43c')


def octopus():
    """Eight arms, and every one of them light-fingered."""
    skin, pale, dark = '#d9705f', '#f3c4a8', '#8a3440'
    c = Clay(skin)
    c.add(lump((0, 0.16, 0.92), (0.72, 0.7, 0.66)), skin)
    c.add(lump((0, 0.0, 0.42), (0.52, 0.5, 0.42)), skin, 0.2)
    c.add(both(lambda s: lump((s * 0.36, -0.34, 0.62), (0.21, 0.2, 0.2))), skin, 0.1)
    c.cut(both(lambda s: lump((s * 0.36, -0.54, 0.62), 0.13)), dark, 0.03)
    c.add([lid((s * 0.36, -0.42, 0.62), 0.155, 14, s * -20) for s in (-1, 1)], skin, 0.03)
    c.add([lid((s * 0.36, -0.42, 0.62), 0.155, 40, 0, up=False) for s in (-1, 1)], pale, 0.03)
    # Arms that hang down as a beard, and two that do not.
    arms = [((-0.26, -0.36, 0.3), (-0.52, -0.58, -0.06), (-0.92, -0.5, -0.24), (-1.12, -0.42, 0.06), (-0.95, -0.44, 0.24)),
            ((0.26, -0.36, 0.3), (0.52, -0.58, -0.02), (0.94, -0.5, -0.16), (1.13, -0.42, 0.18), (0.98, -0.44, 0.4), (0.84, -0.46, 0.3)),
            ((-0.16, -0.42, 0.26), (-0.34, -0.66, -0.12), (-0.42, -0.6, -0.55), (-0.7, -0.5, -0.72), (-0.86, -0.46, -0.52)),
            ((0.16, -0.42, 0.26), (0.32, -0.66, -0.12), (0.44, -0.6, -0.5), (0.72, -0.5, -0.66), (0.88, -0.46, -0.46)),
            ((-0.05, -0.44, 0.24), (-0.1, -0.7, -0.16), (0.03, -0.66, -0.55), (-0.1, -0.6, -0.95)),
            ((0.08, -0.44, 0.24), (0.14, -0.72, -0.1), (0.2, -0.66, -0.5), (0.36, -0.58, -0.95))]
    limbs = [limb(line, [0.15 - 0.115 * i / (len(line) - 1) for i in range(len(line))]) for line in arms]
    for one in limbs:
        c.add(one, skin, 0.04)
    c.add(lump((0, 0.05, -0.55), (0.95, 0.4, 0.5)), skin, 0.15)
    r = random.Random(3)
    for _ in range(16):
        a, b, s = r.uniform(-1.2, 1.2), r.uniform(0.15, 1.2), r.uniform(0.045, 0.1)
        c.dye(lump((0.72 * math.sin(a) * math.cos(b), 0.16 - 0.7 * math.cos(a) * math.cos(b), 0.92 + 0.66 * math.sin(b)), s), pale, 0.03, 0.75)
    c.worked(lambda p: 0.006 * rough(p, 10, 5))
    # All of the arms go over the ring.
    _, over = c.mesh(clay(rough_=0.3, coat=0.6), FINE, apart=[grown(one, 0.035) for one in limbs])
    over[OVER_RING] = True
    cups = []
    for line in arms[:4]:
        n = len(line)
        for i in range(1, 7):
            t = 0.35 + 0.6 * i / 7
            from scipy.interpolate import CubicSpline
            x, y, z = CubicSpline(np.linspace(0, 1, n), np.array(line))(t)
            g = 0.15 - 0.115 * t
            cups.append(((x, y - g * 0.85, z), (math.radians(90), 0, 0), g * 0.62))
    for cup in laid(ring(0.8, 0.3, (0, 0, -9), mat('cup', lambda: paint(pale, rough=0.35, coat=0.5))), cups):
        cup[OVER_RING] = True
    for s in (-1, 1):
        eye((s * 0.36, -0.42, 0.62), 0.15, '#e8c24a', pupil=0.5, wide=0.8)
    # An eyeglass on a chain.
    ring(0.185, 0.028, (0.36, -0.6, 0.62), gold(), (90, 0, 10))
    strands([[(0.53, -0.58, 0.55), (0.66, -0.55, 0.28), (0.6, -0.62, 0.02), (0.5, -0.72, -0.08)]], gold(), 0.016)
    pirate_hat(1.32, '#20242c', '#d9d2c2', 0.94, 0.5, lean=-9, y=0.12, size=0.3)


def penguin():
    """A rockhopper. It is no use telling him to calm down."""
    black, white, skin, dark = '#23262d', '#f6f1e8', '#3a3e48', '#14161a'
    before = set(bpy.data.objects)
    # The head looks to one side. It is of one piece with the body, so all that is said
    # of it is turned with it.
    way, down = -20, 0.04
    of = lambda shapes: [swung(s, way, down) for s in shapes]
    c = Clay(black)
    c.add(of([lump((0, 0.08, 0.66), (0.63, 0.58, 0.57))]), black)
    c.add(of(both(lambda s: lump((s * 0.28, -0.22, 0.5), (0.28, 0.27, 0.25)))), black, 0.12)
    c.add(lump((0, 0.12, 0.0), (0.58, 0.48, 0.6)), black, 0.25)
    c.cut(of(both(lambda s: lump((s * 0.285, -0.53, 0.71), 0.1))), dark, 0.03)
    c.add(of(both(lambda s: lid((s * 0.285, -0.42, 0.71), 0.134, 20, s * -20))), skin, 0.02, 0.01)
    c.add(of(both(lambda s: lid((s * 0.285, -0.42, 0.71), 0.134, 44, s * -8, up=False))), skin, 0.02, 0.01)
    # He needs no coat: he was born with one.
    c.add(lump((0, 0.12, -0.82), (0.86, 0.56, 0.95)), black, 0.3)
    c.add(both(lambda s: limb([(s * 0.6, 0.06, -0.28), (s * 0.92, 0.0, -0.6), (s * 1.07, -0.04, -1.1)], [0.2, 0.17, 0.12])), black, 0.08)
    c.dye(lump((0, -0.55, -0.98), (0.6, 0.62, 0.92)), white, 0.03)
    c.worked(lambda p: 0.004 * rough(p * np.array([1, 1, 0.4]), 14, 2))
    for s in (-1, 1):
        eye((s * 0.285, -0.42, 0.71), 0.128, '#d5301c', pupil=0.45, wide=0.8, look=(12, 0))
    # The two halves of the bill, with a line between them. The upper one comes to a
    # point that is bent down over the lower one.
    b = Clay('#e8641c')
    b.add(lump((0, -0.42, 0.39), (0.181, 0.437, 0.128), (7, 0, 0)), '#c4481a', 0.015, 0.01)
    b.add(lump((0, -0.44, 0.51), (0.215, 0.52, 0.16), (9, 0, 0)), '#e8641c', 0.012, 0.01)
    b.add(limb([(0, -0.726, 0.47), (0, -0.95, 0.39), (0, -0.986, 0.27)], [0.136, 0.08, 0.016]), '#e8641c', 0.06)
    b.cut(also(strip((0, -0.44, 0.411), (0, -0.139, 0.99), 0.02), side((0, -0.898, 0), (0, -1, 0))), '#5a1f0c', 0.01)
    b.cut(both(lambda s: lump((s * 0.09, -0.648, 0.625), (0.022, 0.055, 0.02), (0, s * 30, 0))), '#5a1f0c', 0.012)
    b.mesh(clay(rough_=0.25, coat=0.7, wash=0.4), FINE)
    # The plumes over his eyes go on well beyond the head. There are few feathers in
    # them, and large ones, to be told at the size of a phone.
    for s in (-1, 1):
        f = Clay('#ffe046')
        for i, (out, up) in enumerate(((1.01, 0.62), (1.22, 0.78), (1.34, 1.0), (1.255, 1.22), (1.035, 1.39))):
            k = i / 4
            f.add(limb([(s * 0.1, -0.545, 0.815 + 0.03 * k), (s * 0.3, -0.44, 0.885 + 0.045 * k), (s * 0.56, -0.22, 0.915 + 0.09 * k),
                        (s * (0.6 + out) / 2, -0.14, 0.93 + 0.09 * k + (up - 0.95) * 0.35), (s * out, -0.08, up)], [0.03, 0.075, 0.075, 0.0555, 0.027]), None, 0.016)
        plume = f.mesh(clay(rough_=0.55, coat=0.1), FINE)
        plume[OVER_RING] = plume[LINED] = True
    scarf(lump((0, 0.08, 0.66), (0.645, 0.6, 0.59)), '#b8322c', '#f6ead2', z=0.955, lean=2, knot=1)
    group([o for o in bpy.data.objects if o not in before], (0, 0, -down), (0, 0, way))
    c.mesh(clay(rough_=0.52, coat=0.1), FINE)


def bones():
    """The oldest of them. He has been captain since before there was a sea."""
    bone, dark = '#e9dcc0', '#1c1512'
    c = Clay(bone)
    c.add(lump((0, 0.12, 0.84), (0.6, 0.62, 0.54)), bone)
    c.add(lump((0, -0.18, 0.46), (0.36, 0.34, 0.26)), bone, 0.12)
    c.add(both(lambda s: limb([(s * 0.52, -0.02, 0.6), (s * 0.44, -0.34, 0.52), (s * 0.24, -0.46, 0.46)], [0.07, 0.1, 0.07])), bone, 0.06)
    c.add(limb([(-0.42, -0.4, 0.86), (0, -0.5, 0.84), (0.42, -0.4, 0.86)], [0.08, 0.07, 0.08]), bone, 0.08)
    c.cut(both(lambda s: lump((s * 0.23, -0.52, 0.68), (0.165, 0.26, 0.15), (0, s * 14, 0))), dark, 0.05)
    c.cut(both(lambda s: lump((s * 0.05, -0.56, 0.47), (0.045, 0.16, 0.085), (0, s * -16, 0))), dark, 0.03)
    # The jaw, a little open.
    c.add(limb([(-0.44, -0.0, 0.42), (-0.38, -0.12, 0.1), (-0.2, -0.36, -0.02), (0, -0.42, -0.04), (0.2, -0.36, -0.02), (0.38, -0.12, 0.1), (0.44, -0.0, 0.42)], [0.06, 0.08, 0.1, 0.11, 0.1, 0.08, 0.06]), bone, 0.05)
    c.cut(limb([(-0.4, -0.42, 0.2), (0, -0.6, 0.17), (0.4, -0.42, 0.2)], [0.05, 0.075, 0.05]), dark, 0.03)
    # What the teeth stand in, above and below.
    for z, r in ((0.335, 0.058), (0.02, 0.062)):
        c.add(limb([(x, -0.477 + 1.1 * x * x, z) for x in np.linspace(-0.27, 0.27, 9)], r), bone, 0.04)
    c.cut(limb([(0.22, -0.44, 1.12), (0.3, -0.46, 0.98), (0.27, -0.48, 0.92)], [0.01, 0.014, 0.008]), dark, 0.02)
    c.add(bar((0, 0.1, -0.7), (0, 0.1, 0.3), 0.15), bone, 0.05)
    c.add(block((0, -0.12, 0.24), (0.7, 0.3, 0.4), 0.1), dark, 0.02, 0.01)
    c.worked(lambda p: 0.006 * rough(p, 9, 7))

    def aged(p, was, out):
        k = np.clip(rough(p, 5, 8) * 0.5 + 0.2, 0, 1)[:, None] * (was.mean(1) > 0.2)[:, None]
        return was * (1 - 0.32 * k * np.array([0.5, 0.8, 1.2]))
    c.dyed(aged)
    head = c.shape()
    c.mesh(clay(rough_=0.55, coat=0.1, wash=0.7), FINE)
    tooth = mat('old tooth', lambda: paint('#f3e6c6', rough=0.35, coat=0.4))
    for i, x in enumerate((-0.235, -0.14, -0.047, 0.047, 0.14, 0.235)):
        y = -0.5 + 1.1 * x * x
        box((0.084, 0.07, 0.13), (x, y + 0.02, 0.265), gold() if i == 1 else tooth, 0.02, turn=(0, 0, math.degrees(1.6 * x)))
        if i != 4:
            box((0.08, 0.07, 0.12), (x, y + 0.02, 0.1), tooth, 0.02, turn=(0, 0, math.degrees(1.6 * x)))
    for s in (-1, 1):
        ball(0.055, (s * 0.23, -0.36, 0.68), glow('#8ff2dc', 5.0))
    scarf(head, '#a82c2c', '#efe0bd', z=1.02, lean=6, knot=1, dots=False, wind=True)
    pirate_hat(1.14, '#2b2320', '#8d7448', 1.05, 0.56, lean=-5, skull_='#cdbf9c')
    coat('#4a4038', '#6d2b26', shirt='#cfc3a5')


def walrus():
    """An admiral once, or so he says."""
    skin, pale, dark = '#8a6a58', '#d8bda2', '#4b352c'
    c = Clay(skin)
    c.add(lump((0, 0.1, 0.64), (0.66, 0.6, 0.6)), skin)
    c.add(lump((0, 0.1, -0.05), (0.78, 0.56, 0.6)), skin, 0.2)
    c.add(both(lambda s: lump((s * 0.24, -0.46, 0.44), (0.3, 0.25, 0.22), (0, s * 14, 0))), pale, 0.05, 0.1)
    c.add(lump((0, -0.4, 0.2), (0.22, 0.2, 0.14)), skin, 0.06)
    c.cut(both(lambda s: lump((s * 0.27, -0.49, 0.82), 0.1)), dark, 0.03)
    c.add([lid((s * 0.27, -0.44, 0.82), 0.115, 10, s * 14) for s in (-1, 1)], skin, 0.03)
    c.add([lid((s * 0.27, -0.44, 0.82), 0.115, 30, s * -8, up=False) for s in (-1, 1)], skin, 0.03)
    c.add(both(lambda s: limb([(s * 0.12, -0.52, 0.98), (s * 0.3, -0.52, 1.03), (s * 0.46, -0.4, 0.96)], [0.05, 0.07, 0.04])), '#e6ded0', 0.03, 0.02)
    folds = lambda p: 0.014 * np.abs(np.sin(p[:, 2] * 19 + 1.5 * rough(p, 2, 4))) * np.clip((0.35 - p[:, 2]) / 0.2, 0, 1) + 0.006 * rough(p, 9, 2)
    c.worked(folds)
    head = c.shape()
    c.mesh(clay(rough_=0.4, coat=0.35), FINE)
    n = Clay(dark)
    n.add(lump((0, -0.7, 0.6), (0.14, 0.09, 0.085)))
    n.mesh(clay(rough_=0.2, coat=0.8, wash=0.3, edge=0.1), FINE)
    t = Clay('#f5ead0')
    t.add(both(lambda s: limb([(s * 0.2, -0.58, 0.3), (s * 0.265, -0.745, -0.07), (s * 0.265, -0.79, -0.36), (s * 0.21, -0.79, -0.61)], [0.092, 0.084, 0.062, 0.02])), None, 0.01)
    t.mesh(clay(rough_=0.25, coat=0.6), FINE)[OVER_RING] = True
    # The moustache is his pride.
    r = random.Random(5)
    hairs = []
    for s in (-1, 1):
        for _ in range(150):
            u, v = r.uniform(0.05, 0.42), r.uniform(-0.14, 0.14)
            x, y, z = s * u, -0.69 + 0.55 * (u - 0.2) ** 2 * 3, 0.42 + v
            out = r.uniform(0.7, 1.15)
            hairs.append([(x, y, z), (x + s * 0.13 * out, y - 0.08, z - 0.13 * out), (x + s * (0.24 + 0.3 * u) * out, y - 0.03, z - 0.34 * out)])
    strands(hairs, mat('white hair', lambda: paint('#efe6d6', rough=0.6, coat=0)), 0.014)
    for s in (-1, 1):
        eye((s * 0.27, -0.44, 0.82), 0.108, '#4d3320', pupil=0.6, wide=0.82)
    pirate_hat(1.12, '#1f2c4d', GOLD, 1.1, 0.56, sign=None)
    on(circle(0.17).difference(circle(0.125)).union(anchor_(0.12)), bent(0.62, 0.36), (0, 0, 1.36), gold(), 0.03, 0.03)
    coat('#1f2c4d', '#e8dfca', epaulettes=True, wide=1.05)


def anchor_(k):
    """Upright, about two of [k] high, round the origin."""
    arms = circle(0.62 * k, 0, -0.12 * k).difference(circle(0.42 * k, 0, -0.12 * k)).intersection(rect(-1, -1, 1, -0.2 * k))
    return unary_union([rect(-0.075 * k, -0.7 * k, 0.075 * k, 0.4 * k), rect(-0.34 * k, 0.17 * k, 0.34 * k, 0.32 * k),
                        circle(0.2 * k, 0, 0.52 * k).difference(circle(0.085 * k, 0, 0.52 * k)), arms])


def shark():
    """The crew does whatever he says."""
    skin, pale, dark = '#5f7486', '#eef0ea', '#2a3540'
    c = Clay(skin)
    c.add(lump((0, 0.12, 0.62), (0.68, 0.7, 0.56)), skin)
    c.add(lump((0, 0.14, 0.0), (0.72, 0.52, 0.66)), skin, 0.2)
    c.add(limb([(0, -0.1, 0.72), (0, -0.62, 0.78), (0, -0.9, 0.74)], [0.5, 0.33, 0.14]), skin, 0.1)
    under = lambda p, was, out: was + (lin(pale) - was) * (np.clip((0.5 - 0.22 * p[:, 1] - p[:, 2] - 0.25 * np.abs(p[:, 0]) - 0.05) / 0.06, 0, 1) * (p[:, 1] < 0.1))[:, None]
    c.dyed(under)
    # A mouth full of teeth.
    c.add(limb([(-0.42, -0.24, 0.12), (0, -0.48, 0.02), (0.42, -0.24, 0.12)], [0.16, 0.2, 0.16]), pale, 0.08)
    jaws = Mouth(c, [(-0.52, 0.43), (-0.28, 0.375), (0, 0.355), (0.28, 0.375), (0.52, 0.43)], [(-0.52, 0.43), (-0.32, 0.17), (0, 0.075), (0.32, 0.17), (0.52, 0.43)],
                 '#6b1f2a', deep=0.26, lip='#c9ccc8', fat=0.026, tongue='#c0505a')
    # The fin that is always seen first.
    fin = [tuple(p) for p in smoothed([(-0.42, 0), (-0.3, 0.3), (-0.04, 0.6), (0.2, 0.68), (0.13, 0.36), (0.22, 0)], 2)]
    m = sheet_(fin, 0.12, None, (0, 0.05, 1.06), (0, 0, 32), 0.05)
    c.add(m, skin, 0.08)
    c.cut(both(lambda s: lump((s * 0.42, -0.42, 0.78), 0.1)), dark, 0.03)
    c.add([lid((s * 0.4, -0.38, 0.78), 0.115, 12, s * -28) for s in (-1, 1)], skin, 0.03)
    for s in (-1, 1):
        for i in range(3):
            c.cut(limb([(s * (0.66 - 0.0 * i), -0.02 + 0.13 * i, 0.55), (s * (0.71 - 0.0 * i), 0.0 + 0.13 * i, 0.3)], [0.014, 0.014]), dark, 0.02)
        c.cut(lump((s * 0.13, -0.98, 0.72), 0.026), dark, 0.02)
    c.cut(limb([(-0.52, -0.42, 0.62), (-0.36, -0.56, 0.98)], [0.012, 0.012]), '#d8a9a0', 0.02)
    c.worked(lambda p: 0.004 * rough(p, 18, 5))
    head = c.shape()
    c.mesh(clay(rough_=0.36, coat=0.4), FINE)
    t = Clay('#fbf6e6')
    golden = None
    for up, n, span in ((1, 10, 0.43), (-1, 9, 0.36)):
        for i in range(n):
            x = span * (2 * i / (n - 1) - 1)
            k = 1 - 0.5 * (x / 0.5) ** 2
            e, y = float(jaws.edge[up](x)), float(jaws.front[up](x))
            lean = up * float(jaws.edge[up](x, 1)) * 0.5
            long = (0.15 if up > 0 else 0.115) * k
            a, b = (x + lean * 0.05, y + 0.06, e + up * 0.05), (x + lean * long, y + 0.035, e - up * long)
            one = spike(a, b, 0.05 * (0.6 + 0.4 * k), 0.006)
            if up > 0 and i == 3:
                golden = Clay('#e0a02c')
                golden.add(one)
                continue
            t.add(one, None, 0.004)
    t.mesh(clay(rough_=0.2, coat=0.8, wash=0.4), FINE * 0.8)
    golden.mesh(gold(), FINE * 0.8)
    for s in (-1, 1):
        eye((s * 0.4, -0.38, 0.78), 0.11, '#d9d3c0', pupil=0.45, wide=0.8, look=(s * 14, 0))
    k = Clay('#b9862c')
    for q, w, d in ((-0.2, 0.62, 0.5), (-0.32, 0.6, 0.56), (-0.43, 0.54, 0.58)):
        k.add(limb([(-w, 0.05, q + 0.12), (-w * 0.62, -d * 0.9, q + 0.02), (0, -d - 0.1, q - 0.05), (w * 0.62, -d * 0.9, q + 0.02), (w, 0.05, q + 0.12)], [0.08, 0.1, 0.11, 0.1, 0.08]), None, 0.03)
    k.add(lump((0.34, -0.62, -0.34), (0.13, 0.11, 0.12)), None, 0.03)
    k.add(limb([(0.34, -0.62, -0.36), (0.46, -0.66, -0.56), (0.42, -0.66, -0.86)], [0.05, 0.1, 0.12]), None, 0.03)
    k.mesh(cloth(), FINE)
    coat('#2d2a33', '#4b4754', shirt='#e8e2d2')


def turtle():
    """Slow, but nobody knows the way as he does."""
    skin, pale, dark, shell_ = '#7f8f4a', '#d3cf94', '#454f28', '#6e4a28'
    c = Clay(skin)
    c.add(lump((0, 0.0, 0.7), (0.54, 0.6, 0.48)), skin)
    c.add(limb([(0, 0.25, -0.3), (0, 0.22, 0.2), (0, 0.1, 0.6)], [0.4, 0.34, 0.36]), skin, 0.15)
    c.add(lump((0, -0.42, 0.56), (0.36, 0.3, 0.27)), pale, 0.1, 0.14)
    c.add(lump((0, -0.64, 0.6), (0.14, 0.12, 0.13)), pale, 0.07)
    c.cut(limb([(-0.42, -0.36, 0.5), (-0.22, -0.63, 0.42), (0, -0.74, 0.45), (0.22, -0.63, 0.42), (0.42, -0.36, 0.5)], [0.014, 0.018, 0.02, 0.018, 0.014]), dark, 0.03)
    c.cut(both(lambda s: lump((s * 0.045, -0.77, 0.63), 0.02)), dark, 0.02)
    c.cut(both(lambda s: lump((s * 0.27, -0.46, 0.84), 0.12)), dark, 0.03)
    c.add([lid((s * 0.27, -0.4, 0.84), 0.135, 8, s * 14) for s in (-1, 1)], skin, 0.03)
    c.add([lid((s * 0.27, -0.4, 0.84), 0.135, 34, 0, up=False) for s in (-1, 1)], pale, 0.03)
    c.add(both(lambda s: limb([(s * 0.5, 0.0, -0.5), (s * 0.86, -0.22, -0.62), (s * 1.02, -0.3, -0.95)], [0.24, 0.2, 0.16])), skin, 0.1)

    def scales(p, was, out):
        q = p * 9.0
        cell = np.floor(q)
        best = np.full(len(p), 9.0)
        second = best.copy()
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                for k in (-1, 0, 1):
                    s = cell + (i, j, k)
                    h = np.modf(np.sin(s @ np.array([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]])) * 43758.5)[0]
                    d = np.linalg.norm(s + 0.5 + 0.42 * h - q, axis=1)
                    second = np.where(d < best, best, np.minimum(second, d))
                    best = np.minimum(best, d)
        k = np.clip((0.13 - (second - best)) / 0.08, 0, 1) * np.clip((np.abs(p[:, 0]) + p[:, 1] * 0.4 + 0.12) / 0.15, 0, 1)
        return was + (lin(dark) - was) * (0.62 * k)[:, None]
    c.dyed(scales)
    c.worked(lambda p: 0.012 * np.abs(np.sin(p[:, 2] * 24)) * np.clip((0.28 - p[:, 2]) / 0.1, 0, 1))
    head = c.shape()
    c.mesh(clay(rough_=0.4, coat=0.3), FINE)
    # The shell behind it, with its plates.
    h = Clay(shell_)
    h.add(lump((0, 0.42, -0.18), (1.08, 0.5, 0.86)), shell_)
    h.cut(lump((0, -0.2, 0.1), (0.62, 0.6, 0.5)), '#2f2014', 0.05)
    for a in range(-80, 261, 34):
        x, z = math.cos(math.radians(a)), math.sin(math.radians(a))
        h.add(lump((x * 0.99, 0.28, -0.18 + z * 0.78), (0.2, 0.14, 0.19)), '#a87a3e', 0.03, 0.03)
    h.mesh(clay(rough_=0.35, coat=0.5), FINE)
    lens_ = mat('lens', lambda: nodes('lens', Base_Color=(1, 1, 1, 1), Roughness=0.02, Transmission_Weight=1.0, IOR=1.02, Alpha=0.35)[0])
    for s in (-1, 1):
        eye((s * 0.27, -0.4, 0.84), 0.128, '#5d4a1c', pupil=0.5, wide=0.76, look=(0, -8))
        ring(0.19, 0.026, (s * 0.27, -0.64, 0.8), gold(), (90, 0, s * 12))
        strands([[(s * 0.455, -0.6, 0.82), (s * 0.6, -0.2, 0.88)]], gold(), 0.018)
    strands([[(-0.09, -0.675, 0.83), (0, -0.69, 0.87), (0.09, -0.675, 0.83)]], gold(), 0.02)
    pirate_hat(1.05, '#6b4a2c', '#d8bf86', 0.98, 0.5, sign=None, plume='#f3ead6', quill='#b99f6a', lined=True, lean=4)
    n = Clay('#8b3f2c')
    for q, w in ((-0.14, 0.46), (-0.26, 0.5)):
        n.add(limb([(-w, 0.0, q + 0.1), (-w * 0.6, -0.4, q), (0, -0.52, q - 0.05), (w * 0.6, -0.4, q), (w, 0.0, q + 0.1)], [0.07, 0.09, 0.1, 0.09, 0.07]), None, 0.03)
    n.add(lump((0.0, -0.6, -0.26), (0.12, 0.1, 0.11)), None, 0.03)
    n.add([limb([(0.0, -0.6, -0.28), (s * 0.14, -0.62, -0.5), (s * 0.16, -0.6, -0.78)], [0.05, 0.1, 0.12]) for s in (-1, 1)], None, 0.03)
    n.mesh(cloth(), FINE)


def rat():
    """The first to leave, and the first to know when to."""
    fur, pale, dark = '#7c6a5c', '#d9b8a4', '#3b2e29'
    c = Clay(fur)
    c.add(lump((0, 0.12, 0.68), (0.56, 0.56, 0.5)), fur)
    c.add(lump((0, 0.16, 0.0), (0.44, 0.42, 0.56)), fur, 0.2)
    c.add(limb([(0, -0.1, 0.6), (0, -0.5, 0.5), (0, -0.82, 0.42)], [0.42, 0.25, 0.12]), fur, 0.1)
    c.add(both(lambda s: lump((s * 0.3, -0.24, 0.46), (0.26, 0.26, 0.22))), fur, 0.1)
    c.add(both(lambda s: lump((s * 0.1, -0.74, 0.38), (0.12, 0.13, 0.1))), '#b8a392', 0.04, 0.08)
    c.add(lump((0, -0.6, 0.24), (0.13, 0.15, 0.08)), '#b8a392', 0.04, 0.08)
    c.cut(lump((0, -0.75, 0.292), (0.105, 0.14, 0.036)), '#3a1a1a', 0.015)
    c.add(lump((0, -0.93, 0.46), (0.065, 0.055, 0.055)), '#e08f8b', 0.02, 0.015)
    for s in (-1, 1):
        at, turn = (s * 0.52, 0.12, 1.12), (0, s * 24, s * -16)
        c.add(lump(at, (0.33, 0.07, 0.36), turn), fur, 0.05)
        c.cut(lump((at[0], at[1] - 0.1, at[2]), (0.26, 0.07, 0.29), turn), pale, 0.03)
    c.cut(lump((0.82, 0.1, 1.3), 0.075), k=0.015)
    c.cut(both(lambda s: lump((s * 0.24, -0.46, 0.76), 0.1)), dark, 0.03)
    c.add([lid((s * 0.24, -0.41, 0.76), 0.115, 26, s * -24) for s in (-1, 1)], fur, 0.02)
    c.add([lid((s * 0.24, -0.41, 0.76), 0.115, 34, s * -10, up=False) for s in (-1, 1)], fur, 0.02)
    c.worked(lambda p: 0.013 * np.abs(rough(p * np.array([1, 0.5, 0.5]), 15, 9)) * np.clip((0.05 + p[:, 1] + 0.5) / 0.3, 0.2, 1) * (np.abs(p[:, 2] - 0.75) < 0.62))
    head = c.shape()
    c.mesh(clay(), FINE)
    for s in (-1, 1):
        eye((s * 0.24, -0.41, 0.76), 0.112, '#e3a72e', pupil=0.5, wide=0.9)
        box((0.066, 0.04, 0.19), (s * 0.036, -0.792, 0.245), gold() if s > 0 else mat('tooth', lambda: paint('#f8ecc8', rough=0.3, coat=0.6)), 0.014, turn=(8, 0, 0))
    white = mat('whisker', lambda: paint('#efe6da', rough=0.4, coat=0.2))
    strands([[(s * 0.14, -0.78, 0.4 - 0.03 * i), (s * 0.44, -0.84, 0.44 - 0.1 * i), (s * 0.78, -0.7, 0.46 - 0.18 * i)] for s in (-1, 1) for i in range(3)], white, 0.01)
    scarf(lump((0, 0.12, 0.68), (0.585, 0.585, 0.53)), '#c99a2b', '#7a3b16', z=0.98, lean=-16, knot=1)
    earring((-0.82, 0.0, 0.95), 0.1)
    coat('#3f5a4c', '#c9b48a', shirt='#e6dcc4')


def peaked_cap(z=1.0, crown='#f2ede0', band_='#1c2540', y=0.06):
    """White, with a peak and an anchor on its band."""
    c = Clay(band_)
    c.add(also(lump((0, y, z + 0.02), (0.6, 0.6, 0.62)), side((0, 0, z - 0.06), (0, 0, -1)), side((0, 0, z + 0.16), (0, 0, 1)), k=0.02), band_, 0.02)
    c.add(also(lump((0, y, z + 0.3), (0.78, 0.76, 0.21), (-6, 0, 0)), side((0, 0, z + 0.14), (0, 0, -1)), k=0.03), crown, 0.03, 0.01)
    c.cut(limb([(0.77 * math.cos(a), y + 0.75 * math.sin(a), z + 0.3 + 0.08 * -math.sin(a)) for a in np.linspace(0, TAU, 25)], 0.012), '#b9b19c', 0.02)
    made = [c.mesh(cloth(), FINE)]
    p = Clay('#15151a')
    p.add(also(shell(lump((0, y - 0.02, z + 0.24), (0.66, 0.86, 0.36), (12, 0, 0)), -0.018, 0.018), side((0, -0.42, 0), (0, 1, 0)), side((0, 0, z + 0.04), (0, 0.25, 1)), k=0.01), None, 0.01)
    made.append(p.mesh(clay(rough_=0.16, coat=1.0, wash=0.3, edge=0.1), FINE))
    round_ = lambda x, q: -(math.sqrt(max(0.0, 0.62 ** 2 - x * x))) + y
    made += on(anchor_(0.11).union(circle(0.155).difference(circle(0.128))), round_, (0, 0, z + 0.08), gold(), 0.02, 0.03)
    cord = [(0.6 * math.sin(a), y - 0.605 * math.cos(a), z - 0.03) for a in np.linspace(-1.5, 1.5, 24)]
    made.append(strands([cord], gold(), 0.022))
    return made


def puffin():
    """He has seen worse weather than this."""
    black, white, dark = '#23262d', '#f4efe6', '#14161a'
    before = set(bpy.data.objects)
    c = Clay(black)
    c.add(lump((0, 0.08, 0.66), (0.56, 0.56, 0.56)), black)
    c.add(lump((0, 0.12, 0.0), (0.46, 0.44, 0.6)), black, 0.2)
    c.dye(both(lambda s: lump((s * 0.36, -0.2, 0.66), (0.34, 0.4, 0.34))), white, 0.05)
    c.cut(both(lambda s: lump((s * 0.36, -0.44, 0.76), 0.1)), dark, 0.03)
    c.add([lid((s * 0.36, -0.36, 0.76), 0.118, 22, s * -20) for s in (-1, 1)], '#d96a2a', 0.02, 0.01)
    c.add([lid((s * 0.36, -0.36, 0.76), 0.118, 40, s * -8, up=False) for s in (-1, 1)], '#d96a2a', 0.02, 0.01)
    c.worked(lambda p: 0.007 * rough(p * np.array([1, 1, 0.4]), 14, 2))
    c.mesh(clay(), FINE)
    # The beak, as high as it is long, in stripes.
    b = Clay('#e2622a')
    b.add(also(lump((0, -0.5, 0.52), (0.17, 0.62, 0.38), (8, 0, 0)), side((0, -0.34, 0), (0, 1, 0)), k=0.05), '#e2622a')
    b.cut([limb([(s * 0.17, -0.34, 0.44), (s * 0.13, -0.8, 0.4), (s * 0.03, -1.12, 0.33)], [0.014, 0.014, 0.012]) for s in (-1, 1)], '#5a1f14', 0.02)

    def stripes(p, was, out):
        y = p[:, 1] - 0.5 * (p[:, 2] - 0.5) ** 2
        k = lambda a, b_: (np.clip((y - a) / 0.012, 0, 1) * np.clip((b_ - y) / 0.012, 0, 1))[:, None]
        was = was + (lin('#35506b') - was) * k(-0.62, -0.4)
        was = was + (lin('#f4d9a0') - was) * np.maximum(k(-0.69, -0.62), k(-0.41, -0.3))
        return was + (lin('#f6c36a') - was) * k(-0.88, -0.83)
    b.dyed(stripes)
    b.mesh(clay(rough_=0.25, coat=0.7, wash=0.4), FINE)
    c2 = Clay('#f0a02c')
    c2.add(both(lambda s: lump((s * 0.17, -0.42, 0.38), (0.07, 0.07, 0.08))))
    c2.mesh(clay(), FINE)
    for s in (-1, 1):
        eye((s * 0.36, -0.36, 0.76), 0.112, '#6f8f94', pupil=0.5, wide=0.74, look=(s * 16, 0))
    peaked_cap()
    group([o for o in bpy.data.objects if o not in before], (0, 0, 0), (0, 0, -38))
    coat('#36506a', '#c9b48a', shirt='#f1e8d6')


CAPTAINS = {'dog': dog, 'cat': cat, 'crab': crab, 'parrot': parrot, 'octopus': octopus, 'penguin': penguin,
            'bones': bones, 'walrus': walrus, 'shark': shark, 'turtle': turtle, 'rat': rat, 'puffin': puffin}


def lit():
    """From the upper left, as everything on the table, with some light from behind."""
    world('#c9dcf5', '#5b4636', 0.55)
    area((-3.6, -5.2, 5.0), (0, -0.2, 0.6), 2.2, 460, '#fff1da')
    area((4.4, -3.6, 1.4), (0, 0, 0.4), 3.5, 110, '#cfe3ff')
    area((3.0, 3.4, 3.4), (0, 0, 0.8), 1.6, 330, '#fff6e6')


def seen():
    camera((0, -9.0, MIDDLE + 1.05), (0, 0, MIDDLE), ortho=ACROSS * 1.2, up='Y')
