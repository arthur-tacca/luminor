"""What is on the fronts of Bazaar's cards. It grows with the tier: first the tools
of the trade, on a printed cloth, then how the goods travel, and then where the
road leads. All of it is seen in the light of a resource: that is the colour of
the cloth, of the air and of the sand.

A picture is as it is in `voyage.py`, which has what makes the sky and the camera.
"""
import baskets
import voyage
from galleon import palm
from sculpt import *
from voyage import HERE, HIGH, LENS, daylight, framed, heavens, sea, sun

FINE = 0.012


class Tone:
    """The light of a resource."""

    def __init__(self, kind):
        self.kind = kind
        # The cloth and what is printed on it, the sky from high up down to the horizon,
        # a cloud, the sand where the sun is on it and where it is not, the water, what is
        # dyed, stone, and the sun.
        self.cloth, self.ink, self.high, self.mid, self.low, self.cloud, self.sand, self.shade, self.sea, self.dyed, self.stone, self.sun = {
            'white': ('#d6cac0', '#a58d8b', '#aeb0c2', '#d5d0d6', '#fbf1e2', '#fffaf2', '#f0e5d4', '#a99c98', '#93a2ab', '#efe8dc', '#e4dacb', '#fff6e4'),
            'blue': ('#2850c6', '#86a6f6', '#0f2f9c', '#2f62de', '#b4ceff', '#dce7ff', '#a3b6ee', '#2f4aa8', '#1239a4', '#2b5ce4', '#b2c0ea', '#ffffff'),
            'green': ('#2b8748', '#93d898', '#0b5a3a', '#2f9a5a', '#d0eeb0', '#e8f8d4', '#c9dd90', '#3f8547', '#0f6d4c', '#27994a', '#c6d3a0', '#fdffe2'),
            'red': ('#b4212e', '#f49783', '#650e25', '#c4302d', '#ffb470', '#ffd3a2', '#f49e62', '#8f2228', '#7c1722', '#d2242f', '#e2a480', '#ffe6b4'),
            'black': ('#322f39', '#878194', '#08070e', '#1d1b29', '#524e66', '#605c74', '#5f5b72', '#211f2b', '#12111b', '#2b2932', '#6a6679', '#e9e6ff'),
        }[kind]
        # Its spice, where it is dark and where it is light.
        self.spice = {'white': ('#d3dae4', '#ffffff'), 'blue': ('#1428b4', '#4a78ff'), 'green': ('#2f7f24', '#8ccc55'), 'red': ('#a80a12', '#f0402a'), 'black': ('#100e10', '#48403d')}[kind]


KINDS = voyage.KINDS


# ---- the first tier: on a cloth

def print_(w=900, h=1600):
    """What is printed on it with a block of wood: a flower, again and again."""
    k = 2
    im = Image.new('L', (w * k, h * k), 0)
    d = ImageDraw.Draw(im)
    step = w * k / 6.5
    dot = lambda x, y, r: d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    for j in range(-1, int(h * k / (step * 0.55)) + 2):
        for i in range(-1, 8):
            x, y = (i + 0.5 * (j % 2)) * step, j * step * 0.55
            for q in range(8):
                a = TAU * q / 8
                dot(x + 0.115 * step * math.cos(a), y + 0.115 * step * math.sin(a), 0.05 * step)
            d.ellipse((x - 0.062 * step, y - 0.062 * step, x + 0.062 * step, y + 0.062 * step), outline=255, width=round(0.02 * step))
            for s in (-1, 1):
                a, b = (x + s * 0.5 * step * 0.62, y), (x + s * 0.5 * step, y)
                d.line((*a, *b), fill=255, width=round(0.014 * step))
                dot(*a, 0.022 * step)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def on_cloth(t, tilt=24, z=0.7, far=1.2, back=1.0):
    """A cloth that things stand on, and that hangs down behind them. The point (0, 0, z)
    is seen at [HERE], from [far] away."""
    high = far * 2 * HIGH
    # From the upper left, but from before it, as it stands up.
    world('#e8eeff', '#c9ab88', 0.62)
    daylight(t, 2.9, (0.55, 0.62, -0.85), 9)
    im = print_()
    h, w = im.shape
    # Along it: over the floor, round the bend and up.
    r, front = 0.8, -3.2
    long, bend = back - r - front, r * math.pi / 2
    s = np.linspace(0, long + bend + 4.0, 760)
    a = np.clip((s - long) / r, 0, math.pi / 2)
    y = front + np.minimum(s, long) + r * np.sin(a)
    up = r * (1 - np.cos(a)) + np.maximum(0, s - long - bend)
    x = np.linspace(-2.3, 2.3, 520)
    xx, yy, zz = np.repeat(x[None], len(s), 0), np.repeat(y[:, None], len(x), 1), np.repeat(up[:, None], len(x), 1)
    hangs = np.clip((zz - 0.1) / 1.2, 0, 1)
    yy = yy + hangs * (0.055 * np.sin(xx * 5.2 + 0.7) + 0.03 * np.sin(xx * 11 + 2))
    zz = zz + 0.012 * rough_field(760, 260, 3)[:, :520] * (1 - hangs)
    u = ((xx / 4.6 + 0.5) * (w - 1)).astype(int)
    v = (((s / 4.6 * w) % h)[:, None] * np.ones(len(x))).astype(int) % h
    much = im[v, u][..., None] * (0.27 if t.kind != 'white' else 0.36)
    base, ink = lin(t.cloth), lin(t.ink)
    tone = base * (1 - much) + ink * much
    net(np.stack([xx, yy, zz], -1), tone, toned(0.92, 0.0, (90, 0.12)))
    away = high * LENS / 36
    q = math.radians(tilt)
    c = camera((0, -away * math.cos(q), z + away * math.sin(q)), (0, 0, z), lens=LENS, up='Y')
    c.data.shift_x, c.data.shift_y = -HERE[0] / (2 * HIGH), -HERE[1] / (2 * HIGH)
    return c


def spice(t, fine=30):
    return mat('spice', lambda: grained(*t.spice, (fine,) * 3, 0.5, 0.85, spread=(0.3, 0.72), deep=0.014))


def heap(r, high, m, at, seed=1, grit=0.03, blunt=0.16, n=200):
    """A heap that comes to a point, as wide as a circle of [r]."""
    ax = np.linspace(-r, r, n)
    u, v = np.meshgrid(ax, ax[::-1])
    far = np.hypot(u, v) / r
    z = high * ((1 - np.clip(far, 0, 1)) - blunt * np.exp(-(far / 0.16) ** 2))
    z = z + rough_field(n, n / 7, seed) * grit * np.clip((1 - far) * 5, 0, 1)
    return relief(z, r, m, at, keep=far < 0.995)


def spilt(t, x, y):
    """A little of it that has gone over the rim."""
    r = random.Random(3)
    heap(0.2, 0.08, spice(t), (x, y, 0), 5, 0.02, 0.1)
    laid(ball(1, (0, 0, -9), spice(t)), [((x + r.gauss(0, 0.2), y + r.gauss(0, 0.08), 0.01), (0, 0, 0), r.uniform(0.014, 0.032)) for _ in range(70)])


def enamel(t):
    """What is of the colour of the card on things of brass and wood."""
    return mat('enamel', lambda: paint({'white': '#f4efe6', 'black': '#26242c'}.get(t.kind, t.dyed), rough=0.16, coat=0.9))


def mortar(t):
    on_cloth(t, 24, 0.9, 1.26)
    m, deep = brass('#efb041', 0.24), brass('#b87a22', 0.32)
    line = [(0.0, 0.0), (0.42, 0.0), (0.45, 0.03), (0.45, 0.09), (0.4, 0.14), (0.29, 0.19), (0.26, 0.25), (0.29, 0.31), (0.44, 0.42), (0.52, 0.6), (0.55, 0.82), (0.57, 0.98), (0.68, 1.08), (0.7, 1.12),
            (0.68, 1.15), (0.6, 1.13), (0.53, 1.02), (0.5, 0.82), (0.3, 0.6), (0.0, 0.55)]
    lathe(line, (0, 0, 0), m)
    lathe([(0.51, 0.61), (0.55, 0.62), (0.572, 0.72), (0.578, 0.83), (0.54, 0.85)], (0, 0, 0), enamel(t))
    for z, r in ((0.6, 0.535), (0.86, 0.578)):
        ring(r, 0.022, (0, 0, z), deep)
    for s in (-1, 1):
        rod(0.05, 0.16, (s * 0.62, 0, 0.73), m, (0, 90, 0))
        ball(0.095, (s * 0.73, 0, 0.73), m)
    for i in range(16):
        a = TAU * (i + 0.5) / 16
        ball(0.026, (0.565 * math.cos(a), 0.565 * math.sin(a), 0.725), brass('#ffd36e', 0.2))
    heap(0.51, 0.24, spice(t), (0, 0, 0.93), 2, blunt=0.1)
    stick = [(0, 0), (0.1, 0.01), (0.14, 0.07), (0.145, 0.16), (0.1, 0.27), (0.07, 0.34), (0.095, 0.37), (0.065, 0.41), (0.058, 0.75), (0.068, 1.0), (0.1, 1.03), (0.068, 1.07), (0.1, 1.15), (0.115, 1.24), (0.085, 1.33), (0, 1.36)]
    lathe(stick, (0.0, 0.02, 0.84), m, (-6, 31, 0))
    spilt(t, 0.3, -0.62)


