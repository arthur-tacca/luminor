"""What is behind the robots, and what the flat parts of the pictures are
painted with. Nothing here needs Blender."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def oklch(light, chroma, hue):
    """A colour by how light and how strong it looks, and its hue in degrees."""
    a, b = chroma * math.cos(math.radians(hue)), chroma * math.sin(math.radians(hue))
    l_, m_, s_ = light + 0.3963377774 * a + 0.2158037573 * b, light - 0.1055613458 * a - 0.0638541728 * b, light - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    lin = (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
           -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    def gamma(c):
        c = min(1, max(0, c))
        return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return np.array([gamma(c) for c in lin], np.float32)


def hexed(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def as_hex(c):
    return '#' + ''.join(f'{int(round(float(x) * 255)):02x}' for x in c)


def field(w, h):
    """x and y of every point of a picture, from 0 to 1 across its width."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return (x + 0.5) / w, (y + 0.5) / w


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if np.ndim(t) == 2:
        t = t[..., None]
    return a * (1 - t) + b * t


def drawn(w, h, draw, over=4):
    """A mask of lines and shapes, from [draw], which is given a pen and how
    much larger than the picture it draws."""
    im = Image.new('L', (w * over, h * over), 0)
    draw(ImageDraw.Draw(im), over)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def blurred(mask, radius):
    im = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), 'L').filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(im).astype(np.float32) / 255


def over(ground, a):
    """[a], whose colours are dimmed by how clear it is, laid over [ground]."""
    return ground * (1 - a[..., 3:]) + a[..., :3]


def lighten(ground, light):
    """Light laid over what is there. It never goes past white."""
    return 1 - (1 - np.clip(ground, 0, 1)) * (1 - np.clip(light, 0, 1))


# ---- the grounds of the robots: dark, and none of them a colour of the game

# Each a hue, how strong it is and how light, all of them dark.
GROUNDS = {
    'pip': (208, 0.09, 0.36), 'tin': (338, 0.1, 0.36), 'telly': (288, 0.11, 0.37), 'kit': (315, 0.12, 0.43),
    'cosmo': (262, 0.1, 0.33), 'brick': (222, 0.045, 0.42), 'lumi': (236, 0.095, 0.38), 'buzz': (2, 0.1, 0.34),
    'hoot': (280, 0.03, 0.4), 'pup': (42, 0.075, 0.36), 'regina': (112, 0.065, 0.38), 'octo': (72, 0.08, 0.38),
}

# What there is in the place of any where one of the resources is purple.
NOT_PURPLE = {'telly': (250, 0.03, 0.46), 'kit': (20, 0.05, 0.42)}


def behind(name, size, middle=(0.5, 0.45), seed=0):
    """The ground a robot is on: brightest behind its head, with a few rings
    and points of light, as on a screen in a cockpit."""
    hue, strong, light = GROUNDS[name]
    x, y = field(size, size)
    d = np.hypot(x - middle[0], y - middle[1])
    near, far = oklch(light + 0.13, strong, hue), oklch(light - 0.13, strong * 0.55, hue)
    a = mix(near[None, None], far[None, None], smooth(0.0, 0.62, d))
    line = oklch(light + 0.3, strong * 0.9, hue)

    def rings(pen, k):
        cx, cy = middle[0] * size * k, middle[1] * size * k
        for i, r in enumerate((0.335, 0.425, 0.52, 0.62)):
            rr, w = r * size * k, max(1, round(size * k * (0.007 if i % 2 else 0.004)))
            # Broken here and there, each in its own places.
            start = (seed * 47 + i * 83) % 360
            for begin, end in ((0, 100), (112, 196), (214, 345)):
                pen.arc((cx - rr, cy - rr, cx + rr, cy + rr), start + begin, start + end, fill=150 if i % 2 else 210, width=w)

    a = mix(a, line[None, None], drawn(size, size, rings) * 0.34)
    r = np.random.default_rng(seed + 11)
    dots = np.zeros((size, size), np.float32)
    for _ in range(26):
        px, py = (r.random(2) * size).astype(int)
        dots[py, px] = r.uniform(0.4, 1)
    dots = blurred(dots, size / 260) * 7
    return lighten(a, dots[..., None] * oklch(0.86, 0.05, hue) * 0.5)


def placed(a, canvas, size, at):
    """[a] made [size] across and laid on an empty canvas with its corner [at],
    where it may go over the edge."""
    w, h = canvas
    im = [Image.fromarray(a[..., i]).resize((size, size), Image.LANCZOS) for i in range(4)]
    small = np.clip(np.dstack([np.asarray(i) for i in im]), 0, 1)
    big = np.zeros((h, w, 4), np.float32)
    x0, y0 = max(0, at[0]), max(0, at[1])
    x1, y1 = min(w, at[0] + size), min(h, at[1] + size)
    big[y0:y1, x0:x1] = small[y0 - at[1]:y1 - at[1], x0 - at[0]:x1 - at[0]]
    return big


def traces(w, h, seed, count=9, pitch=0.075):
    """Fine lines like those on a board: along, across and aslant, each with a
    ring at its end."""
    r = np.random.default_rng(seed)

    def lines(pen, k):
        unit = pitch * w * k
        thick = max(1, round(w * k * 0.007))
        for _ in range(count):
            x, y = round(r.random() / pitch) * unit, round(r.random() * h / w / pitch) * unit
            way = r.integers(0, 8)
            for _ in range(r.integers(2, 5)):
                dx, dy = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)][way]
                n = r.integers(2, 6)
                nx, ny = x + dx * n * unit, y + dy * n * unit
                pen.line((x, y, nx, ny), fill=255, width=thick)
                x, y = nx, ny
                way = (way + r.choice((-1, 1))) % 8
            e = unit * 0.3
            pen.ellipse((x - e, y - e, x + e, y + e), fill=0, outline=255, width=thick)

    return drawn(w, h, lines, 3)
