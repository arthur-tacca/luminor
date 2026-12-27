"""The tokens of Bazaar: coiled baskets in the shapes of the resources, full of
spices, and for the wild one a dish of brass with saffron in it. There are a few
large things in each, as they are to be told apart where a basket is 6 mm across.
"""
from scipy.ndimage import distance_transform_edt, gaussian_filter

from vessels import *

# From where the game sees each kind on the table (`vessels.painted`): beside the market,
# and under it. They are so low that it makes little difference.
SEEN = {
    'white': [(0.18, 0.445), (-0.11, 0.27)],
    'blue': [(0.26, 0.44), (-0.045, 0.28)],
    'green': [(0.175, 0.35), (0.015, 0.27)],
    'red': [(0.26, 0.34), (-0.015, 0.235)],
    'black': [(0.18, 0.255), (0.05, 0.235)],
    'wild': [(0.255, 0.25), (0.105, 0.235)],
}

# What the straw of each is dyed with.
DYE = {'white': '#ffffff', 'blue': '#2447e8', 'green': '#1f9a45', 'red': '#d8202a', 'black': '#1a181c'}
STRAW = '#d9ad62'
HIGH, COIL, ROWS = 0.74, 0.085, 5
BOWL = 0.64


def inwards(z):
    """How far in the middle of the coils is at some height: they lean out."""
    return COIL + 0.2 * max(0.0, 1 - z / HIGH) ** 1.5


def opening(line, more=0.0):
    return line.area(2 * COIL + 0.005 + more)


# ---- the baskets

def coil(line, d, z, thick, stitches, motifs, dyed, ink, seed, m, slant=0.45):
    """One row of straw that is wound with more of it, and dyed where [dyed] says."""
    per, around = 9, 12
    n = stitches * per
    s = np.arange(n) / n * line.total
    middle, out = line.at(s, np.full(n, d)), line.out(s)
    ph = np.arange(around) / around * TAU
    turn = np.arange(n)[:, None] / per + slant * np.cos(ph)[None] + 0.25 * np.sin(ph)[None]
    groove = np.exp(-(np.minimum(turn % 1, 1 - turn % 1) / 0.15) ** 2)
    k = 1 - 0.24 * groove
    side, up = thick * np.cos(ph)[None] * k, thick * 0.96 * np.sin(ph)[None] * k
    points = np.stack([middle[:, :1] + out[:, :1] * side, middle[:, 1:] + out[:, 1:] * side, z + up], axis=-1)
    r = np.random.default_rng(seed)
    which = np.floor(turn).astype(int) % stitches
    shade = r.uniform(0.8, 1.14, stitches)
    motif = (np.arange(stitches) + 0.5) / stitches * motifs % 1 - 0.5
    is_dyed = np.abs(motif) < dyed / 2
    tones = np.where(is_dyed[:, None], lin(ink)[None] * (0.6 + 0.4 * shade[:, None]), lin(STRAW)[None] * shade[:, None])
    return net(points, tones[which] * (1 - 0.6 * groove)[..., None], m, (True, True))


def basket(line, kind):
    straw = mat('straw', lambda: toned(0.6, 0.12, (40, 0.12)))
    around = line.total
    motifs = {'white': 9, 'blue': 10, 'green': 10, 'red': 10, 'black': 10}[kind] if around < 6.1 else 11
    stitches = motifs * round(around / motifs / 0.125)
    share = (0.0, 0.18, 0.36, 0.54, 0.5)
    for j in range(ROWS):
        z = min(COIL + j * (HIGH - COIL) / (ROWS - 1), HIGH - COIL * 0.9)
        coil(line, inwards(z), z, COIL * (1.06 if j == ROWS - 1 else 1.0), stitches, motifs, share[j], DYE[kind], KINDS.index(kind) * 10 + j, straw)
    # Nothing is seen through it between the coils.
    zs = np.linspace(0.06, HIGH - COIL, 9)
    band(line, [(inwards(z) + 0.035, z) for z in zs] + [(inwards(z) + 0.07, z) for z in zs[::-1]], mat('lining', lambda: paint('#8a6430', rough=0.9, coat=0)))
    floor_(line, inwards(0.05), 0.07, mat('bottom', lambda: paint('#7d5a2a', rough=0.95, coat=0)))