def scales(t):
    on_cloth(t, 15, 0.98, 1.2)
    m, deep = brass('#efb041', 0.24), brass('#b87a22', 0.32)
    lathe([(0, 0), (0.46, 0), (0.5, 0.03), (0.47, 0.09), (0.27, 0.15), (0.13, 0.22), (0.085, 0.32), (0.135, 0.4), (0.085, 0.48), (0.068, 0.92), (0.125, 1.0), (0.07, 1.08), (0.064, 1.5), (0.115, 1.58), (0.075, 1.66), (0, 1.68)], (0, 0, 0), m)
    lathe([(0.29, 0.14), (0.45, 0.095), (0.47, 0.115), (0.3, 0.165)], (0, 0, 0), enamel(t))
    solid(star(8, 0.17, 0.085), 0.05, (0, 0.025, 1.82), m, 0.012, (90, 0, 0))
    lean, half = math.radians(8), 0.72
    x_, z_ = half * math.cos(lean), half * math.sin(lean)
    top = 1.5
    bits = [strands([[(-x_, 0, top + z_, 0.8), (-x_ * 0.55, 0, top + z_ * 0.55 + 0.08, 1.1), (0, 0, top + 0.04, 1.6), (x_ * 0.55, 0, top - z_ * 0.55 + 0.08, 1.1), (x_, 0, top - z_, 0.8)]], m, 0.052)]
    for x, z, full in ((-x_, top + z_, False), (x_, top - z_, True)):
        bits.append(ball(0.07, (x, 0, z), m))
        low = z - 0.78
        for i in range(3):
            a = math.radians(90 + 120 * i)
            foot = (x + 0.375 * math.cos(a), 0.375 * math.sin(a), low + 0.12)
            bits.append(strands([[(x, 0, z - 0.03), foot]], deep, 0.019, smooth=False))
            bits.append(ball(0.034, foot, m))
        bits.append(lathe([(0, 0), (0.22, 0.014), (0.35, 0.08), (0.4, 0.14), (0.415, 0.148), (0.4, 0.16), (0.34, 0.11), (0.21, 0.04), (0, 0.026)], (x, 0, low), m))
        if full:
            bits.append(heap(0.37, 0.42, spice(t), (x, 0, low + 0.09), 3, 0.025, 0.12))
        else:
            for dx, dy, s in ((-0.12, 0.06, 1.35), (0.17, -0.05, 0.95)):
                w = [(0, 0), (0.1, 0), (0.105, 0.02), (0.1, 0.15), (0.075, 0.18), (0.035, 0.19), (0.03, 0.215), (0.05, 0.245), (0.03, 0.28), (0, 0.285)]
                bits.append(lathe([(a * s, b * s) for a, b in w], (x + dx, dy, low + 0.035), deep, steps=40))
    group(bits, (0, 0, 0), (0, 0, 43))


def burlap():
    return mat('burlap', lambda: painted_clay(0.92, 0.0, 0.55, 0.25, (110, 0.35)))


def sack(t):
    on_cloth(t, 27, 0.8, 1.16)
    jute, deep = '#c9a164', '#8a6230'
    c = Clay(jute)
    c.add(lump((0, 0, 0.42), (0.66, 0.6, 0.46)), jute)
    c.add(also(limb([(0, 0, 0.16), (0.02, 0, 0.55), (0, 0, 0.98)], [0.5, 0.57, 0.5]), side((0, 0, 1.03), (0, 0, 1))), jute, 0.12)
    c.cut(lump((0, 0, 1.46), (0.45, 0.45, 0.6)), deep, 0.04)
    # What hangs together there falls in folds.
    c.worked(lambda p: 0.022 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 13 + 3 * rough(p, 1.6, 2)) * np.clip((p[:, 2] - 0.2) / 0.6, 0, 1) + 0.03 * rough(p, 2.2, 5))
    c.add([limb([(0.5 * (1 + 0.03 * math.sin(5 * a + i)) * math.cos(a), 0.5 * (1 + 0.03 * math.sin(5 * a + i)) * math.sin(a), 1.0 + 0.09 * i + 0.022 * math.sin(4 * a + 2 * i)) for a in np.linspace(0, TAU, 40)], 0.078) for i in range(2)], jute, 0.02)
    # Two stripes of the colour of the card are woven into it.
    ink = lin({'white': '#8c5a72'}.get(t.kind, t.dyed))

    def woven(p, was, out):
        z = p[:, 2] + 0.02 * np.sin(p[:, 0] * 5)
        k = np.clip((0.045 - np.abs(z - 0.62)) / 0.012, 0, 1) + np.clip((0.018 - np.abs(z - 0.52)) / 0.01, 0, 1) + np.clip((0.018 - np.abs(z - 0.72)) / 0.01, 0, 1)
        return was + (ink - was) * np.clip(k, 0, 1)[:, None] * 0.92
    c.dyed(woven)
    c.mesh(burlap(), FINE)
    heap(0.5, 0.52, spice(t), (0, 0, 0.98), 4, 0.03, 0.12)
    baskets.scoop((0.2, -0.16, 1.36), (0, -38, -28), 0.62)
    spilt(t, 0.22, -0.74)


def abacus(t):
    on_cloth(t, 16, 0.88, 1.22)
    dark = wood(4, '#4e2715', '#8d5230', 'z', 0.35, 0.4)
    across_ = wood(5, '#4e2715', '#8d5230', 'x', 0.35, 0.4)
    wide, tall, rows = 1.16, 1.62, 7
    bits = []
    for s in (-1, 1):
        bits.append(box((0.11, 0.17, tall + 0.16), (s * (wide / 2 + 0.03), 0, tall / 2), dark, 0.03))
        bits.append(box((wide + 0.3, 0.19, 0.12), (0, 0, tall / 2 + s * tall / 2), across_, 0.035))
        for q in (-1, 1):
            bits.append(ball(0.04, (s * (wide / 2 + 0.03), -0.1, tall / 2 + q * tall / 2), brass(), scale=(1, 0.5, 1)))
    of = [mat('bead', lambda: paint({'white': '#fbf8f1', 'black': '#2a2830'}.get(t.kind, t.dyed), rough=0.2, coat=0.8)),
          mat('other', lambda: paint({'white': '#8c5a72', 'black': '#d8cfe0'}.get(t.kind, '#f2e4c6'), rough=0.25, coat=0.7))]
    r = 0.103
    bead = [(0.02, -0.062), (0.055, -0.06), (r * 0.85, -0.03), (r, 0.0), (r * 0.85, 0.03), (0.055, 0.06), (0.02, 0.062)]
    made = [lathe(bead, (0, 0, -9), m, steps=40) for m in of]
    pushed = [3, 6, 2, 5, 7, 1, 4]
    for j in range(rows):
        z = 0.16 + (tall - 0.32) * j / (rows - 1)
        bits.append(rod(0.014, wide, (0, 0, z), brass('#d9a03a', 0.3), (0, 90, 0)))
        n = 7
        for i in range(n):
            left = i < pushed[j]
            x = -wide / 2 + 0.09 + i * 0.128 if left else wide / 2 - 0.09 - (n - 1 - i) * 0.128
            bits += laid(made[1 if i == 3 else 0], [((x, 0, z), (0, math.pi / 2, 0), 1.0)])
    group(bits, (0, 0, 0.06), (-13, 0, -14), 0.98)
    # What it leans on: a bolt of cloth.
    rod(0.2, 1.1, (0.1, 0.52, 0.2), paint({'white': '#c9baa9'}.get(t.kind, t.dyed), rough=0.8, coat=0), (0, 90, -14), 0.03)


# ---- the second tier: on the way

