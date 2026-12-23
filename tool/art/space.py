"""What is behind the table: the stars, and the planet the table hangs over,
seen from its dark side with its towns lit. Nothing here needs Blender."""
import math
import numpy as np
from grounds import blurred, hexed, lighten, mix, smooth


class Noise:
    """Smooth noise in space, the same for the same seed."""

    def __init__(self, seed, n=64):
        self.n = n
        self.grid = np.random.default_rng(seed).random((n, n, n)).astype(np.float32)

    def at(self, x, y, z):
        n = self.n
        xi, yi, zi = (np.floor(v).astype(int) for v in (x, y, z))
        fx, fy, fz = x - xi, y - yi, z - zi
        fx, fy, fz = (f * f * (3 - 2 * f) for f in (fx, fy, fz))
        g = self.grid
        def c(dx, dy, dz): return g[(xi + dx) % n, (yi + dy) % n, (zi + dz) % n]
        a = c(0, 0, 0) * (1 - fx) + c(1, 0, 0) * fx
        b = c(0, 1, 0) * (1 - fx) + c(1, 1, 0) * fx
        d = c(0, 0, 1) * (1 - fx) + c(1, 0, 1) * fx
        e = c(0, 1, 1) * (1 - fx) + c(1, 1, 1) * fx
        return (a * (1 - fy) + b * fy) * (1 - fz) + (d * (1 - fy) + e * fy) * fz

    def layers(self, x, y, z, count=5, gain=0.5):
        total, size, weight = 0, 1.0, 1.0
        whole = 0
        for i in range(count):
            total = total + weight * self.at(x * size + i * 17.3, y * size + i * 9.1, z * size + i * 5.7)
            whole += weight
            size *= 2.03
            weight *= gain
        return total / whole


