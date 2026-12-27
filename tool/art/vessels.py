"""What the barrels of Plunder and the baskets of Bazaar have in common: they have
the shapes of the resources, stand on the table and on one another, and are drawn by
the game as if they were painted on something flat.

A token is 2 units across, and a vessel stands on z = 0.
"""
import re

import leds
from pour import hull, pour
from stuff import *

KINDS = ['white', 'blue', 'green', 'red', 'black', 'wild']

# How much larger each shape is than it is on a flat token. All of them have about
# as much room for what is in them as can be had without their getting into each
# other's way.
SIZE = {'white': 1.16, 'blue': 1.12, 'green': 1.14, 'red': 1.16, 'black': 1.13}


def tokens_of(seen, lids=1):
    """What the pictures of the tokens are called. There is one of each kind for every
    direction it is [seen] from, and one of the wild one for each of so many [lids] as
    well: "blue", "blue-1", "wild-1-lid3". The game knows them by the same names
    (`_tokenOf` in lib/ui/looks/vessels.dart)."""
    return [kind + (f'-{i}' if i else '') + (f'-lid{k}' if k else '')
            for kind in KINDS for i in range(len(seen[kind])) for k in range(lids if kind == 'wild' else 1)]


def named(token):
    """Which kind that is, the number of the direction and that of the lid."""
    kind, view, lid = re.fullmatch(r'([a-z]+)(?:-(\d))?(?:-lid(\d))?', token).groups()
    return kind, int(view or 0), int(lid or 0)


# ---- outlines

class Outline:
    """The outline of a vessel at its widest. It can be drawn in, and what is
    at some place along it stays at that place then."""

    def __init__(self, points, most=9.0):
        """Drawn in by more than [most] it is made smaller instead, as round
        corners cannot be drawn in by more than they are round."""
        self.most = most
        p = np.array(points, np.float64)
        x, y = p.T
        if np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y) < 0:
            p = p[::-1]
        e = np.roll(p, -1, 0) - p
        self.long = np.linalg.norm(e, axis=1)
        out = np.stack([e[:, 1], -e[:, 0]], 1) / self.long[:, None]
        m = np.roll(out, 1, 0) + out
        self.p, self.m = p, m / np.sum(m * out, 1)[:, None]
        self.s = np.concatenate([[0], np.cumsum(self.long)])
        self.total = self.s[-1]

    def at(self, s, d=0.0):
        """The points [s] along the outline, drawn in by [d]."""
        s = np.asarray(s, np.float64) % self.total
        i = np.clip(np.searchsorted(self.s, s, 'right') - 1, 0, len(self.p) - 1)
        t = ((s - self.s[i]) / self.long[i])[..., None]
        d = np.asarray(d, np.float64)[..., None] * np.ones_like(t)
        more, d = np.maximum(d - self.most, 0), np.minimum(d, self.most)
        j = (i + 1) % len(self.p)
        a, b = self.p[i] - d * self.m[i], self.p[j] - d * self.m[j]
        return (a + (b - a) * t) * (1 - more / 0.82)

    def out(self, s):
        """Which way is out there."""
        a, b = self.at(np.asarray(s) - 0.02), self.at(np.asarray(s) + 0.02)
        w = b - a
        w /= np.linalg.norm(w, axis=-1, keepdims=True)
        return np.stack([w[..., 1], -w[..., 0]], -1)

    def area(self, d=0.0):
        return Polygon(self.p).buffer(-d, join_style=2, mitre_limit=2.0) if d else Polygon(self.p)

    def corners(self, least=20):
        """Where along it there is a corner to be seen."""
        e = np.roll(self.p, -1, 0) - self.p
        a = np.degrees(np.arctan2(e[:, 1], e[:, 0]))
        turn = np.abs((a - np.roll(a, 1) + 180) % 360 - 180)
        return self.s[:-1][turn > least]


