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


def walnut():
    """What the crew's boards are of."""
    return boards(384, 1, '#442c1e', None, 8, lengths=1, rough=1.5)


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