def bowl():
    """A dish of brass, with a wavy edge where the others have the shapes of the game.
    The edge is rolled over: a flat one shows no more than one spot of the sky. Side by
    side they touch where they are drawn in, and so they do not take much room."""
    n, a = 240, np.arange(240) / 240 * TAU
    lobe = np.abs(np.sin(a * 4)) ** 0.7
    roll = [(0.955 + 0.05 * math.cos(q), 0.592 + 0.048 * math.sin(q)) for q in np.radians(np.arange(-70, 231, 25))]
    pts = []
    for far, z in [(0.0, 0.0), (0.42, 0.0), (0.46, 0.05), (0.66, 0.14), (0.84, 0.32), (0.93, 0.5)] + roll + [(0.87, 0.5), (0.8, 0.36), (0.62, 0.2), (0.0, 0.14)]:
        w = 0.07 * np.clip((far - 0.5) / 0.5, 0, 1)
        f = far * (1 - w + w * 2 * lobe - (0.045 if far > 0.5 else 0))
        pts.append(np.stack([f * np.cos(a), f * np.sin(a), np.full(n, z) + 0.035 * (lobe - 1) * np.clip((far - 0.6) / 0.4, 0, 1)], 1))
    net(np.stack(pts, 1), np.ones(3), brass('#f3b33a', 0.27), (True, False), sharp=60)


# ---- what is in them. Each is told the outline, and leaves its things about the
# origin. The rim is at HIGH.

def mound(line, high, steep, tones, grit=0.02, seed=1, base=0.4, bump=14):
    """A heap in the shape of the opening. Also says how high it is anywhere."""
    n, reach = 420, 1.2
    pt = 2 * reach / n
    keep = mask(line.area(2 * COIL - 0.03), n, reach) > 0.5
    d = distance_transform_edt(keep) * pt
    z = gaussian_filter(high * (1 - np.exp(-d * steep / high)), 0.02 / pt) + rough_field(n, 0.16 / pt, seed) * grit * np.clip(d / 0.08, 0, 1)
    z = np.where(keep, z, -0.05)
    relief(z, reach, grained(*tones, (bump,) * 3, 0.5, 0.9, spread=(0.3, 0.72), deep=0.02), (0, 0, base), keep=keep)

    def top(u, v):
        i, j = int((1 - v / reach) * n / 2), int((u / reach + 1) * n / 2)
        return base + max(0.0, z[min(n - 1, max(0, i)), min(n - 1, max(0, j))])
    return top


def within(area, r):
    x0, y0, x1, y1 = area.bounds
    while True:
        u, v = r.uniform(x0, x1), r.uniform(y0, y1)
        if area.contains(Point(u, v)):
            return u, v