def rounded(points, r, fine=5):
    """With every corner made round, [r] at most."""
    p = np.array(points, np.float64)
    out = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        u, v = (a - b) / np.linalg.norm(a - b), (c - b) / np.linalg.norm(c - b)
        half = math.acos(np.clip(u @ v, -1, 1)) / 2
        cut = min(r / math.tan(half), 0.42 * np.linalg.norm(a - b), 0.42 * np.linalg.norm(c - b))
        q = cut * math.tan(half)
        m = b + (u + v) / np.linalg.norm(u + v) * (q / math.sin(half))
        s, e = b + u * cut - m, b + v * cut - m
        w = math.atan2(s[0] * e[1] - s[1] * e[0], s @ e)
        for k in range(fine + 1):
            f = w * k / fine
            out.append((m[0] + s[0] * math.cos(f) - s[1] * math.sin(f), m[1] + s[0] * math.sin(f) + s[1] * math.cos(f)))
    return out


def outline_of(kind, soft=0.0):
    """The shape of a resource, as it is on the tokens of every other look, or a
    round one for the wild token. Corners that are [soft] are round."""
    if kind == 'wild':
        return Outline([(math.cos(a), math.sin(a)) for a in np.arange(96) / 96 * TAU])
    if kind == 'white':
        # Rounder at its corners than a flat one, or little would go in there.
        r, far = 0.3, 0.69
        pts = [(far * math.cos(math.radians(c)) + r * math.cos(math.radians(c + a)), far * math.sin(math.radians(c)) + r * math.sin(math.radians(c + a)))
               for c in (90, 210, 330) for a in np.linspace(-60, 60, 15)]
    else:
        pts = leds.outline(kind)
        if kind != 'blue' and soft:
            pts = rounded(pts, soft)
    a, k = -math.radians(leds.TILT[kind]), SIZE[kind]
    pts = [(k * (x * math.cos(a) - y * math.sin(a)), k * (x * math.sin(a) + y * math.cos(a))) for x, y in pts]
    return Outline(pts, 0.09 if soft and kind not in ('blue', 'white') else 9.0)


# ---- walls

def walls(line, count, section, mat, gap=0.03, seed=1, uneven=0.012, spread=(0.8, 1.14)):
    """Boards side by side all round, each with the same [section]: a closed line
    of (how far in, how high)."""
    r = random.Random(seed)
    verts, faces, tones = [], [], []
    sec = np.array(section, np.float64)
    n = len(sec)
    bends = line.corners()
    for k in range(count):
        a, b = k / count * line.total + gap / 2, (k + 1) / count * line.total - gap / 2
        inner = [c + m * line.total for c in bends for m in (-1, 0, 1) if a + 0.02 < c + m * line.total < b - 0.02]
        s = np.array(sorted(set(np.linspace(a, b, 6).tolist() + inner)))
        high, tone, base = r.uniform(-uneven, uneven), r.uniform(*spread), len(verts)
        warm = r.uniform(-0.05, 0.05)
        for q in s:
            xy = line.at(np.full(n, q), sec[:, 0])
            for (x, y), (_, z) in zip(xy, sec):
                verts.append((x, y, z + (high if z > 0.3 * sec[:, 1].max() else 0)))
                tones.append((tone * (1 + warm), tone, tone * (1 - warm)))
        m = len(s)
        for i in range(m - 1):
            for j in range(n):
                faces.append((base + i * n + j, base + (i + 1) * n + j, base + (i + 1) * n + (j + 1) % n, base + i * n + (j + 1) % n))
        faces.append(tuple(base + j for j in range(n)))
        faces.append(tuple(base + (m - 1) * n + j for j in range(n - 1, -1, -1)))
    return sheet(verts, faces, tones, mat, sharp=32)


def band(line, section, mat, tone=(1, 1, 1), sharp=35, steps=220):
    """A hoop all round, with that [section]."""
    s = np.array(sorted(set(np.linspace(0, line.total, steps, endpoint=False).tolist() + line.corners().tolist())))
    sec = np.array(section, np.float64)
    pts = np.stack([np.concatenate([line.at(s, np.full(len(s), d)), np.full((len(s), 1), z)], 1) for d, z in sec], 1)
    return net(pts, np.array(tone, np.float64), mat, (True, True), sharp)


def floor_(line, d, z, mat, thick=0.05):
    return solid(line.area(d), thick, (0, 0, z - thick), mat, 0.004)


# ---- how they are seen

# How wide a line round a token is, in units.
LINE = 0.038