def dunes(t, z=0.0, high=0.5, near=-6.0, reach=46.0, seed=0, spread_=0.75, size=1.0):
    """Sand as far as the horizon, with a sharp crest on every hill and ripples from
    the wind."""
    u = np.linspace(0, 1, 460)
    y = near + (reach - near) * u ** 2.2
    x = np.linspace(-1, 1, 420)
    yy = np.repeat(y[:, None], len(x), 1)
    xx = x[None] * (3.2 + (yy - near) * spread_)
    h = 0
    slope = lambda a, k: np.clip(a, 0, 1) ** k
    for i, (long, amp, way) in enumerate(((9.0, 1.0, 62), (5.2, 0.55, 28), (3.1, 0.2, 80))):
        w = math.radians(way)
        q = (xx * math.sin(w) + yy * math.cos(w)) / (long * size) + 0.37 * seed + i * 0.61 + 0.16 * np.sin((xx * 0.5 + yy * 0.27) / size + i + seed)
        f = q % 1
        # Slowly up on the side that the wind comes from, and steeply down on the other.
        h = h + amp * np.where(f < 0.72, slope(np.sin(f / 0.72 * math.pi / 2), 1.6), slope(np.cos((f - 0.72) / 0.28 * math.pi / 2), 1.1))
    h = z + high * (h - 0.9) * np.clip(0.25 + (yy - near) / 9, 0, 1.6)
    ripple = 0.5 + 0.5 * np.sin((yy * 1.0 + 0.35 * xx + 0.12 * np.sin(xx * 3.1) + 0.1 * np.sin(yy * 2.3)) * 26)
    fade = np.clip(1.2 - (yy - near) / 9, 0, 1)
    h = h + 0.006 * ripple * fade
    tone = lin(t.sand) * (1 + 0.1 * (ripple - 0.5) * fade)[..., None]
    # What is far away is paler.
    air = np.clip((yy - 8) / (reach - 8), 0, 1)[..., None] * 0.75
    tone = tone * (1 - air) + lin(t.low) * air
    return net(np.stack([xx, yy, h], -1), tone, mat('sand', lambda: toned(0.95, 0.0, (55, 0.12))))


def evening(t, seed=1, clouds=0.45, way=(0.8, 0.5, -0.55), power=3.4):
    heavens(t, seed, clouds)
    daylight(t, power * {'white': 0.72}.get(t.kind, 1), way, 4)


def hide(rough_=0.6):
    return mat(f'hide{rough_}', lambda: painted_clay(rough_, 0.1, 0.5, 0.2, (40, 0.12)))


def pattern(tone, pale, x0, x1, step=0.105):
    """Stripes across and a row of diamonds between them."""
    a, b = lin(tone), lin(pale)

    def do(p, was, out):
        q = (p[:, 0] - x0) / (x1 - x0)
        edge = np.minimum(q, 1 - q)
        v = np.where(np.abs(out[:, 2]) > 0.75, p[:, 1], p[:, 2])
        k = np.clip((0.05 - np.abs(edge - 0.1)) / 0.02, 0, 1) + np.clip((0.02 - np.abs(edge - 0.2)) / 0.01, 0, 1)
        d = np.abs(v / step % 1 - 0.5) + np.abs(q - 0.5) * (x1 - x0) / step * 0.6
        k = k + np.clip((0.46 - d) / 0.05, 0, 1) - np.clip((0.24 - d) / 0.05, 0, 1)
        k = k * np.clip(1 - np.linalg.norm(was - a, axis=1) / 0.03, 0, 1)
        return was + (b - was) * np.clip(k, 0, 1)[:, None]
    return do


# What goes with the colour of a card on the cloths of the beasts.
BESIDE = {'white': '#8c4a6e', 'blue': '#ffe9c2', 'green': '#fff0c4', 'red': '#ffdf9c', 'black': '#d9b45e'}


def dromedary(t, step=1.0, load=True, fine=1.0):
    """A camel that walks along x, with what is to be sold on its back."""
    fur, pale, dark_ = {'black': ('#8d7660', '#c4ae94', '#2a1c14')}.get(t.kind, ('#c98f4f', '#efd3a2', '#4c2c16'))
    c = Clay(fur)
    c.add(lump((0, 0, 0.99), (0.47, 0.235, 0.25)), fur)
    c.add(lump((0.3, 0, 0.95), (0.23, 0.205, 0.26)), fur, 0.1)
    c.add(lump((-0.33, 0, 1.0), (0.21, 0.2, 0.22)), fur, 0.1)
    c.add(limb([(-0.03, 0, 1.1), (-0.02, 0, 1.3), (0.0, 0, 1.44)], [0.24, 0.17, 0.085]), fur, 0.12)
    c.add(limb([(0.42, 0, 0.98), (0.63, 0, 0.87), (0.79, 0, 1.0), (0.85, 0, 1.24), (0.83, 0, 1.46)], [0.2, 0.145, 0.12, 0.105, 0.11]), fur, 0.08)
    c.add(limb([(0.82, 0, 1.52), (1.0, 0, 1.52), (1.16, 0, 1.43)], [0.135, 0.112, 0.09]), fur, 0.05)
    c.add(lump((1.18, 0, 1.4), (0.095, 0.088, 0.08)), pale, 0.04, 0.07)
    c.cut(limb([(1.08, -0.09, 1.385), (1.24, -0.05, 1.37), (1.27, 0, 1.37), (1.24, 0.05, 1.37), (1.08, 0.09, 1.385)], 0.009), dark_, 0.02)
    c.dye(limb([(0.72, 0, 0.8), (0.9, 0, 0.92), (0.97, 0, 1.2)], [0.05, 0.06, 0.05]), pale, 0.06, 0.7)
    for s in (-1, 1):
        c.add(leaf((0.76, s * 0.09, 1.6), 0.17, 0.055, 0.035, (s * -28, -26, 0)), fur, 0.02)
        c.add(lump((0.97, s * 0.085, 1.6), (0.065, 0.045, 0.04)), fur, 0.03)
        c.cut(lump((1.225, s * 0.045, 1.455), (0.022, 0.018, 0.012)), dark_, 0.012)
        for x, y0, bend, go in ((0.3, 0.115, 0.02, s * step), (-0.35, 0.12, -0.07, -s * step)):
            fx = x + 0.13 * go
            c.add(limb([(x, s * y0, 0.9), (x + 0.05 * go + bend * 0.4, s * y0, 0.5), (fx + (0.05 if bend < 0 else 0), s * y0, 0.28), (fx, s * y0, 0.07)], [0.135 if x > 0 else 0.15, 0.078, 0.052, 0.05]), fur, 0.05)
            c.add(lump((x + 0.05 * go + bend * 0.4, s * y0, 0.5), 0.082), fur, 0.03)
            c.add(lump((fx + 0.03, s * y0, 0.04), (0.105, 0.085, 0.05)), pale, 0.03)
    c.add(limb([(-0.53, 0, 1.05), (-0.61, 0, 0.88), (-0.6, 0, 0.66)], [0.035, 0.026, 0.024]), fur, 0.02)
    c.add(lump((-0.6, 0, 0.6), (0.04, 0.035, 0.085)), dark_, 0.02)
    c.worked(lambda p: 0.007 * rough(p, 9, 2) + 0.012 * rough(p, 16, 4) * np.clip((p[:, 2] - 1.22) / 0.1, 0, 1) * (np.abs(p[:, 0]) < 0.4))
    body = c.shape()
    made = [c.mesh(hide(0.75), FINE * fine)]
    for s in (-1, 1):
        made.append(ball(0.034, (0.985, s * 0.112, 1.575), mat('beast eye', lambda: paint('#1a0f0a', rough=0.08, coat=1))))
    if not load:
        return made
    # The cloth on its back, and a bag of each side.
    red = mat('dyed', lambda: painted_clay(0.85, 0.0, 0.5, 0.2, (90, 0.12)))
    w = Clay(t.dyed)
    w.add(also(shell(body, 0.004, 0.04), block((-0.03, 0, 1.2), (0.66, 1.0, 0.86), 0.01)), t.dyed, 0.01)
    w.dyed(pattern(t.dyed, BESIDE[t.kind], -0.36, 0.3))
    made.append(w.mesh(red, FINE * fine))
    for s in (-1, 1):
        b = Clay('#b98a4e')
        b.add(block((-0.04, s * 0.34, 0.93), (0.52, 0.2, 0.36), 0.085), '#b98a4e')
        b.worked(lambda p: 0.012 * rough(p, 5, 3))
        b.dyed(pattern('#b98a4e', '#5d3a20', -0.3, 0.22, 0.09))
        made.append(b.mesh(burlap(), FINE * fine))
        # A rug, rolled up, over each of them.
        made.append(rod(0.088, 0.74, (-0.03, s * 0.29, 1.235), mat('rug', lambda: paint(BESIDE[t.kind], rough=0.8, coat=0)), (0, 90, 0), 0.02))
        for q in (-0.25, 0.2):
            made.append(rod(0.093, 0.05, (q, s * 0.29, 1.235), mat('strap', lambda: paint('#5d3a20', rough=0.7, coat=0)), (0, 90, 0), 0.01))
        for q in (-0.38, 0.32):
            made.append(rod(0.07, 0.012, (q, s * 0.29, 1.235), mat('rolled', lambda: paint(t.dyed, rough=0.8, coat=0)), (0, 90, 0)))
    # A collar with bells, and what it is led by.
    a = np.linspace(0, TAU, 25)
    hoop_ = [(0.735 + 0.155 * math.cos(q) * 0.7, 0.155 * math.sin(q), 0.965 - 0.155 * math.cos(q) * 0.72) for q in a]
    made.append(strands([hoop_], mat('strap2', lambda: paint(t.dyed, rough=0.6, coat=0.1)), 0.03))
    for q in np.linspace(-1.1, 1.1, 5):
        made.append(ball(0.036, (0.735 + 0.185 * math.cos(q) * 0.7, 0.175 * math.sin(q), 0.935 - 0.185 * math.cos(q) * 0.72), brass()))
    rein = mat('strap3', lambda: paint({'white': BESIDE['white']}.get(t.kind, t.dyed), rough=0.6, coat=0.1))
    for x, z, r, lean in ((1.1, 1.46, 0.106, 0.4), (0.92, 1.53, 0.132, 0.05)):
        made.append(strands([[(x + r * math.sin(lean) * math.cos(q), r * math.sin(q), z + r * math.cos(lean) * math.cos(q)) for q in a]], rein, 0.014))
    return made