def crystal(seed, m):
    """A lump of salt: broken, with flat faces."""
    r = random.Random(seed)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, -9))
    o = bpy.context.object
    import bmesh
    b = bmesh.new()
    b.from_mesh(o.data)
    for v in b.verts:
        v.co *= 1.35
    # Mostly along the sides of a cube, as salt breaks, and here and there across.
    for k in range(12):
        axis = Vector([(1, 0, 0), (0, 1, 0), (0, 0, 1)][k % 3]) * (1 if k % 2 else -1)
        stray = 0.12 if k < 6 else 0.75
        way = (axis + Vector([r.gauss(0, stray) for _ in range(3)])).normalized()
        far = r.uniform(0.36, 0.5) if k < 6 else r.uniform(0.5, 0.62)
        got = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=way * far, plane_no=way, clear_outer=True)
        edges = [e for e in got['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.contextual_create(b, geom=edges)
    b.to_mesh(o.data)
    b.free()
    o.data.materials.append(m)
    e = o.modifiers.new('bevel', 'BEVEL')
    e.width, e.segments, e.limit_method, e.angle_limit = 0.03, 2, 'ANGLE', math.radians(20)
    return o


def salt(line):
    r = random.Random(4)
    top = mound(line, 0.3, 0.8, ('#e9ecef', '#ffffff'), 0.04, 4, HIGH - 0.26)
    clear = nodes('salt', Base_Color=rgb('#ffffff'), Roughness=0.06, Transmission_Weight=0.4, IOR=1.45, Coat_Weight=0.6)[0]
    dull = nodes('salt', Base_Color=rgb('#ffffff'), Roughness=0.25, Coat_Weight=0.3, Emission_Color=rgb('#eaf2ff'), Emission_Strength=0.07)[0]
    kinds = [crystal(i, (clear, dull)[i % 2]) for i in range(6)]
    of = [[] for _ in kinds]
    room = opening(line, 0.02)
    taken = []
    for i in range(1500):
        # The large ones first, none too near to another, then ever smaller ones.
        s_ = (0.4, 0.34, 0.27, 0.27)[i % 4] if i < 60 else (0.2, 0.16)[i % 2] if i < 200 else r.uniform(0.045, 0.12)
        u, v = within(room.buffer(-s_ * 0.45) if i < 200 else room, r)
        if any(math.hypot(u - a, v - b) < (s_ + c) * 0.56 for a, b, c in taken):
            continue
        if i < 200 and math.hypot(u, v + 0.2) < 0.3:
            continue
        if i < 200:
            taken.append((u, v, s_))
        lean = [r.uniform(-0.45, 0.45), r.uniform(-0.45, 0.45), r.uniform(0, TAU)] if s_ > 0.13 else [r.uniform(0, TAU) for _ in range(3)]
        of[r.randrange(6)].append(((u, v, top(u, v) + s_ * 0.24), lean, s_))
    for o, places in zip(kinds, of):
        laid(o, places)
    scoop((0.02, -0.14, top(0.02, -0.14) + 0.2), (0, -20, 68), 0.86)


def scoop(at, turn, size=1.0):
    """A small one of wood: half a cup and a handle."""
    m = mat('scoop', lambda: wood(12, '#7a4420', '#b87840', 'x', 0.5, 0.15))
    n, k = 22, 26
    t, a = np.meshgrid(np.linspace(0, 1, n), np.linspace(-0.03, 1.03, k) * math.pi, indexing='ij')
    far = 0.235 * (1 - 0.15 * t) * np.clip(np.sin(np.clip(1 - t + 0.02, 0, 1) * math.pi / 2) ** 0.35, 0.02, 1)
    cup = net(np.stack([-0.33 + 0.6 * t, far * np.cos(a), 0.1 - far * np.sin(a)], -1), np.ones((n, k, 3)), m)
    w = cup.modifiers.new('thick', 'SOLIDIFY')
    w.thickness, w.offset = 0.045, 0
    bits = [cup, strands([[(0.2, 0, 0.02, 1.0), (0.42, 0, 0.05, 0.85), (0.72, 0, 0.09, 0.9), (0.98, 0, 0.12, 1.25)]], m, 0.062)]
    group(bits, at, turn, size)


def flower(seed, m):
    """One of the butterfly pea: a wide petal with a pale throat."""
    r = np.random.default_rng(seed)
    n, k = 40, 37
    long, wide = 1.0, 0.47
    t, s = np.meshgrid(np.linspace(0.015, 1, n), np.linspace(-1, 1, k), indexing='ij')
    w = wide * np.sin(math.pi * t ** 0.8 * 0.94) ** 0.58
    u, v = s * w, long * t * (1 - 0.09 * np.exp(-(s / 0.22) ** 2) * t ** 8) - long * 0.46
    edge = np.clip((np.maximum(np.abs(s), t) - 0.55) / 0.45, 0, 1)
    a = np.arctan2(s, t - 0.35)
    z = 0.4 * u ** 2 / wide + 0.085 * (t - 0.5) ** 2 + edge ** 1.5 * (0.04 * np.sin(6 * a + r.uniform(0, 6)) + 0.02 * np.sin(11 * a + r.uniform(0, 6))) - 0.03 * np.exp(-(s / 0.1) ** 2) * np.clip(1 - t, 0, 1)
    # Deep blue, with veins, and an eye of white and yellow low in the middle.
    c = lin('#2f55ff') * (1 - edge[..., None] ** 2) + lin('#1a2fd0') * edge[..., None] ** 2
    c = c * (0.86 + 0.14 * np.cos(a * 18) * np.clip(np.hypot(s, t - 0.35) * 1.6, 0, 1))[..., None]
    for tone, half, middle, tall, sharp in ((lin('#ffffff'), 0.155, 0.36, 0.27, 2.2), (lin('#ffd21e'), 0.092, 0.31, 0.17, 2.0)):
        q = np.exp(-((u / half) ** 2 + ((t - middle) / tall) ** 2) ** sharp)[..., None]
        c = c * (1 - q) + tone * q
    o = net(np.stack([u, v, z], axis=-1), c, m)
    o.location = (0, 0, -9)
    # What is left of the bud, at the foot of it.
    n, k = 9, 12
    t, a = np.meshgrid(np.linspace(0, 1, n), np.arange(k) / k * TAU, indexing='ij')
    far = 0.06 * np.sin(math.pi * np.clip(t, 0.02, 0.98)) ** 0.7
    b = net(np.stack([far * np.cos(a), -0.52 + 0.18 * t, 0.085 + 0.05 * t + far * np.sin(a) * 0.8], axis=-1), np.ones((n, k, 1)) * lin('#5fae3c'), m, (False, True))
    b.location = (0, 0, -9)
    return o, b


def pea_flowers(line):
    r = random.Random(5)
    top = mound(line, 0.2, 0.9, ('#0f1c86', '#1a2eb0'), 0.05, 6, HIGH - 0.28)
    petal = toned(0.6, 0.0)
    kinds = [flower(i, petal) for i in range(4)]
    leaf = solid(moved(lens(0.42, 0.2), 0, 0.2), 0.012, (0, 0, -9), paint('#3f9a34', rough=0.45, coat=0.2), 0.004)[0]
    # The lower ones first, then the four or five that are seen whole.
    spots = [(-0.56, 0.1, 62, 0.72), (0.1, 0.24, -14, 0.7), (0.62, 0.02, -74, 0.7), (-0.14, -0.2, 160, 0.72), (0.34, -0.26, 208, 0.66)]
    leaves = [(-0.28, 0.44, 24), (0.44, 0.4, -34), (-0.56, -0.28, 140), (0.76, -0.24, 230)]
    under = 7
    t = -math.radians(leds.TILT['blue'])
    turn_ = lambda x, y: (x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t))
    for i in range(under):
        a = TAU * i / under
        x, y = turn_(0.6 * math.cos(a), 0.36 * math.sin(a))
        lean = Euler((math.radians(r.uniform(-10, 20)), math.radians(r.uniform(-20, 20)), a + math.pi / 2 + r.uniform(-0.5, 0.5)))
        laid(kinds[i % 4][0], [((x, y, HIGH - 0.06), lean, 0.62)])
    for x, y, way in leaves:
        x, y = turn_(x, y)
        laid(leaf, [((x, y, HIGH + 0.02), Euler((math.radians(18), 0, math.radians(way) + t)), 0.9)])
    for i, (x, y, way, size) in enumerate(spots):
        x, y = turn_(x, y)
        lean = Euler((math.radians(16), math.radians(r.uniform(-8, 8)), 0)).to_matrix() @ Euler((0, 0, math.radians(way) + t)).to_matrix()
        # Only the foremost shows what is left of its bud: those of the others would
        # come through the petals that lie on them.
        for o in kinds[i % 4][:2 if i == len(spots) - 1 else 1]:
            laid(o, [((x, y, HIGH + 0.06 + 0.035 * i), lean.to_euler(), size)])


def pod(seed, m, long=0.62):
    r = np.random.default_rng(seed)
    n, k = 34, 48
    t, a = np.meshgrid(np.linspace(0, 1, n), np.arange(k) / k * TAU, indexing='ij')
    far = 0.235 * np.sin(math.pi * np.clip(t * 0.96 + 0.03, 0, 1)) ** 0.62 * (1 + 0.1 * np.cos(3 * a)) * (1 + 0.055 * np.cos(15 * a + 2 * np.sin(3 * t)))
    far = np.where(t > 0.93, np.minimum(far, 0.05), far)
    far[0], far[-1] = 0, 0
    bend = 0.07 * np.sin(math.pi * t + seed)
    points = np.stack([(t - 0.5) * 1.0, far * np.cos(a) + bend, far * np.sin(a)], axis=-1) * long
    rib = 0.5 + 0.5 * np.cos(15 * a + 2 * np.sin(3 * t))
    c = lin('#3b9a2a') * (1 - rib[..., None]) + lin('#a4dc62') * rib[..., None]
    ends = np.clip(np.abs(t - 0.5) * 2 - 0.76, 0, 0.24)[..., None] / 0.24
    c = c * (1 - 0.75 * ends) + lin('#e4d793') * 0.75 * ends
    o = net(points, c * r.uniform(0.9, 1.1), m, (False, True))
    o.location = (0, 0, -9)
    return o


def cardamom(line):
    skin = toned(0.42, 0.18, (26, 0.12))
    long = 0.56
    pods = [pod(i, skin, long) for i in range(4)]
    got = pour(opening(line, 0.0), [(i % 4, long * 0.45, hull(pods[i % 4]), (random.uniform(-25, 25), random.uniform(-25, 25), random.uniform(0, 360))) for i in range(30)], floor=0.16, seed=4, frames=190, layers=0.35)
    got = [g for g in got if g[1].z < HIGH + 0.24]
    for k, o in enumerate(pods):
        laid(o, [(at, q, 1) for w, at, q in got if w == k])


def chilli(seed, skin, green, k=1.0):
    r = np.random.default_rng(seed)
    n, m, long, bend = 46, 22, r.uniform(1.0, 1.14), r.uniform(0.1, 0.2)
    t, a = np.meshgrid(np.linspace(0, 1, n), np.arange(m) / m * TAU, indexing='ij')
    far = 0.135 * np.clip(1 - t, 0, 1) ** 0.58 * np.clip(t / 0.05 + 0.55, 0, 1)
    far = far * (1 + 0.07 * np.sin(3 * a + 5 * t + seed) + 0.04 * np.sin(5 * a - 11 * t + seed))
    cx, cy = (t - 0.5) * long, bend * np.cos(math.pi * (t - 0.42)) + 0.025 * np.sin(9 * t + seed)
    points = np.stack([cx, cy + far * np.cos(a), far * np.sin(a) * 0.92], axis=-1) * k
    q = (0.5 + 0.5 * np.sin(3 * a + 5 * t + seed))[..., None]
    body = net(points, lin('#b80a14') * (1 - q) + lin('#f0281e') * q, skin, (False, True))
    body.location = (0, 0, -9)
    x, y = -long / 2, bend * math.cos(math.pi * -0.42)
    stalk = strands([[((x + 0.03) * k, y * k, 0, 3.4), ((x - 0.03) * k, (y - 0.01) * k, 0, 2.7), ((x - 0.07) * k, (y - 0.02) * k, 0, 1.2), ((x - 0.16) * k, (y - 0.06) * k, 0.02, 1.1), ((x - 0.25) * k, (y - 0.13) * k, 0.03, 1.4)]], green, 0.036 * k, (0, 0, -9))
    return body, stalk


def whole(body, k):
    """A chilli and its stalk, for falling."""
    v = [tuple(x.co) for x in body.data.vertices]
    x0 = min(v)[0]
    y0 = sum(y for x, y, z in v if x < x0 + 0.05) / max(1, sum(1 for x, y, z in v if x < x0 + 0.05))
    for dx, dy in ((-0.16, -0.06), (-0.27, -0.14)):
        v += [(x0 + dx * k, y0 + dy * k + a, b) for a, b in ((0.05, 0), (-0.05, 0), (0, 0.05), (0, -0.05))]
    o = mesh(v, [], None, (0, 0, -9))
    m = hull(o)
    bpy.data.objects.remove(o)
    return m


def chillies(line):
    skin, green = toned(0.2, 0.9), grained('#5f8a25', '#8fbe3c', (4, 4, 4), 0.1, 0.5)
    k = 0.9
    kinds = [chilli(i, skin, green, k) for i in range(4)]
    falling = [whole(body, k) for body, _ in kinds]
    r = random.Random(6)
    got = pour(opening(line, 0.0), [(i % 4, 0.5 * k, falling[i % 4], (r.uniform(-14, 14), r.uniform(-14, 14), r.uniform(0, 360))) for i in range(24)], floor=0.2, seed=6, frames=210, layers=0.22)
    got = [g for g in got if g[1].z < HIGH + 0.2]
    for j, pair in enumerate(kinds):
        for o in pair:
            laid(o, [(at, q, 1) for w, at, q in got if w == j])


def pepper(line):
    from mathutils import noise
    r = random.Random(7)
    corns = []
    dry = toned(0.5, 0.12, (9, 0.25))
    for i in range(5):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1, location=(0, 0, -9))
        o = bpy.context.object
        verts = o.data.vertices
        tones = np.ones((len(verts), 4), np.float32)
        deep, high = lin(('#0c0908', '#0f0b0a', '#0a0808', '#120d0b', '#0d0a0a')[i]), lin(('#4a3a30', '#5a4537', '#3d3029', '#62503f', '#4b4039')[i])
        for k, v in enumerate(verts):
            p = v.co * 2.3 + Vector((i * 9, 0, 0))
            p += Vector([noise.noise(v.co * 1.7 + Vector((s, i, 0))) for s in (3, 5, 7)]) * 0.5
            fold = 1 - min(1, abs(noise.noise(p)) * 5.0)
            v.co *= 0.93 + 0.085 * fold + 0.03 * noise.noise(p * 0.6)
            tones[k, :3] = deep * (1 - fold ** 1.4) + high * fold ** 1.4
        c = o.data.color_attributes.new('tone', 'FLOAT_COLOR', 'POINT')
        c.data.foreach_set('color', tones.ravel())
        o.data.materials.append(dry)
        for p in o.data.polygons:
            p.use_smooth = True
        corns.append(o)
    big = 0.13
    radii = [r.uniform(big * 0.86, big * 1.1) for _ in range(84)]
    got = pour(opening(line, 0.0), [(i, a, None, None) for i, a in enumerate(radii)], floor=0.2, seed=8, frames=140)
    got = [g for g in got if g[1].z < HIGH + 0.2]
    for k, o in enumerate(corns):
        laid(o, [(at, [r.uniform(0, TAU) for _ in range(3)], radii[i] * 1.05) for i, at, q in got if i % 5 == k])