def edged(a, colour, wide):
    """With a line round it that is [wide], in points of the picture. A black thing
    needs one, as it is seen on what is dark."""
    from scipy.ndimage import distance_transform_edt
    out = np.clip(wide + 0.5 - distance_transform_edt(a[..., 3] < 0.5), 0, 1)
    tone = np.array([int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    solid_ = a[..., 3:]
    line = np.maximum(out[..., None], solid_)
    return np.dstack([(a[..., :3] * solid_ + tone * (line - solid_)) / np.maximum(line, 1e-6), line])


# Which way the light goes. It comes from the top right, as it does in the game, so that
# shadows fall alike (`lightSlant` in lib/ui/board_layout.dart). For what is seen of it as a
# reflection it comes from further to the right: whatever is flat, such as the hoop of a
# barrel, would throw it straight into the eye otherwise, and be white.
SUN, GLEAM = Vector((-0.3, -0.42, -1)), Vector((-0.76, -0.42, -1))


def beam(energy, colour, across, way=SUN):
    """Light from something round in the sky that is so many degrees [across]."""
    d = bpy.data.lights.new('sun', 'SUN')
    d.energy, d.color, d.angle = energy, rgb(colour)[:3], math.radians(across)
    o = bpy.data.objects.new('sun', d)
    bpy.context.collection.objects.link(o)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = way.to_track_quat('-Z', 'Y')
    return o


def lit(sky=('#dcecff', '#cdb492'), strength=0.62, sun=2.7, warm='#fff0d6', soft=7):
    """The sky, and the sun in it."""
    world(*sky, strength)
    beam(sun, warm, soft).visible_glossy = False
    beam(sun, warm, soft, GLEAM).visible_diffuse = False


class Vessel:
    """One of a kind with all that is in it, about the origin: what it is [made] of, to
    be copied. Its rim is [high] above the table."""

    def __init__(self, made, high):
        self.made, self.high = made, high

    def stand(self, turn=0):
        """Puts it on the table, turned by so many degrees."""
        copied(self.made, Matrix.Rotation(math.radians(turn), 4, 'Z'))


# The part of the level of the rim that a picture of a vessel shows: to the left and
# right of its middle, and away from the viewer and towards them. A vessel that is
# drawn in the game goes on that far beyond the token that it is (`Look.vesselReach`).
ROOM = (-1.95, 1.95, 1.7, -2.65)


def painted(seen, high, raw, out, wide, line=None):
    """Takes a vessel the way the game draws it: as if it were painted on something
    flat at the level of its rim, for it to look right from where it is seen. That
    is (x, y): how far to the left and towards the viewer a point is seen that is one
    unit below another (`Camera.leanAt`). When it turns up to face the viewer it is
    still a vessel that is seen aslant from above.

    It can have a [line] round it, of that colour."""
    x, y = seen
    to = Vector((0, 0, high))
    from_ = Vector((-x, -y, 1)).normalized()
    scene = bpy.context.scene
    size = scene.render.resolution_x
    across = 6.2
    cam = camera(tuple(to + from_ * 30), tuple(to), ortho=across)
    bpy.context.view_layer.update()
    right, up = (cam.matrix_world.to_3x3() @ Vector(v) for v in ((1, 0, 0), (0, 1, 0)))
    shoot(raw)
    # Where in what was taken a point of that level is seen.
    k = size / across
    left, end, far, near = ROOM
    tall = round(wide * (far - near) / (end - left))
    over = 2
    step = (end - left) / (wide * over)
    a = np.array([[right.x, right.y], [-up.x, -up.y]]) * k
    c = a @ np.array([left, far]) + size / 2
    im = Image.open(raw).convert('RGBA')
    # Across, each point is a step to the right; down, one towards the viewer.
    im = im.transform((wide * over, tall * over), Image.AFFINE,
                      (a[0, 0] * step, -a[0, 1] * step, c[0], a[1, 0] * step, -a[1, 1] * step, c[1]), Image.BICUBIC)
    if line:
        a = np.asarray(im).astype(np.float32) / 255
        im = Image.fromarray((edged(a, line, LINE / step) * 255 + 0.5).astype(np.uint8))
    im.convert('RGBa').resize((wide, tall), Image.LANCZOS).convert('RGBA').save(out, quality=90, method=6)