def camel(t):
    evening(t, 3, 0.4)
    beast = dromedary(t)
    group(beast, (-0.22, 0, -1.0), (0, 0, -40), 0.85)
    dunes(t, -0.97, 0.42, near=-4.2, seed=2.3)
    # Where it stands it is level.
    c = Clay(t.sand)
    c.add(lump((0.0, 0.1, -1.32), (2.6, 1.5, 0.33)), t.sand)
    c.worked(lambda p: 0.006 * np.sin((p[:, 1] + 0.35 * p[:, 0] + 0.1 * np.sin(p[:, 0] * 3)) * 26))
    c.mesh(mat('sand', None), 0.03)
    framed(3.0, -0.12, 0.3, (0.33, HERE[1]))
    sun(t, 0.0, 0.42, 0.15)


def ripples(t, z, near=-5.0, reach=40.0, seed=1):
    return sea(t, z=z, high=0.4, near=near, reach=reach, seed=seed)


def boat(t, sail=True):
    """A river boat with one large sail, whose bow is at +x."""
    n, k = 90, 36
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(-1, 1, k), indexing='ij')
    half = 0.3 * np.sin(math.pi * np.clip(0.06 + 0.9 * u, 0, 1)) ** 0.62 * (1 - 0.25 * u ** 3)
    half[0] *= 0.7
    top = 0.3 + 0.42 * np.clip((u - 0.42) / 0.58, 0, 1) ** 2.2 + 0.16 * np.clip((0.4 - u) / 0.4, 0, 1) ** 1.6
    keel = -0.12 + 0.62 * np.clip((u - 0.72) / 0.28, 0, 1) ** 1.9 + 0.16 * np.clip((0.12 - u) / 0.12, 0, 1) ** 2
    y = half * np.sign(v) * np.abs(np.sin(v * math.pi / 2)) ** 0.8
    z = keel + (top - keel) * (1 - np.cos(v * math.pi / 2)) ** 0.9
    x = -1.0 + 2.05 * u + 0.1 * (z - 0.2) * u
    planks = np.abs(((z - keel) / (top - keel + 1e-6) * 5.0) % 1 - 0.5)
    tone = np.ones((n, k, 3)) * lin('#8a5630') * (0.72 + 0.36 * np.clip(planks / 0.12, 0, 1))[..., None]
    high = (z - keel) / (top - keel + 1e-6)
    band_ = np.clip((high - 0.8) / 0.02, 0, 1)[..., None]
    tone = tone * (1 - band_) + lin({'white': BESIDE['white']}.get(t.kind, t.dyed)) * band_
    hull_ = net(np.stack([x, y, z], -1), tone, mat('hull', lambda: toned(0.6, 0.15, (30, 0.2))))
    s = hull_.modifiers.new('thick', 'SOLIDIFY')
    s.thickness, s.offset = 0.035, -1
    pole = mat('pole', lambda: wood(3, '#5b3a20', '#a5774a', 'z', 0.5, 0.2))
    bits = [hull_]
    edge = [(x[i, j], y[i, j], z[i, j] + 0.01) for j in (0, k - 1) for i in range(0, n, 3)]
    bits.append(strands([edge[:len(edge) // 2], edge[len(edge) // 2:]], pole, 0.024))
    bits.append(box((1.5, 0.4, 0.03), (-0.1, 0, 0.12), mat('floor', lambda: wood(8, '#6b4426', '#b08050', 'x', 0.6, 0.1)), 0.005))
    if not sail:
        return bits
    bits.append(rod(0.034, 1.55, (0.12, 0, 0.8), pole, (0, 5, 0), top=0.024))
    # The yard, from low at the bow to high up behind, and what hangs from it.
    low, peak, clew = np.array([0.98, -0.02, 0.62]), np.array([-0.62, 0.06, 2.35]), np.array([-0.82, 0.12, 0.5])
    bits.append(strands([[(*low, 0.8), (*(low * 0.5 + peak * 0.5 + np.array([0.03, 0, 0.04])), 1.2), (*peak, 0.6)]], pole, 0.03))
    m = 90
    a, b = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, m), indexing='ij')
    yard = low + (peak - low) * a[..., None]
    foot = low + (clew - low) * a[..., None] + np.array([0, 0, -0.1]) * np.sin(a * math.pi)[..., None]
    # Across it, from the yard to the foot.
    p = yard * (1 - b[..., None]) + foot * b[..., None]
    p[..., 1] -= 0.34 * np.sin(math.pi * np.clip(b * 0.94 + 0.03, 0, 1)) * np.sin(math.pi * np.clip(a, 0, 1) ** 1.2) ** 0.8 + 0.02
    main, other = lin(t.dyed), lin(BESIDE[t.kind])
    # Stripes that run down along its longest side.
    k_ = np.clip((0.05 - np.abs(a - 0.8)) / 0.008, 0, 1) + np.clip((0.018 - np.abs(a - 0.71)) / 0.006, 0, 1) + np.clip((0.018 - np.abs(a - 0.89)) / 0.006, 0, 1)
    seams = 1 - 0.13 * np.clip((0.03 - np.abs(a * 9 % 1 - 0.5)) / 0.02, 0, 1)
    tone = (main * (1 - np.clip(k_, 0, 1)[..., None]) + other * np.clip(k_, 0, 1)[..., None]) * seams[..., None]
    o = net(p, tone, mat('sail', lambda: toned(0.85, 0.0, (60, 0.08))))
    q = o.modifiers.new('thick', 'SOLIDIFY')
    q.thickness = 0.01
    bits.append(o)
    rope = mat('rope', lambda: paint('#e6d3a4', rough=0.85, coat=0))
    bits.append(strands([[(0.05, 0, 1.56), (-0.95, 0.1, 0.45)], [(0.05, 0, 1.56), (1.0, 0, 0.68)], [tuple(clew), (-0.9, 0.05, 0.42)]], rope, 0.008, smooth=False))
    # What it carries.
    sack_ = mat('small sack', lambda: paint('#cfa766', rough=0.9, coat=0))
    for x_, y_, r in ((-0.62, -0.06, 0.17), (-0.36, 0.02, 0.18), (-0.1, -0.05, 0.16)):
        bits.append(ball(r, (x_, y_, 0.27), sack_, scale=(1, 0.85, 0.9)))
        bits.append(heap(r * 0.62, r * 0.6, spice(t), (x_, y_, 0.27 + r * 0.78), 2, 0.01, n=60))
    return bits


def bank(t, x, y, z, wide, seed=1, palms=3):
    """A strip of land in the water, with palms on it."""
    c = Clay(t.sand)
    c.add(lump((x, y, z - 0.12), (wide, 0.8, 0.3)), t.sand)
    c.add(lump((x + wide * 0.4, y + 0.2, z - 0.05), (wide * 0.5, 0.7, 0.34)), t.sand, 0.2)
    c.worked(lambda p: 0.03 * rough(p, 2, seed))
    c.mesh(mat('sand', lambda: toned(0.95, 0.0, (55, 0.12))), 0.03)
    r = random.Random(seed)
    for i in range(palms):
        palm((x + (i / max(1, palms - 1) - 0.35) * wide * 1.1, y + r.uniform(-0.1, 0.3), z + 0.12), r.uniform(1.0, 1.45), (r.uniform(-0.35, 0.35), 0), seed + i,
             {'white': '#8fa08a', 'blue': '#3a7f96', 'green': '#2f8f3f', 'red': '#7d6a30', 'black': '#3a4a48'}[t.kind], {'black': '#5a5262'}.get(t.kind, '#8a6238'))


def dhow(t):
    evening(t, 6, 0.6, (0.6, 0.75, -0.7), 3.2)
    group(boat(t), (-0.08, 0, -0.93), (2, -1, -36), 0.82)
    ripples(t, -0.95)
    bank(t, 1.7, 6.0, -0.95, 1.7, 3)
    bank(t, -2.6, 8.0, -0.95, 1.9, 6)
    framed(3.1, -0.04, 0.25)
    sun(t, 0.78, 0.36, 0.14)


def elephant(t):
    evening(t, 8, 0.4)
    skin, pale, dark_ = {'black': ('#5d5b69', '#8a8794', '#17161d'), 'blue': ('#7f8bb0', '#b9c2de', '#1b2140')}.get(t.kind, ('#8f8a8c', '#c3b6b2', '#2b2527'))
    c = Clay(skin)
    c.add(lump((0, 0, 1.0), (0.6, 0.42, 0.45)), skin)
    c.add(lump((-0.36, 0, 0.98), (0.34, 0.39, 0.42)), skin, 0.12)
    c.add(lump((0.74, 0, 1.22), (0.28, 0.27, 0.32)), skin, 0.12)
    c.add(both(lambda s: lump((0.76, s * 0.11, 1.42), (0.18, 0.15, 0.17))), skin, 0.08)
    c.add(limb([(0.92, 0, 1.18), (1.1, 0, 0.95), (1.15, 0, 0.66), (1.2, 0, 0.44), (1.34, 0, 0.36), (1.46, 0, 0.46), (1.46, 0, 0.6)], [0.175, 0.13, 0.1, 0.084, 0.072, 0.062, 0.056]), skin, 0.09)
    for s in (-1, 1):
        for x, go in ((0.36, s), (-0.42, -s)):
            c.add(limb([(x, s * 0.2, 0.85), (x + 0.04 * go, s * 0.21, 0.45), (x + 0.08 * go, s * 0.21, 0.12)], [0.2, 0.155, 0.15]), skin, 0.08)
            for q in (-0.6, 0.0, 0.6):
                c.add(lump((x + 0.08 * go + 0.15 * math.cos(q), s * 0.21 + 0.15 * math.sin(q), 0.045), 0.036), pale, 0.015)
        c.add(lump((0.62, s * 0.42, 1.16), (0.24, 0.045, 0.33), (0, 0, s * 38)), skin, 0.05)
        c.dye(lump((0.68, s * 0.47, 1.14), (0.15, 0.08, 0.24), (0, 0, s * 38)), pale, 0.08, 0.5)
    c.add(limb([(-0.66, 0, 1.1), (-0.76, 0, 0.85), (-0.75, 0, 0.6)], [0.05, 0.03, 0.026]), skin, 0.03)
    c.worked(lambda p: 0.012 * rough(p, 5, 3) + 0.006 * np.sin(p[:, 2] * 60) * np.clip((p[:, 0] - 0.98) / 0.1, 0, 1))
    body = c.shape()
    made = [c.mesh(hide(0.7), FINE)]
    ivory = mat('ivory', lambda: paint('#f6ecd2', rough=0.3, coat=0.5))
    for s in (-1, 1):
        made.append(strands([[(0.92, s * 0.15, 1.02, 1.2), (1.08, s * 0.2, 0.86, 1.1), (1.27, s * 0.2, 0.86, 0.85), (1.4, s * 0.18, 0.98, 0.3)]], ivory, 0.046))
        made.append(ring(0.054, 0.014, (1.12, s * 0.203, 0.861), brass(), (0, 82, 0)))
        made.append(ball(0.04, (0.95, s * 0.2, 1.27), mat('beast eye', lambda: paint('#1a0f0a', rough=0.08, coat=1))))
    # What it wears: a cloth on its back and one on its brow.
    red = mat('dyed', lambda: painted_clay(0.85, 0.0, 0.5, 0.2, (90, 0.12)))
    w = Clay(t.dyed)
    w.add(also(shell(body, 0.004, 0.045), block((-0.1, 0, 1.25), (0.8, 1.4, 1.02), 0.01)), t.dyed, 0.01)
    w.dyed(pattern(t.dyed, BESIDE[t.kind], -0.5, 0.3, 0.15))
    w.add(also(shell(body, 0.004, 0.04), lump((0.98, 0, 1.52), (0.3, 0.2, 0.36))), t.dyed, 0.01)
    made.append(w.mesh(red, FINE))
    made.append(ball(0.05, (1.045, 0, 1.31), brass()))
    # Its load, one thing on another, and a parasol over it all.
    jute = mat('small sack', lambda: paint('#cfa766', rough=0.9, coat=0))
    made.append(box((0.62, 0.62, 0.09), (-0.1, 0, 1.52), mat('seat', lambda: wood(5, '#5b3017', '#a4642f', 'x', 0.4, 0.4)), 0.03))
    for x, y in ((-0.26, -0.15), (0.06, -0.15), (-0.26, 0.15), (0.06, 0.15)):
        made.append(ball(0.17, (x, y, 1.68), jute, scale=(1, 0.95, 0.86)))
        made.append(heap(0.105, 0.11, spice(t), (x, y, 1.8), 2, 0.01, n=60))
    made.append(rod(0.02, 0.98, (-0.1, 0, 2.02), brass(), top=0.018))
    ribs, m = 10, 40
    a, q = np.meshgrid(np.arange(ribs * 8) / (ribs * 8) * TAU, np.linspace(0, 1, m), indexing='ij')
    far = 0.52 * np.sin(q * math.pi / 2 * 0.98)
    sag = 1 - 0.07 * np.abs(np.sin(a * ribs / 2)) * q
    z = 2.52 - 0.32 * q ** 2.1 - 0.03 * np.abs(np.sin(a * ribs / 2)) * q
    main, other = lin(t.dyed), lin(BESIDE[t.kind])
    k = np.clip((0.045 - np.abs(q - 0.86)) / 0.012, 0, 1)[..., None]
    tone = main * (1 - k) + other * k
    o = net(np.stack([-0.1 + far * sag * np.cos(a), far * sag * np.sin(a), z], -1), tone, mat('silk', lambda: toned(0.6, 0.1)), (True, False))
    th = o.modifiers.new('thick', 'SOLIDIFY')
    th.thickness = 0.012
    made.append(o)
    made.append(ball(0.045, (-0.1, 0, 2.55), brass()))
    edge = [(-0.1 + 0.515 * math.cos(b), 0.515 * math.sin(b), 2.2 - 0.03 * abs(math.sin(b * ribs / 2))) for b in np.linspace(0, TAU, 90)]
    fr = strands([[p, (p[0], p[1], p[2] - 0.07)] for p in edge], mat('fringe', lambda: paint(BESIDE[t.kind], rough=0.7, coat=0)), 0.011, smooth=False)
    made.append(fr)
    group(made, (-0.13, 0, -1.02), (0, 0, -52), 0.76)
    dunes(t, -0.99, 0.42, near=-4.2, seed=1.2)
    c = Clay(t.sand)
    c.add(lump((0.0, 0.1, -1.32), (2.6, 1.5, 0.33)), t.sand)
    c.worked(lambda p: 0.006 * np.sin((p[:, 1] + 0.35 * p[:, 0] + 0.1 * np.sin(p[:, 0] * 3)) * 26))
    c.mesh(mat('sand', None), 0.03)
    framed(3.0, -0.02, 0.25, (0.33, HERE[1]))
    sun(t, -0.45, 0.4, 0.15)


def woven_rug(t, w=520, h=820):
    """The picture of a rug: a border round it, and a medallion in the middle."""
    k = 2
    main, other = t.dyed, BESIDE[t.kind]
    deep = {'white': '#c9b8b4', 'blue': '#12309a', 'green': '#0f5f2c', 'red': '#7d0f1a', 'black': '#0f0e14'}[t.kind]
    im = Image.new('RGB', (w * k, h * k), other)
    d = ImageDraw.Draw(im)
    W, H = w * k, h * k
    e = lambda f: (f * W, f * W, W - f * W, H - f * W)
    d.rectangle(e(0.03), fill=deep)
    d.rectangle(e(0.17), fill=other)
    d.rectangle(e(0.195), fill=main)
    step = 0.14 * W
    n1, n2 = round((W - 0.2 * W) / step), round((H - 0.2 * W) / step)
    dia = lambda x, y, r, c: d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], fill=c)
    for i in range(n1 + 1):
        for y in (0.1 * W, H - 0.1 * W):
            x = 0.1 * W + (W - 0.2 * W) * i / n1
            dia(x, y, 0.052 * W, other), dia(x, y, 0.026 * W, main)
    for i in range(n2 + 1):
        for x in (0.1 * W, W - 0.1 * W):
            y = 0.1 * W + (H - 0.2 * W) * i / n2
            dia(x, y, 0.052 * W, other), dia(x, y, 0.026 * W, main)
    cx, cy = W / 2, H / 2
    for r, c in ((0.36, other), (0.33, deep), (0.24, other), (0.21, main), (0.09, other)):
        pts = []
        for i in range(32):
            a = TAU * i / 32
            f = r * W * (1 if i % 2 == 0 else 0.86)
            pts.append((cx + f * 0.78 * math.cos(a), cy + f * 1.25 * math.sin(a)))
        d.polygon(pts, fill=c)
    for sx in (-1, 1):
        for sy in (-1, 1):
            dia(cx + sx * 0.23 * W, cy + sy * 0.5 * W, 0.055 * W, other), dia(cx + sx * 0.23 * W, cy + sy * 0.5 * W, 0.028 * W, deep)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def carpet(t):
    """For whoever is in a hurry."""
    evening(t, 10, 0.75, (0.55, 0.7, -0.8), 3.2)
    im = woven_rug(t)
    im = np.where(im <= 0.04045, im / 12.92, ((im + 0.055) / 1.055) ** 2.4)
    n, k = 300, 190
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, k), indexing='ij')
    x = (u - 0.5) * 2.15
    y = (v - 0.5) * 1.32
    lift = lambda u, v: 0.085 * np.sin(u * TAU * 1.15 - 0.6) + 0.035 * np.sin(u * TAU * 2.1 + v * 3) + 0.13 * np.clip((u - 0.86) / 0.14, 0, 1) ** 2 - 0.12 * np.clip((0.16 - u) / 0.16, 0, 1) ** 2 + 0.05 * (v - 0.5) ** 2 * np.sin(u * 9)
    z = lift(u, v)
    tone = im[(u * (im.shape[0] - 1)).astype(int), (v * (im.shape[1] - 1)).astype(int)]
    o = net(np.stack([x, y, z], -1), tone, mat('rug', lambda: toned(0.9, 0.0, (120, 0.25))))
    q = o.modifiers.new('thick', 'SOLIDIFY')
    q.thickness = 0.035
    made = [o]
    thread = mat('fringe', lambda: paint(BESIDE[t.kind], rough=0.7, coat=0))
    r = random.Random(4)
    for end, way in ((0.0, -1), (1.0, 1)):
        rows = []
        for j in range(70):
            b = (j + 0.5) / 70
            z0, z1 = float(lift(np.float64(end), np.float64(b))), float(lift(np.float64(end - way * 0.03), np.float64(b)))
            dz = (z0 - z1) / (0.03 * 2.15)
            x0, y0 = (end - 0.5) * 2.15, (b - 0.5) * 1.32
            rows.append([(x0, y0, z0), (x0 + way * 0.08, y0 + r.uniform(-0.01, 0.01), z0 + 0.08 * dz - 0.01), (x0 + way * 0.16, y0 + r.uniform(-0.02, 0.02), z0 + 0.14 * dz - 0.05)])
        made.append(strands(rows, thread, 0.011))
    # The baskets of the game itself are on it.
    token = baskets.vessel(t.kind)
    for x_, y_, size, turn in ((0.2, -0.2, 0.36, 20), (-0.38, 0.1, 0.36, 75), (0.26, 0.36, 0.3, 140)):
        at = Matrix.Translation((x_, y_, float(lift(np.float64(x_ / 2.15 + 0.5), np.float64(0.5))) - 0.0)) @ Matrix.Rotation(math.radians(turn), 4, 'Z')
        made += copied(token.made + token.filled, at, size)
    group([group(made, (0, 0, 0), (0, 0, -58))], (-0.1, 0, -0.1), (22, -7, 0), 0.74)
    dunes(t, -3.4, 0.55, near=-2, reach=70, seed=3.1, size=1.9)
    framed(3.0, 0.0, 0.7)
    sun(t, -0.35, 0.36, 0.15)