def saffron():
    r = random.Random(11)
    n, reach, room = 200, 0.9, 0.78
    ax = np.linspace(-reach, reach, n)
    u, v = np.meshgrid(ax, ax[::-1])
    dome = lambda d: 0.3 * max(0.0, 1 - (d / room) ** 2)
    z = 0.3 * np.clip(1 - (np.hypot(u, v) / room) ** 2, 0, 1) + rough_field(n, 20, 3) * 0.03
    relief(z, reach, paint('#c9560a', rough=0.8, coat=0), (0, 0, 0.44), keep=np.hypot(u, v) < room)
    of = {'#ffb81f': [], '#ff9410': [], '#e8500c': []}
    for i in range(330):
        far, a = 0.66 * math.sqrt(r.random()), r.uniform(0, TAU)
        p, q, way, long, bow = far * math.cos(a), far * math.sin(a), r.uniform(0, TAU), r.uniform(0.16, 0.34), r.gauss(0, 0.09)
        line_ = []
        for k in range(5):
            s = (k / 4 - 0.5) * 2 * long
            c = bow * math.cos((k / 4 - 0.5) * math.pi)
            g, h = p + s * math.cos(way) - c * math.sin(way), q + s * math.sin(way) + c * math.cos(way)
            if math.hypot(g, h) > 0.84:
                g, h = g * 0.84 / math.hypot(g, h), h * 0.84 / math.hypot(g, h)
            line_.append((g, h, 0.47 + dome(math.hypot(g, h)) + r.uniform(0, 0.09) + (0.05 if k in (0, 4) else 0) * r.random(), (0.6, 0.7, 0.9, 1.25, 1.9)[k]))
        of[r.choices(list(of), (8, 6, 4))[0]].append(line_)
    for tone, lines in of.items():
        strands(lines, paint(tone, rough=0.4, coat=0.25), 0.021, (0, 0, 0))


