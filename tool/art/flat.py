"""What goes on for ever in Plunder and Bazaar: the right edge goes on into the left
one, and the foot into the top. All of it is painted with numbers alone, so nothing
here needs Blender."""
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from grounds import hexed


def cloudy(shape, size, seed):
    """Hills and hollows without a seam, each [size] points across: one number, or
    how far down and how far across. They are about 1 high."""
    a = gaussian_filter(np.random.default_rng(seed).normal(0, 1, shape), size, mode='wrap').astype(np.float32)
    return a / (np.abs(a).max() + 1e-9)


def places(n, count, seed, apart=0.0):
    """Points at random, and all round them the same ones again."""
    r = np.random.default_rng(seed)
    p = np.empty((0, 2))
    while len(p) < count:
        q = r.uniform(0, n, 2)
        d = np.abs(p - q)
        if len(p) == 0 or np.hypot(*np.minimum(d, n - d).T).min() > apart:
            p = np.vstack([p, q])
    return np.concatenate([p + (i * n, j * n) for i in (0, -1, 1) for j in (0, -1, 1)])


def web(n, count, seed, warp=0.0, scale=60):
    """How far it is from every point to the nearest of many places, and how much
    further to the next one."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = x + warp * cloudy((n, n), scale, seed + 1), y + warp * cloudy((n, n), scale, seed + 2)
    d = cKDTree(places(n, count, seed, 0.55 * n / math.sqrt(count))).query(np.stack([x.ravel(), y.ravel()], 1), k=2, workers=2)[0]
    return d[:, 0].reshape(n, n).astype(np.float32), (d[:, 1] - d[:, 0]).reshape(n, n).astype(np.float32)


def as_picture(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def boards(n, rows, base, seam, seed, light=1.0, nails=True, lengths=2, rough=1.0):
    """Planks from left to right, one above another, or with no [seam] a single piece
    of wood."""
    r = np.random.default_rng(seed)
    k = n / 1024
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    wide = n / rows
    row = np.floor(y / wide).astype(int)
    v = y - row * wide
    far, close, tone, dots = np.full((n, n), 1e6, np.float32), np.minimum(v, wide - v), np.ones((n, n, 3), np.float32), []
    ring = np.zeros((n, n), np.float32)
    sway, slow = cloudy((n, n), (5 * k, 150 * k), seed + 1), cloudy((n, n), (16 * k, 260 * k), seed + 2)
    for i in range(rows):
        ends = np.sort((r.uniform(0, n) + np.arange(lengths) * n / lengths + r.uniform(-0.12, 0.12, lengths) * n) % n)
        m = row == i
        cell = np.searchsorted(ends, x[m]) % lengths
        t = r.uniform(0.91, 1.07, lengths)[:, None] * (1 + r.uniform(-0.018, 0.018, lengths)[:, None] * np.array([1, 0, -1]))
        tone[m] = t[cell]
        for e in ends:
            d = np.abs(x[m] - e)
            far[m] = np.minimum(far[m], np.minimum(d, n - d))
            for dx in (-0.16, 0.16):
                for f in (0.25, 0.75):
                    dots.append(((e + dx * wide) % n, (i + f) * wide))
        # The rings of the tree are cut lengthways.
        a, b = r.uniform(0, 9, lengths)[cell], r.uniform(3.5, 7.5, lengths)[cell]
        ring[m] = np.sin((v[m] / wide * b + a + 1.1 * sway[m] + 1.6 * slow[m]) * math.tau)
    fine = cloudy((n, n), (0.7 * k, 11 * k), seed + 3)
    streak = cloudy((n, n), (1.3 * k, 46 * k), seed + 4)
    stain = cloudy((n, n), 70 * k, seed + 5)
    lum = 1 + rough * (0.035 * ring + 0.11 * streak + 0.055 * fine) + 0.055 * stain
    out = hexed(base) * tone * lum[..., None] * light
    if seam is None:
        return out
    # Their edges are worn, and it is dark between them.
    gap = np.minimum(close, far)
    out *= (1 - 0.2 * np.exp(-(gap / (0.085 * wide)) ** 2))[..., None]
    if nails:
        for a, b in dots:
            d = np.hypot(np.minimum(np.abs(x - a), n - np.abs(x - a)), y - b)
            out *= (1 - 0.42 * np.clip((0.045 * wide - d) / (0.012 * wide) + 0.5, 0, 1))[..., None]
            out *= (1 + 0.1 * np.exp(-(((d - 0.055 * wide) / (0.012 * wide)) ** 2)))[..., None]
    dark = np.clip(1.4 - gap / (0.0155 * wide), 0, 1)[..., None]
    return out + (hexed(seam) - out) * 0.86 * dark


def planks():
    """A deck that is scrubbed every morning."""
    return boards(1024, 9, '#c9ae84', '#2a1d13', 3)


def oak():
    """What the draw piles stand in. It is pale, as each side of that is painted with it in
    a colour of its own."""
    return boards(512, 1, '#dcd3c6', None, 23, lengths=1, rough=1.9)


def water(n=1024):
    """Clear water with the sun in it, dark enough to stay behind everything."""
    _, a = web(n, 150, 5, 34 * n / 1024, 62 * n / 1024)
    _, b = web(n, 420, 6, 22 * n / 1024, 40 * n / 1024)
    k = n / 1024
    lace = np.clip(1 - a / (15 * k), 0, 1) ** 1.7 + 0.45 * np.clip(1 - b / (10 * k), 0, 1) ** 1.8
    lace = gaussian_filter(lace, 1.7 * k, mode='wrap') * np.clip(0.55 + 0.75 * cloudy((n, n), 90 * k, 7), 0.08, 1.2)
    glow = gaussian_filter(lace, 14 * k, mode='wrap')
    base = hexed('#0d6876') * (1 + 0.24 * cloudy((n, n), 120 * k, 8) + 0.05 * cloudy((n, n), 9 * k, 9))[..., None]
    return base + lace[..., None] * np.array([0.13, 0.27, 0.25]) + glow[..., None] * np.array([0.04, 0.11, 0.10])


def chart(n=768):
    """Coasts, soundings and lines of latitude, all in the blue of deep water."""
    k = 2
    land = cloudy((n, n), 46, 21) + 0.42 * cloudy((n, n), 15, 22) + 0.2 * cloudy((n, n), 6, 23)
    steep = np.hypot(*np.gradient(land)) + 1e-5
    line = lambda v, wide: np.clip(1.2 - np.abs(land - v) / (steep * wide), 0, 1)
    top = float(np.quantile(land, 0.86))
    coast = np.maximum(line(top, 1.5), 0.5 * np.maximum(line(top - 0.1, 0.9), 0.75 * np.maximum(line(top - 0.2, 0.8), 0.7 * line(top - 0.32, 0.7))))
    dry = np.clip((land - top) / 0.03, 0, 1)
    im = Image.new('L', (n * k, n * k), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(4)
    for i in range(3):
        at = (i + 0.5) * n * k / 3
        d.line((at, 0, at, n * k), fill=80, width=2)
        d.line((0, at, n * k, at), fill=80, width=2)
        for j in range(30):
            q = j * n * k / 30
            t = 7 if j % 5 else 13
            d.line((at - t, q, at + t, q), fill=95, width=2)
            d.line((q, at - t, q, at + t), fill=95, width=2)
    # Little crosses where somebody has sounded how deep it is.
    for _ in range(26):
        a, b = r.uniform(20, n * k - 20, 2)
        for s in (-1, 1):
            d.line((a - 6, b - 6 * s, a + 6, b + 6 * s), fill=100, width=2)
    drawn = np.asarray(im.resize((n, n), Image.LANCZOS)).astype(np.float32) / 255 * (1 - dry)
    paper = 1 + 0.09 * cloudy((n, n), 60, 24) + 0.05 * cloudy((n, n), 5, 25) + 0.03 * cloudy((n, n), 1, 26)
    out = hexed('#123f4b') * paper[..., None]
    out = out * (1 + 0.16 * dry[..., None])
    return out + (hexed('#5fa3a5') - out) * np.clip(0.42 * drawn + 0.52 * coast, 0, 1)[..., None]



# ---- Bazaar

def printed(n, draw, soft=0.0, over=3):
    """What [draw] puts on a cloth that goes on for ever, from 0 to 1. It is given a
    pen, and how many points there are to a whole width."""
    im = Image.new('L', (n * over, n * over), 0)
    draw(ImageDraw.Draw(im), n * over)
    a = np.asarray(im.resize((n, n), Image.LANCZOS)).astype(np.float32) / 255
    return gaussian_filter(a, soft, mode='wrap') if soft else a


def petal(pen, x, y, way, near, far, wide, fill, blunt=0.75):
    """A petal that points [way], in degrees, from [near] to [far] off (x, y)."""
    c, s = math.cos(math.radians(way)), math.sin(math.radians(way))
    t = np.linspace(0, 1, 18)
    half = wide / 2 * np.sin(math.pi * t ** blunt)
    u = near + (far - near) * t
    line = np.concatenate([np.stack([u, half], 1), np.stack([u, -half], 1)[::-1]])
    pen.polygon([(x + a * c - b * s, y + a * s + b * c) for a, b in line], fill=fill)


def everywhere(n, columns, rows):
    """Where the flowers of a cloth are, every other row between those of the last,
    and once more beyond each edge."""
    for j in range(-1, rows + 1):
        for i in range(-1, columns + 1):
            yield (i + 0.5 * (j % 2)) * n / columns, j * n / rows, j % rows


def cloth(n=1024):
    """Cotton printed by hand, with a block for each colour."""
    columns, rows = 8, 10

    def flowers(pen, m):
        a = m / columns
        for x, y, _ in everywhere(m, columns, rows):
            for k in range(6):
                petal(pen, x, y, 60 * k, 0.055 * a, 0.29 * a, 0.125 * a, 255)

    def sprigs(pen, m):
        a = m / columns
        for x, y, _ in everywhere(m, columns, rows):
            pen.ellipse((x - 0.052 * a, y - 0.052 * a, x + 0.052 * a, y + 0.052 * a), fill=255)
            for s in (-1, 1):
                petal(pen, x + 0.5 * a, y, 90 * s, 0.03 * a, 0.17 * a, 0.075 * a, 235)
            for k in range(6):
                w = math.radians(60 * k + 30)
                u, v, r = x + 0.27 * a * math.cos(w), y + 0.27 * a * math.sin(w), 0.02 * a
                pen.ellipse((u - r, v - r, u + r, v + r), fill=215)

    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    # Neither colour is quite as thick everywhere.
    thin = 0.9 + 0.35 * cloudy((n, n), 40, 41) + 0.16 * cloudy((n, n), 3, 42)
    out = np.broadcast_to(hexed('#7a1546'), (n, n, 3)).copy()
    out += (hexed('#8f2459') - out) * np.clip(printed(n, flowers, 0.6) * thin, 0, 1)[..., None]
    out += (hexed('#a9446d') - out) * np.clip(printed(n, sprigs, 0.6) * thin * 0.9, 0, 1)[..., None]
    threads = n / 4
    weave = np.sin(x * math.tau * threads / n) * np.sin(y * math.tau * threads / n)
    worn = 1 + 0.10 * cloudy((n, n), 90, 43) + 0.05 * cloudy((n, n), (1.0, 14), 44) + 0.05 * cloudy((n, n), (14, 1.0), 45) + 0.025 * weave
    return out * worn[..., None]


def flags(n=1024):
    """The floor of a covered market, where many have walked."""
    rows = columns = 6
    a = n / rows
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x_, y_ = x + 2.4 * cloudy((n, n), 9, 51) + 1.5 * cloudy((n, n), 3, 52), y + 2.4 * cloudy((n, n), 9, 53) + 1.5 * cloudy((n, n), 3, 54)
    j = np.floor(y_ / a).astype(int)
    u = x_ / a + 0.5 * (j % 2)
    i = np.floor(u).astype(int)
    p, q = (u - i) * a, y_ - j * a
    # How far it is to the edge of a flag, whose corners are round.
    r = 0.1 * a
    dx, dy = np.maximum(np.abs(p - a / 2) - a / 2 + r, 0), np.maximum(np.abs(q - a / 2) - a / 2 + r, 0)
    inside = np.maximum(np.abs(p - a / 2), np.abs(q - a / 2)) - a / 2 + r
    far = r - np.where((dx > 0) & (dy > 0), np.hypot(dx, dy), inside)
    g = np.random.default_rng(9)
    tone = g.uniform(0.86, 1.1, (rows, columns))[j % rows, i % columns]
    warm = g.uniform(-0.035, 0.035, (rows, columns))[j % rows, i % columns]
    grain = 1 + 0.10 * cloudy((n, n), 34, 55) + 0.09 * cloudy((n, n), 7, 56) + 0.06 * cloudy((n, n), 1.2, 57)
    out = hexed('#664737') * (tone * grain)[..., None] * (1 + warm[..., None] * np.array([1, 0, -1]))
    # Hollow in the middle, and light where the edge is seen from the upper left.
    out *= (1 - 0.16 * np.exp(-(far / (0.1 * a)) ** 2))[..., None]
    lit = np.clip(1 - np.abs(far - 0.055 * a) / (0.02 * a), 0, 1) * np.where((p < a / 2) & (q < a * 0.7) | (q < 0.15 * a), 1, 0)
    out *= (1 + 0.16 * gaussian_filter(lit.astype(np.float32), 0.7, mode='wrap'))[..., None]
    joint = np.clip(1.15 - far / (0.025 * a), 0, 1)[..., None]
    return out + (hexed('#2b1c18') - out) * 0.92 * joint


def lacquer():
    """What the traders' trays are of."""
    return boards(384, 1, '#3f1530', None, 12, lengths=1, rough=1.15)


def damask(n=768):
    """A cloth that has its pattern woven into it: leaves within leaves."""
    columns, rows = 5, 6

    def leaves(pen, m):
        a, b = m / columns, m / rows
        for x, y, _ in everywhere(m, columns, rows):
            for f, tone in ((1.0, 255), (0.9, 0), (0.7, 175), (0.36, 60)):
                petal(pen, x, y - b * 0.98 * f, 90, 0, 1.96 * b * f, 0.98 * a * f, tone, 1.0)
            for k in range(8):
                petal(pen, x, y, 45 * k, 0.02 * a, 0.12 * a, 0.05 * a, 255)

    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    a = printed(n, leaves, 0.8)
    threads = n / 4
    weave = 0.03 * np.sin(x * math.tau * threads / n) + 0.02 * np.sin(y * math.tau * threads / n)
    out = np.broadcast_to(hexed('#3d1130'), (n, n, 3)) + (hexed('#5a2145') - hexed('#3d1130')) * (a * (0.72 + 0.2 * cloudy((n, n), 50, 61)))[..., None]
    return out * (1 + weave + 0.08 * cloudy((n, n), 60, 62) + 0.04 * cloudy((n, n), (1, 9), 63))[..., None]