# ---- the third tier: where the road leads

def ground_at(x, y):
    """How high whatever is there by now is at a place."""
    d = bpy.context.evaluated_depsgraph_get()
    hit, at, *_ = bpy.context.scene.ray_cast(d, (x, y, 9), (0, 0, -1))
    return at.z if hit else 0.0


def caravan(t):
    """They come down out of the sun, one behind another."""
    heavens(t, 3, 0.4)
    daylight(t, 3.6 * {'white': 0.8}.get(t.kind, 1), (0.42, -0.62, -0.42), 3)
    dunes(t, -0.86, 0.5, near=-4.4, seed=0.9, size=1.25)
    way = [(0.2, -0.5), (-0.28, 1.8), (0.36, 4.3), (1.4, 7.4), (1.0, 11.5), (-0.6, 16.0)]
    at = [(x, y, ground_at(x, y)) for x, y in way]
    made = [collected(dromedary, t, step, True, 1.8) for step in (1.0, -0.8)]
    for i, (x, y, z) in enumerate(at[:-1]):
        nx, ny, _ = at[i - 1] if i else (0.8, -2.2, 0)
        copied(made[i % 2], Matrix.Translation((x, y, z - 0.01)) @ Matrix.Rotation(math.atan2(ny - y, nx - x), 4, 'Z'), 0.5)
    framed(3.0, -0.1, 0.55, (0.33, HERE[1]))
    sun(t, 0.36, 0.13, 0.4, 1.15)