FULL_OF = {'white': salt, 'blue': pea_flowers, 'green': cardamom, 'red': chillies, 'black': pepper}

# The strength of the light of the sky that they are seen in.
SKY = 0.66


def vessel(kind):
    if kind == 'wild':
        return Vessel(collected(lambda: (bowl(), saffron())), BOWL)
    # Woven things have no sharp corners.
    line = outline_of(kind, {'green': 0.16, 'red': 0.16, 'black': 0.17}.get(kind, 0))
    return Vessel(collected(lambda: (basket(line, kind), FULL_OF[kind](line))), HIGH)


def lidded():
    """Three small ones with a lid on, for tokens of no kind in particular."""
    line = Outline([(0.5 * math.cos(a), 0.5 * math.sin(a)) for a in np.arange(72) / 72 * TAU])
    straw = toned(0.6, 0.12, (40, 0.12))

    def one():
        thick = 0.062
        for j in range(6):
            z = thick + j * 1.72 * thick
            coil(line, thick + 0.02 + 0.09 * (j / 5 - 0.55) ** 2, z, thick, 22, 11, 0.0, DYE['black'], j, straw)
        top = thick + 5 * 1.72 * thick
        for j in range(5):
            # Round and round, ever narrower, to a knob in the middle.
            far = 0.5 - 0.02 - j * 0.092
            ring_ = Outline([(far * math.cos(a), far * math.sin(a)) for a in np.arange(72) / 72 * TAU])
            coil(ring_, 0.0, top + 0.075 + 0.17 * math.sin(j / 4 * math.pi / 2), 0.058, max(6, round(22 * far / 0.48)), 1, 0.0, DYE['black'], 20 + j, straw)
        ball(0.085, (0, 0, top + 0.34), brass())
        rod(0.12, 0.02, (0, 0, top + 0.27), brass())

    made = collected(one)
    for x, y, turn in ((-1.02, 0.12, 0), (0.0, -0.18, 25), (1.02, 0.12, 50)):
        copied(made, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, 'Z'))