def sky(size, seed=5):
    """A square of the sky, dark enough for whatever lies over it."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    n = Noise(seed)
    # The clouds are drawn out along a band that goes aslant.
    u, v = x * 0.86 + y * 0.5, -x * 0.5 + y * 0.86
    wx, wy = n.layers(u * 3, v * 3, np.full_like(x, 1.5), 4), n.layers(u * 3, v * 3, np.full_like(x, 7.5), 4)
    cloud = n.layers(u * 2.2 + wx * 1.6, v * 4.2 + wy * 1.6, np.full_like(x, 3.3), 6)
    other = n.layers(u * 2.6 + wy * 1.8 + 9, v * 3.4 + wx * 1.8, np.full_like(x, 11.3), 6)
    band = np.exp(-((v - 0.2) / 0.34) ** 2)
    a = mix(hexed('#0b0e20')[None, None], hexed('#131735')[None, None], smooth(0.2, 1.1, y))
    a = lighten(a, (smooth(0.44, 0.78, cloud) * (0.35 + 0.65 * band))[..., None] * hexed('#5a2f9e') * 0.72)
    a = lighten(a, (smooth(0.5, 0.82, other) * (0.3 + 0.7 * band))[..., None] * hexed('#a53a86') * 0.5)
    a = lighten(a, (smooth(0.52, 0.86, 1 - cloud) * smooth(0.4, 0.7, other))[..., None] * hexed('#1f5f8f') * 0.55)
    # Dust before it all.
    dust = n.layers(u * 5 + wx * 2, v * 9 + wy * 2, np.full_like(x, 21.0), 5)
    a = a * (1 - 0.5 * smooth(0.5, 0.72, dust) * band)[..., None]
    r = np.random.default_rng(seed + 1)
    for count, spread, power in ((2600, 0.55, 5.0), (420, 0.9, 11.0), (46, 1.5, 34.0)):
        dots = np.zeros((size, size), np.float32)
        px, py = r.integers(0, size, count), r.integers(0, size, count)
        dots[py, px] = r.uniform(0.25, 1, count) ** 2
        tint = [hexed('#cfd8ff'), hexed('#ffe9d0'), hexed('#e3ccff')][len(range(0)) if count > 2000 else 1 if count > 100 else 2]
        a = lighten(a, np.clip(blurred(dots, spread * size / 1600) * power, 0, 1)[..., None] * tint * 0.85)
    return a


# ---- the planet

# The lights of the towns are those of the game. For each: what it throws on
# the land, its own colour, and what it is where the lamps are thickest. The
# last are the black ones, which take the light away instead.
TOWNS = [('#a9b6ee', '#e9eeff', '#ffffff'), ('#1747ff', '#3d84ff', '#b4dcff'), ('#0aa53c', '#22d860', '#c4ffc9'),
         ('#f0152a', '#ff4340', '#ffc9b4'), ('#ff8710', '#ffb52e', '#fff0c4')]
BLACK = len(TOWNS)

# What there is in the place of the black ones where that resource is purple.
PURPLE = ('#5a0fe0', '#a24aff', '#f2dcff')

# The air along the edge of the planet: far from the sun and near it, and there
# also what is seen of it beyond the edge.
VIOLET, AQUA = ('#6a4be0', '#e6a8ff', '#c98aff'), ('#1a86b4', '#b4fff4', '#5ce6e0')

# How wide the planet is, how far under the top of the picture its edge is, and
# how far it is turned towards us, for what is seen not to be the pole.
RADIUS, TOP, TURN = 0.98, 0.085, math.radians(38)

# How far apart two lamps are in a street, where half the width of the planet
# is 1.
BLOCK = 0.0022

# How large a town is that has roads to others of its kind.
LARGE = 0.028


def _town(r, size):
    """The lamps of a town, from its middle: where they are, and how bright. It
    has grown together out of a few places, the first the largest, and is laid
    out in streets. The further out, the more of them are dark."""
    parts = 2 + r.integers(0, 3 + int(size * 130))
    x, y = r.normal(0, 0.44 * size, (2, parts))
    wide, thick = size * r.uniform(0.1, 0.24, parts), r.uniform(0.35, 0.8, parts)
    x[0], y[0], wide[0], thick[0] = 0, 0, size * 0.27, 1.35
    n = int(1.3 * size / BLOCK) + 1
    row, col = np.mgrid[-n:n + 1, -n:n + 1].reshape(2, -1)
    turn = r.uniform(0, math.pi)
    u, v = (np.stack([row, col]) + r.normal(0, 0.2, (2, len(row)))) * BLOCK
    u, v = u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)
    built = (thick * np.exp(-((u[:, None] - x) ** 2 + (v[:, None] - y) ** 2) / (2 * wide ** 2))).sum(axis=1)
    street = ((row % 5 == 0) | (col % 4 == 0)) * 1.0
    here = r.random(len(u)) < (1 - np.exp(-1.7 * built)) * (0.55 + 0.6 * street) - 0.025
    bright = (0.3 + 1.05 * np.minimum(built, 1.3) ** 1.6) * (0.7 + 0.3 * street) * r.uniform(0.35, 1.25, len(u))
    return np.stack([u, v, bright], 1)[here]


def _seen(p):
    """Points of the planet as they are seen: across, down and towards us."""
    return p[:, 0], p[:, 1] * math.cos(TURN) + p[:, 2] * math.sin(TURN), -p[:, 1] * math.sin(TURN) + p[:, 2] * math.cos(TURN)


def _somewhere(r, count):
    """Points of the part of the planet that is seen."""
    p = r.normal(size=(count * 60, 3))
    p /= np.linalg.norm(p, axis=1, keepdims=True)
    x, y, z = _seen(p)
    return p[(z > 0.03) & (y < -0.55) & (np.abs(x) < 0.56)][:count]


def _towns(r, land):
    """Where the towns are and how large, the largest first. No neighbours have
    the same colour, as far as that can be had."""
    towns = []

    def add(p, size, room):
        if land(p[None])[0] < 0.6 or any(np.linalg.norm(p - q) < room * (size + other) for q, other, _ in towns):
            return False
        near = [colour for q, _, colour in sorted(towns, key=lambda town: np.linalg.norm(p - town[0]))[:4]]
        used = [colour for _, _, colour in towns]
        towns.append((p, size, min((c for c in range(BLACK + 1) if c not in near), key=lambda c: (used.count(c), r.random()))))
        return True

    # The large ones keep their distance, and the others lie round about them.
    for size in np.linspace(0.052, LARGE, 60):
        any(add(p, size, 1.2) for p in _somewhere(r, 40))
    large = len(towns)
    for _ in range(620):
        p = towns[r.integers(0, large)][0] + r.normal(0, 0.06, 3)
        add(p / np.linalg.norm(p), 0.006 + 0.018 * r.random() ** 2, 0.95)
    return towns


def _lamps(w, h, seed, land):
    """All the lamps there are, a layer for each colour."""
    r = np.random.default_rng(seed)
    layers = np.zeros((BLACK + 1, h, w), np.float32)
    thick = 0.4 * w / 1000

    def put(points, bright, colour):
        points = points / np.linalg.norm(points, axis=1, keepdims=True)
        x, y, z = _seen(points)
        # They run together towards the edge, and less is seen of each.
        bright = bright * smooth(0.02, 0.3, z) * (0.4 + 0.6 * smooth(0.05, 0.5, z)) * land(points)
        px, py = (x * RADIUS + 0.5) * w - 0.5, (y * RADIUS + TOP + RADIUS) * w - 0.5
        ok = (z > 0) & (px > 3) & (px < w - 4) & (py > 3) & (py < h - 4)
        px, py, bright = px[ok], py[ok], bright[ok]
        ix, iy = np.round(px).astype(int), np.round(py).astype(int)
        for ox in range(-3, 4):
            for oy in range(-3, 4):
                np.add.at(layers[colour], (iy + oy, ix + ox), bright * np.exp(-((ix + ox - px) ** 2 + (iy + oy - py) ** 2) / (2 * thick ** 2)))

    towns = _towns(r, land)
    for p, size, colour in towns:
        across = np.cross(p, (0.3, 0.9, 0.2))
        across /= np.linalg.norm(across)
        found = _town(r, size)
        put(p + found[:, :1] * across + found[:, 1:2] * np.cross(across, p), found[:, 2] * (0.8 + 6 * size), colour)
    # Roads go to the towns that are nearest, and from one large one to another,
    # each half in the light of its end.
    roads = set()
    for i, (p, size, _) in enumerate(towns):
        by_far = sorted(range(len(towns)), key=lambda j: np.linalg.norm(p - towns[j][0]))[1:]
        for j in by_far[:2] + [j for j in by_far if min(size, towns[j][1]) >= LARGE][:3]:
            if np.linalg.norm(p - towns[j][0]) < 0.26:
                roads.add((min(i, j), max(i, j)))
    for i, j in sorted(roads):
        p, q = towns[i][0], towns[j][0]
        t = np.arange(0.0, 1.0, 1.1 * BLOCK / np.linalg.norm(p - q))[:, None]
        aside = np.cross(p, q)
        bend = r.normal(0, 0.09) * np.sin(t * math.pi) + r.normal(0, 0.02) * np.sin(t * math.pi * 3) + r.normal(0, 0.012) * np.sin(t * math.pi * 8)
        on, bright = p * (1 - t) + q * t + aside * bend, (0.7 if j < 60 else 0.45) * r.uniform(0.55, 1, len(t))
        for half, end in ((t[:, 0] < 0.5, i), (t[:, 0] >= 0.5, j)):
            put(on[half], bright[half], towns[end][2])
    return layers


def _spread(a, radius):
    """Blurred, without the steps that a picture of 256 greys would have."""
    h, w = a.shape
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (math.pi * radius) ** 2 * (fx ** 2 + fy ** 2)), s=(h, w)).astype(np.float32)


def planet(w, h, instead=None, air=VIOLET, seed=9):
    """The top of a planet that is far wider than the picture, clear above it.
    Its colours are dimmed by how clear it is. The black towns have the lights
    that are given [instead], if any are."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (x + 0.5) / w - 0.5, (y + 0.5) / w
    dx, dy = x / RADIUS, (y - TOP - RADIUS) / RADIUS
    d = np.hypot(dx, dy)
    on = smooth(1.0015, 0.9985, d)
    nz = np.sqrt(np.clip(1 - d * d, 0, 1))
    px, py, pz = dx, dy * math.cos(TURN) - nz * math.sin(TURN), dy * math.sin(TURN) + nz * math.cos(TURN)
    n = Noise(seed)

    def soil_at(px, py, pz):
        bend = n.layers(px * 4 + 3, py * 4 + 5, pz * 4 + 7, 4) - 0.5
        return smooth(0.462, 0.488, n.layers(px * 3.1 + bend, py * 3.1 + 11 + bend, pz * 3.1 + 5, 6)), bend
    ground, bend = soil_at(px, py, pz)
    sea, soil = hexed('#0a0d26'), hexed('#20204b')
    body = mix(sea[None, None], soil[None, None], ground)
    cloud = n.layers(px * 5 + bend * 3, py * 9 + 21, pz * 5, 5)
    body = lighten(body, (smooth(0.52, 0.75, cloud) * 0.15)[..., None] * hexed('#8f8fe0'))

    layers = _lamps(w, h, seed, lambda p: soil_at(p[:, 0], p[:, 1], p[:, 2])[0])
    for lamps, (thrown, own, hot) in zip(layers, TOWNS + [instead] if instead else TOWNS):
        halo = _spread(lamps, w / 800) * 0.8 + _spread(lamps, w / 240) * 1.4 + _spread(lamps, w / 75) * 1.7
        body = lighten(body, (1 - np.exp(-halo))[..., None] * hexed(thrown) * 0.95)
        tone = mix(hexed(own)[None, None], hexed(hot)[None, None], smooth(0.7, 1.7, lamps))
        body = lighten(body, np.clip(lamps, 0, 1)[..., None] * tone)
    if not instead:
        # A black town is like the sun when the moon is before it: its dark has
        # a pale light all round.
        dark = np.clip(layers[BLACK], 0, 1.2)
        body = lighten(body, (1 - np.exp(-_spread(dark, w / 50) * 7.0))[..., None] * hexed('#a19ef0') * 0.8)
        gloom = _spread(dark, w / 800) * 1.2 + _spread(dark, w / 240) * 3.0 + _spread(dark, w / 105) * 3.6
        body = body * np.exp(-gloom)[..., None] * (1 - np.clip(dark * 1.2, 0, 1))[..., None]

    # The air is lit along the edge, by a sun that is about to rise.
    sun = 0.42 + 0.58 * np.exp(-((x - 0.24) / 0.3) ** 2)
    far, near, beyond = (hexed(c)[None, None] for c in air)
    edge = np.exp(-np.clip(1 - d, 0, 1) / 0.026) * 0.85 + np.exp(-np.clip(1 - d, 0, 1) / 0.0045) * 0.7
    body = lighten(body, (np.clip(edge * sun, 0, 1))[..., None] * mix(far, near, np.exp(-((x - 0.24) / 0.2) ** 2)))
    out = np.exp(-np.clip(d - 1, 0, 9) / 0.0135) * 0.62 + np.exp(-np.clip(d - 1, 0, 9) / 0.045) * 0.26
    out = (out * sun)[..., None] * mix(far, beyond, np.exp(-((x - 0.24) / 0.22) ** 2))
    # Nothing is left of it at the edges of the picture.
    out = out * (smooth(0.0, 0.05, y))[..., None]
    rgb = body * on[..., None] + out * (1 - on)[..., None]
    alpha = np.maximum(on, np.clip(out.max(axis=2), 0, 1))
    return np.dstack([rgb, alpha])