def arch(wide, high, x=0.0, z=0.0, keel=0.62):
    """An opening that is round at its sides and comes to a point at the top."""
    r = wide * keel
    foot = high - math.sqrt(r * r - (r - wide / 2) ** 2)
    side = [(wide / 2 - r + r * math.cos(q), foot + r * math.sin(q)) for q in np.linspace(0, math.acos(1 - wide / 2 / r), 16)]
    side = [(max(a, 0.0), b) for a, b in side]
    return moved(Polygon([(wide / 2, 0)] + side + [(-a, b) for a, b in side[-2::-1]] + [(-wide / 2, 0)]), x, z)


def upright(area, depth, at, m, round=0.008, turn=0):
    """An area that stands up and is seen from before: [at] is the middle of its foot."""
    return solid(area, depth, at, m, round, (90, 0, turn))


def dome(r, at, main, rib, ribs=14, tall=1.0, tip=True):
    """Round, with ribs, and a point at the top."""
    n = ribs * 10
    a = np.arange(n) / n * TAU
    line = [(0.9, 0.0), (0.98, 0.07), (1.05, 0.2), (1.08, 0.36), (1.05, 0.54), (0.95, 0.74), (0.78, 0.94), (0.57, 1.11), (0.36, 1.25), (0.18, 1.37), (0.07, 1.47), (0.02, 1.54)]
    fine_ = np.linspace(0, 1, 50)
    k = np.linspace(0, 1, len(line))
    far, up = np.interp(fine_, k, [p[0] for p in line]), np.interp(fine_, k, [p[1] for p in line])
    wave = np.abs(np.sin(a * ribs / 2))
    rad = r * far[:, None] * (0.965 + 0.05 * wave[None] ** 0.7)
    pts = np.stack([rad * np.cos(a), rad * np.sin(a), np.repeat(up[:, None] * r * tall, n, 1)], -1) + np.array(at)
    q = np.clip((0.3 - wave) / 0.1, 0, 1)[None, :, None] * np.ones((50, 1, 1))
    net(pts, lin(main) * (1 - q) + lin(rib) * q, mat('dome', lambda: toned(0.3, 0.6)), (False, True))
    if tip:
        x, y, z = at
        top = z + 1.54 * r * tall
        ball(0.1 * r, (x, y, top + 0.03 * r), brass())
        rod(0.03 * r, 0.42 * r, (x, y, top + 0.2 * r), brass(), top=0.008 * r)
        ball(0.055 * r, (x, y, top + 0.25 * r), brass())


def opened(t):
    """What is seen through a window: the dark, or a light at night."""
    if t.kind == 'black':
        return mat('lit', lambda: glow('#ffb347', 2.2))
    return mat('dark', lambda: paint({'white': '#7d6a72', 'blue': '#152a72', 'green': '#134a2c', 'red': '#5c1220'}[t.kind], rough=0.8, coat=0))


def plaster(t, k=1.0):
    r, g, b = (min(255, int(int(t.stone[i:i + 2], 16) * k)) for i in (1, 3, 5))
    tone = f'#{r:02x}{g:02x}{b:02x}'
    return mat('plaster' + tone, lambda: grained(tone, tone, (3, 3, 3), 0.12, 0.85, deep=0.01))


def tower(t, x, y, z, r, high, main, rib):
    """Round, with a gallery near its top, and a dome."""
    stone = plaster(t)
    rod(r, high, (x, y, z + high / 2), stone, top=r * 0.86)
    for q in (0.45, 0.72):
        rod(r * 1.06, 0.03, (x, y, z + high * q), plaster(t, 0.86), round=0.006)
    lathe([(r * 0.85, 0), (r * 1.35, 0.07), (r * 1.4, 0.12), (r * 1.3, 0.13), (r * 0.9, 0.12)], (x, y, z + high - 0.02), stone, steps=48)
    rod(r * 0.8, 0.22, (x, y, z + high + 0.2), stone)
    for i in range(8):
        a = TAU * i / 8 + 0.2
        box((0.05 * r / 0.13, 0.05 * r / 0.13, 0.13), (x + r * 0.76 * math.cos(a), y + r * 0.76 * math.sin(a), z + high + 0.2), opened(t), 0.004, (0, 0, math.degrees(a)))
    dome(r * 1.02, (x, y, z + high + 0.31), main, rib, 10)


def tinted(t):
    """The colour of the domes, and of their ribs."""
    return {'white': ('#f6efe6', '#8c4a6e'), 'black': ('#34323d', '#d9b45e')}.get(t.kind, (t.dyed, BESIDE[t.kind]))


def palace(t):
    heavens(t, 7, 0.55)
    daylight(t, 3.0 * {'white': 0.8, 'black': 0.8}.get(t.kind, 1), (0.6, 0.7, -0.75), 4)
    before = set(bpy.data.objects)
    main, rib = tinted(t)
    stone, deep, pale = plaster(t), plaster(t, 0.8), plaster(t, 1.12)
    # The house, with a great door and rows of windows.
    holes = [arch(0.46, 0.84)] + [arch(0.2, h, s * x, z) for s in (-1, 1) for x in (0.42, 0.7) for z, h in ((0.06, 0.36), (0.52, 0.34))]
    upright(rect(-0.92, 0, 0.92, 1.0).difference(unary_union(holes)), 0.1, (0, 0, 0), stone)
    box((1.8, 0.02, 0.98), (0, 0.03, 0.5), opened(t), 0.001)
    box((1.84, 0.9, 1.0), (0, 0.5, 0.5), stone, 0.01)
    frame = rect(-0.31, 0, 0.31, 1.1).difference(arch(0.46, 0.84))
    upright(frame, 0.15, (0, 0, 0), pale)
    enamel_ = mat('tiles', lambda: paint({'white': BESIDE['white']}.get(t.kind, t.dyed), rough=0.2, coat=0.8))
    upright(rect(-0.27, 0.9, 0.27, 1.06), 0.03, (0, -0.145, 0), enamel_, 0.004)
    for x in np.linspace(-0.22, 0.22, 7):
        ball(0.018, (x, -0.178, 0.98), brass(), scale=(1, 0.5, 1))
    box((1.98, 1.0, 0.05), (0, 0.48, 1.02), pale, 0.01)
    for x in np.linspace(-0.93, 0.93, 15):
        if abs(x) > 0.33:
            box((0.075, 0.05, 0.08), (x, 0.0, 1.075), stone, 0.012)
    # What is on its roof.
    rod(0.45, 0.24, (0, 0.5, 1.14), stone, round=0.01)
    for i in range(16):
        a = TAU * i / 16
        box((0.05, 0.03, 0.13), (0.445 * math.sin(a), 0.5 - 0.445 * math.cos(a), 1.15), opened(t), 0.004, (0, 0, math.degrees(a)))
    dome(0.48, (0, 0.5, 1.25), main, rib, 16, 1.05)
    for s in (-1, 1):
        rod(0.17, 0.1, (s * 0.6, 0.3, 1.08), stone, round=0.01)
        dome(0.19, (s * 0.6, 0.3, 1.13), main, rib, 10)
        tower(t, s * 0.98, 0.12, -0.02, 0.18, 1.12, main, rib)
        # A banner on each side of the door, and one on each tower.
        cloth_ = mat('banner', lambda: paint({'white': BESIDE['white']}.get(t.kind, t.dyed), rough=0.8, coat=0))
        upright(Polygon([(-0.05, 0), (0.0, 0.05), (0.05, 0), (0.05, 0.5), (-0.05, 0.5)]), 0.012, (s * 0.56, -0.12, 0.42), cloth_, 0.002)
        x_ = s * 0.98
        rod(0.01, 0.34, (x_, 0.12, 1.86), brass())
        u = np.linspace(0, 1, 12)
        net(np.array([[(x_ + 0.26 * q, 0.12 + 0.03 * math.sin(7 * q), 2.02 - 0.05 * q), (x_ + 0.26 * q, 0.12 + 0.03 * math.sin(7 * q), 1.89 + 0.04 * q)] for q in u]), lin({'white': BESIDE['white']}.get(t.kind, t.dyed)), mat('flag', lambda: toned(0.8, 0.0)))
    # Steps down to the water, and trees beside them.
    for i in range(3):
        box((2.42 + 0.12 * i, 1.7 + 0.24 * i, 0.07), (0, 0.4 - 0.02 * i, -0.035 - 0.07 * i), pale if i % 2 == 0 else deep, 0.008)
    leaf_ = {'white': '#7f8f7c', 'blue': '#25607c', 'green': '#1f7a3c', 'red': '#6b5a28', 'black': '#2b3a3c'}[t.kind]
    green_ = mat('cypress', lambda: grained(leaf_, leaf_, (20, 20, 20), 0.8, 0.8, deep=0.04))
    for x, h in ((-0.72, 0.62), (0.72, 0.62), (-0.98, 0.5), (0.98, 0.5)):
        lathe([(0.0, 0.0), (0.06, 0.02), (0.085, 0.14), (0.08, 0.3), (0.05, 0.48), (0.0, 0.64)], (x, -0.3, 0), green_, steps=24).scale = (1, 1, h / 0.62)
    group([o for o in bpy.data.objects if o not in before and o.parent is None and o.type in ('MESH', 'CURVE')], (-0.1, 0.3, -0.72), (0, 0, -13), 0.63)
    # The lowest step is awash.
    sea(t, z=-0.828, high=0.16, near=-4, reach=40, seed=2)
    framed(3.0, 0.0, 0.05, (0.33, HERE[1]))
    sun(t, -0.42, 0.42, 0.14)


def house(t, x, y, z, w, d, h, r, k=1.0):
    """One of a town: flat on top, with a wall round its roof."""
    m = plaster(t, k)
    box((w, d, h), (x, y, z + h / 2), m, 0.012)
    for s in (-1, 1):
        box((w + 0.02, 0.03, 0.07), (x, y + s * d / 2, z + h + 0.02), m, 0.008)
        box((0.03, d + 0.02, 0.07), (x + s * w / 2, y, z + h + 0.02), m, 0.008)
    n = max(1, round(w / 0.2))
    for i in range(n):
        for j in range(max(1, int(h / 0.26))):
            if r.random() < 0.8:
                upright(arch(0.075, 0.13), 0.01, (x + (i - (n - 1) / 2) * w / n * 0.94, y - d / 2 + 0.004, z + 0.07 + j * 0.24), opened(t), 0.001)
    if r.random() < 0.4:
        # A blind of cloth over the door.
        c = mat('blind', lambda: paint({'white': BESIDE['white']}.get(t.kind, t.dyed), rough=0.8, coat=0))
        box((w * 0.6, 0.18, 0.015), (x, y - d / 2 - 0.08, z + 0.2), c, 0.004, (28, 0, 0))


def town(t, seed=4, rows=4, wide=2.4):
    """Houses up a hill, with a few domes among them."""
    r = random.Random(seed)
    main, rib = tinted(t)
    c = Clay(t.stone)
    c.add(lump((0, 1.3, -0.35), (wide * 0.8, 1.5, 1.05)), t.shade)
    c.mesh(mat('hill', lambda: painted_clay(0.95, 0.0)), 0.05)
    for j in range(rows):
        x = -wide / 2 + 0.16 * j + r.uniform(0, 0.1)
        while x < wide / 2 - 0.16 * j - 0.15:
            w = r.uniform(0.22, 0.42)
            y, z = 0.12 + 0.42 * j, 0.23 * j
            h = r.uniform(0.3, 0.52) + 0.05 * j
            house(t, x + w / 2, y, z - 0.1, w, 0.34, h + 0.1, r, r.uniform(0.86, 1.1))
            if r.random() < 0.3:
                dome(w * 0.36, (x + w / 2, y, z + h), main, rib, 10)
            x += w + r.uniform(-0.01, 0.05)
    tower(t, -0.4, 0.9, 0.35, 0.085, 0.95, main, rib)
    tower(t, 0.62, 1.35, 0.55, 0.075, 0.8, main, rib)
    rod(0.27, 0.16, (0.12, 1.55, 1.06), plaster(t), round=0.01)
    dome(0.29, (0.12, 1.55, 1.13), main, rib, 14)


def harbour(t):
    evening(t, 12, 0.6, (0.6, 0.72, -0.75), 3.1)
    before = set(bpy.data.objects)
    town(t)
    quay = plaster(t, 0.82)
    box((3.0, 0.5, 0.26), (0, -0.08, -0.1), quay, 0.02)
    group([o for o in bpy.data.objects if o not in before and o.parent is None and o.type in ('MESH', 'CURVE')], (-0.16, 2.4, -0.62), (0, 0, -10), 1.02)
    made = collected(boat, t)
    for x, y, turn, size in ((0.08, -0.5, -30, 0.5), (-0.62, 1.2, -20, 0.38)):
        copied(made, Matrix.Translation((x, y, -0.86)) @ Matrix.Rotation(math.radians(turn), 4, 'Z'), size)
    ripples(t, -0.87, seed=3)
    framed(3.0, 0.0, 0.32, (0.33, HERE[1]))
    sun(t, -0.42, 0.4, 0.13)


def lamp(t, x, y, z, size, tone, cord=1.2, power=2.6):
    """Of coloured glass and brass, on a cord."""
    glow_ = mat('lamp ' + tone, lambda: paint(tone, rough=0.2, coat=0.8, glow=tone, power=power))
    made = [lathe([(0, 0), (0.12, 0.03), (0.3, 0.16), (0.36, 0.34), (0.3, 0.52), (0.16, 0.64)], (0, 0, 0), glow_, steps=48),
            lathe([(0.17, 0.62), (0.22, 0.64), (0.2, 0.7), (0.1, 0.8), (0.05, 0.92), (0, 0.94)], (0, 0, 0), brass(), steps=48), rod(0.05, 0.12, (0, 0, -0.03), brass(), top=0.09)]
    made += [ring(0.363, 0.018, (0, 0, 0.34), brass()), ball(0.05, (0, 0, -0.13), brass())]
    made.append(strands([[(0, 0, 0.9), (0, 0, 0.9 + cord / size)]], brass('#8a6226', 0.5), 0.016))
    return group(made, (x, y, z), (0, 0, 0), size)


def awning(t, y0, y1, high, sag, tone, other, half=1.3):
    """Cloth between the two sides of a street."""
    n, k = 60, 90
    a, b = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, k), indexing='ij')
    x = (b - 0.5) * 2 * half
    z = high - sag * (1 - (2 * b - 1) ** 2) - 0.1 * np.sin(a * math.pi) + 0.02 * np.sin(b * 40)
    k_ = ((b * 9).astype(int) % 2)[..., None]
    o = net(np.stack([x, y0 + (y1 - y0) * a, z], -1), lin(tone) * (1 - k_) + lin(other) * k_, mat('awning', lambda: toned(0.9, 0.0)))
    q = o.modifiers.new('thick', 'SOLIDIFY')
    q.thickness = 0.01
    return o


def market(t):
    """A street of shops with arches over it, and the sun between them."""
    heavens(t, 5, 0.3, 1.1)
    daylight(t, 4.2 * {'white': 0.75}.get(t.kind, 1), (0.5, 0.38, -1.0), 3)
    half, stone = 1.3, plaster(t)
    # What is under foot.
    x, y = np.meshgrid(np.linspace(-half, half, 160), np.linspace(-4, 15, 900), indexing='xy')
    row = np.floor(y / 0.42)
    joint = np.clip(np.maximum(0.018 - np.abs(((x + 0.31 * (row % 2)) / 0.62) % 1) * 0.62, 0.018 - np.abs((y / 0.42) % 1) * 0.42) / 0.012, 0, 1)
    flag = 0.86 + 0.2 * (np.sin(row * 12.9 + np.floor((x + 0.31 * (row % 2)) / 0.62) * 78.2) * 43758.5 % 1)
    net(np.stack([x, y, -0.012 * joint], -1), lin(t.stone) * (0.62 * flag * (1 - 0.55 * joint))[..., None], mat('flags', lambda: toned(0.7, 0.1)))
    # The two sides of it, with a shop in every arch.
    shops = [arch(1.02, 1.42, 0.8 + 1.5 * i, 0.0) for i in range(-3, 11)]
    windows = [arch(0.26, 0.42, 0.8 + 1.5 * i, 1.85) for i in range(-3, 11)]
    side_ = rect(-4, 0, 15, 3.4).difference(unary_union(shops + windows))
    for s in (-1, 1):
        for o in solid(side_, 0.24, (s * half + (0 if s > 0 else -0.24), 0, 0), stone, 0.02):
            o.rotation_mode = 'QUATERNION'
            o.rotation_quaternion = Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))).to_quaternion()
        box((0.04, 19, 3.2), (s * (half + 0.9), 5.5, 1.6), opened(t) if t.kind != 'black' else paint('#4a3a2a', rough=0.9, coat=0), 0.001)
    # Arches from side to side.
    for i in range(4):
        beam = rect(-half - 0.1, 1.5, half + 0.1, 3.0).difference(arch(2 * half - 0.3, 2.62, 0, 0, 0.56))
        upright(beam, 0.24, (0, 2.6 + 3.0 * i, 0), plaster(t, 1.06), 0.02)
    main, rib = tinted(t)
    for i in range(4):
        awning(t, 0.3 + 3.0 * i, 1.6 + 3.0 * i, 2.75 - 0.05 * i, 0.2, main if t.kind != 'white' else '#f6efe6', rib)
    # Baskets with heaps in them on both sides.
    r = random.Random(3)
    straw, others = mat('straw', lambda: grained('#a87a3a', '#e0b870', (3, 3, 26), 0.6, 0.8, deep=0.03)), ['#d99a3c', '#a5562c', '#e9d3a0', '#7d4a2c']
    j = 0
    for s in (-1, 1):
        y_ = -0.62 if s > 0 else 0.4
        while y_ < 9:
            size, x_ = r.uniform(0.27, 0.33), s * (half - 0.4)
            lathe([(size * 0.74, 0), (size * 0.98, 0.26), (size * 1.06, 0.3), (size * 1.0, 0.34), (size * 0.9, 0.31), (size * 0.8, 0.2)], (x_, y_, 0), straw, steps=48)
            m = spice(t) if j % 3 != 1 else mat(f'other{j % 4}', lambda: grained(others[j % 4], others[j % 4], (30, 30, 30), 0.5, 0.85, deep=0.014))
            heap(size * 0.92, size * 1.05, m, (x_, y_, 0.27), j, 0.02, n=90)
            j += 1
            y_ += 0.74
    warm = {'white': ('#ffd9a0', '#ffb7c8'), 'blue': ('#ffe2a0', '#8fd0ff'), 'green': ('#ffe9a0', '#b6ff9a'), 'red': ('#ffd27a', '#ff8a5a'), 'black': ('#ffb84d', '#ff8f3a')}[t.kind]
    for i, (x_, y_, z_, size) in enumerate(((0.12, 1.5, 1.62, 0.42), (-0.5, 3.0, 1.75, 0.4), (0.42, 4.3, 1.6, 0.42), (-0.1, 6.0, 1.7, 0.42), (0.3, 7.6, 1.6, 0.42))):
        lamp(t, x_, y_, z_, size, warm[i % 2])
    # A gate at the end of it.
    gate = rect(-1.9, 0, 1.9, 2.3).difference(unary_union([arch(1.0, 1.75), arch(0.42, 0.95, -1.05), arch(0.42, 0.95, 1.05)]))
    upright(gate, 0.4, (0, 21, 0), plaster(t, 1.06), 0.02)
    box((3.8, 0.1, 2.3), (0, 21.4, 1.15), opened(t), 0.001)
    box((4.0, 0.6, 0.16), (0, 21, 2.34), plaster(t, 0.9), 0.02)
    dome(0.95, (0.0, 21.6, 2.4), main, rib, 14)
    framed(2.9, 0.62, 0.42, (0.33, HERE[1]))


TIERS = [[mortar, scales, sack, abacus], [camel, dhow, elephant, carpet], [caravan, harbour, palace, market]]
