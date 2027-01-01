"""What Bazaar has round about its cards and merchants: the frame of brass that a
merchant is seen in, the kitchens of the palaces, the tiles that the cards are
backed with, and the market that the game lies in.
"""
from caravan import arch, dome, upright
from sculpt import *
from vessels import Outline, lit, rounded
from voyage import HIGH

GLAZE = '#19b5b2'


# ---- the frame of a merchant

def lobed(r, lobes, deep, turn=0.0, n=16):
    """A line that goes round in so many bows, the furthest points of which are [r]
    from the middle, and the corners between them [deep] nearer."""
    pts = []
    for i in range(lobes * n):
        u = i / n % 1 - 0.5
        a = TAU * i / (lobes * n) + turn
        pts.append(((r - deep * (2 * abs(u)) ** 2.4) * math.cos(a), (r - deep * (2 * abs(u)) ** 2.4) * math.sin(a)))
    return pts


def frame(marked):
    """A ring of brass that is cut out in bows inside, as a window is, with drops of
    enamel in it, which shine when it is [marked]."""
    lit(strength=0.72, sun=2.8)
    metal_, bright = brass('#e9ab3a', 0.27), brass('#ffcf6a', 0.2)
    lobes = 16
    inside = Polygon(lobed(0.965, lobes, 0.07))
    solid(circle(1.12).difference(inside), 0.07, (0, 0, 0), metal_, 0.018)
    for r, t in ((1.1, 0.026), (1.008, 0.012)):
        ring(r, t, (0, 0, 0.075), bright)
    edge = lobed(0.972, lobes, 0.07)
    strands([[(x, y, 0.07) for x, y in edge] + [(*edge[0], 0.07)]], bright, 0.013, smooth=False)
    if marked:
        solid(circle(1.088).difference(circle(1.018)), 0.012, (0, 0, 0.066), paint('#0fa8a4', rough=0.16, coat=1.0, glow='#19d6cf', power=0.45), 0.004)
        glass_ = mat('drop', lambda: paint('#eafff8', rough=0.12, coat=1.0, glow='#bffff4', power=0.35))
    else:
        glass_ = mat('drop', lambda: paint('#4a1238', rough=0.14, coat=1.0))
    for i in range(lobes):
        a = TAU * (i + 0.5) / lobes
        at = (1.052 * math.cos(a), 1.052 * math.sin(a), 0.07)
        ball(1, at, glass_, scale=(0.034, 0.066, 0.036), turn=(0, 0, math.degrees(a)))
        b = TAU * i / lobes
        ball(0.021, (1.053 * math.cos(b), 1.053 * math.sin(b), 0.075), bright, scale=(1, 1, 0.8))


def behind(size, colour, seed=0):
    """What a merchant is before: petals of plaster round and round, each row before
    the next one."""
    from grounds import field, hexed, smooth
    x, y = field(size, size)
    dx, dy = x - 0.5, y - 0.44
    d, a = np.hypot(dx, dy), np.arctan2(dy, dx) + 0.1 * seed
    out = np.ones((size, size), np.float32)
    n = 18
    for j, r in enumerate((0.74, 0.62, 0.5, 0.38, 0.26)):
        u = np.abs(((a / TAU * n + 0.5 * (j % 2)) % 1) - 0.5) * 2
        edge = r - 0.055 * u ** 2.2
        soft = np.clip((edge - d) * size / 1.5 + 0.5, 0, 1)
        row = 0.92 + 0.16 * smooth(edge - 0.115, edge, d) - 0.05 * u ** 2
        row = row - 0.16 * smooth(edge - 0.016, edge - 0.004, d)
        out = out * (1 - soft) * (1 - 0.18 * np.exp(-((d - edge) / 0.02) ** 2) * (d > edge)) + row * soft
    far = np.hypot(x - 0.5, y - 0.45)
    return hexed(colour) * (out * (1.1 - 0.55 * smooth(0.14, 0.62, far)))[..., None]


# ---- the kitchens of the palaces

class Room:
    """What one of them is painted with: its walls, its tiles and the other colour of
    those, the wood, and the light that comes in."""

    def __init__(self, wall, tile, other, light, power=3.0, fire=True, side=-1):
        self.wall, self.tile, self.other, self.light, self.power, self.fire, self.side = wall, tile, other, light, power, fire, side


ROOMS = [
    Room('#d9b48a', '#1f8a8a', '#f2e4c8', '#ffe2b0', 3.4), Room('#c98a68', '#2f6f86', '#f0d8a8', '#ffd6a0', 3.0, True, 1),
    Room('#b9a7b8', '#7a3f6c', '#f0dcc0', '#ffe8d0', 2.8), Room('#d8c39a', '#b5603a', '#f6e6c4', '#fff0c8', 3.4, True, 1),
    Room('#9fb0a4', '#2d7a74', '#ead9a8', '#f4ffe0', 2.8), Room('#c79a7c', '#8a3f58', '#f0d2a0', '#ffd0a0', 3.0, True, 1),
    Room('#a9b4c0', '#36648a', '#e8dcc0', '#e8f2ff', 2.6), Room('#7a6480', '#2f8a8c', '#e6c98c', '#c8d8ff', 1.6, True, 1),
    Room('#dcb878', '#9a4a34', '#f4e2b8', '#ffe0a0', 3.4), Room('#bfa58c', '#466f64', '#f0dcb0', '#fff0d8', 3.0, True, 1),
]


def pan(r, at, m, turn=(0, 0, 0)):
    """One that hangs by its handle, with its outside to the viewer."""
    x, y, z = at
    bits = [lathe([(0, 0.09), (r * 0.82, 0.09), (r * 0.95, 0.06), (r, 0.0), (r * 0.98, -0.005), (r * 0.9, 0.05), (0, 0.07)], (0, 0, 0), m, (90, 0, 0), steps=48),
            box((0.05, 0.022, r * 1.3), (0, 0.0, r * 1.55), m, 0.008), ring(0.035, 0.011, (0, 0, r * 2.28), m, (90, 0, 0))]
    return group(bits, (x, y, z - r * 2.28), turn)


def pot(r, at, m, lid_=True, knob=None):
    x, y, z = at
    lathe([(0, 0), (r * 0.7, 0), (r * 0.98, r * 0.25), (r * 1.02, r * 0.7), (r * 0.86, r * 1.02), (r * 0.78, r * 1.1), (r * 0.9, r * 1.16), (r * 0.76, r * 1.16), (r * 0.7, r * 1.0)], at, m, steps=48)
    if lid_:
        lathe([(r * 0.8, r * 1.16), (r * 0.6, r * 1.36), (r * 0.2, r * 1.5), (0, r * 1.52)], at, m, steps=48)
        ball(r * 0.13, (x, y, z + r * 1.6), knob or brass())


def jar(h, at, tone, stopper='#8a5a34'):
    r = h * 0.3
    lathe([(0, 0), (r * 0.7, 0), (r * 1.05, h * 0.3), (r * 1.08, h * 0.55), (r * 0.7, h * 0.8), (r * 0.62, h * 0.86), (r * 0.72, h * 0.92), (r * 0.5, h * 0.92), (0, h * 0.86)], at, mat('jar' + tone, lambda: paint(tone, rough=0.22, coat=0.8)), steps=40)
    rod(r * 0.5, h * 0.12, (at[0], at[1], at[2] + h * 0.94), mat('stopper', lambda: paint(stopper, rough=0.8, coat=0)), round=0.01)


def tiled(w, h, one, other, at, size=0.17):
    """A piece of wall with tiles on it, that stand on their corners."""
    k = 96
    n, m = round(w / size * k / 2), round(h / size * k / 2)
    y, x = np.mgrid[0:m, 0:n].astype(np.float32) / (k / 2)
    u, v = np.abs((x % 1) - 0.5), np.abs((y % 1) - 0.5)
    q = u + v
    a, b = lin(one), lin(other)
    t = np.clip((q - 0.5) * 40 + 0.5, 0, 1)[..., None]
    c = a * (1 - t) + b * t
    star_ = np.clip((0.2 - np.maximum(q * 0.8, np.maximum(u, v))) * 40 + 0.5, 0, 1)[..., None]
    c = c * (1 - star_) + b * star_
    joint = np.clip((0.02 - np.abs(q - 0.5)) * 60, 0, 1)[..., None]
    c = c * (1 - 0.45 * joint)
    c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-9, 1) ** (1 / 2.4) - 0.055)
    im = Image.fromarray(np.clip(c * 255, 0, 255).astype(np.uint8))
    o = solid(rect(-w / 2, -h / 2, w / 2, h / 2), 0.02, (0, 0, 0), pictured(im, (w / 2, h / 2), rough=0.18, coat=0.8), 0.003)[0]
    o.location, o.rotation_euler = at, (math.pi / 2, 0, 0)
    return o


def garland(x, y, z, long, tone, seed=0):
    """Something that is hung up to dry."""
    r = random.Random(seed)
    m = mat('dry' + tone, lambda: paint(tone, rough=0.35, coat=0.4))
    strands([[(x, y, z), (x, y, z - long)]], mat('string', lambda: paint('#8a6a40', rough=0.9, coat=0)), 0.008)
    one = ball(1, (0, 0, -9), m)
    laid(one, [((x + r.uniform(-0.035, 0.035), y - 0.02 + r.uniform(-0.03, 0.02), z - long * (0.12 + 0.88 * i / 15)), (r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6), r.uniform(0, 6)), (0.026, 0.026, 0.052)) for i in range(16)])


def kitchen(number):
    """2 units wide and high. What there is to be seen is on the left and at the top, as
    somebody stands before the rest."""
    k = ROOMS[(number - 1) % len(ROOMS)]
    r = random.Random(number * 7)
    world('#f0dcc4', '#6a4a3a', 0.42)
    area((-3.4, -4.4, 4.2), (0, 0.3, 0.8), 2.4, 260, '#fff0dc')
    d = bpy.data.lights.new('sun', 'SUN')
    d.energy, d.color, d.angle = k.power * 0.8, rgb(k.light)[:3], math.radians(5)
    o = bpy.data.objects.new('sun', d)
    bpy.context.collection.objects.link(o)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0.6, 0.75, -0.7)).to_track_quat('-Z', 'Y')
    wall_ = mat('wall', lambda: grained(k.wall, k.wall, (4, 4, 4), 0.25, 0.9, deep=0.015))
    # A window with a point, and the light outside of it.
    wx = -0.52 if number % 2 else -0.34
    hole = arch(0.52, 0.86, wx, 1.04)
    upright(rect(-2.2, 0, 2.2, 2.9).difference(hole), 0.12, (0, 1.12, 0), wall_, 0.012)
    upright(hole.buffer(0.055).difference(hole), 0.05, (0, 1.0, 0), mat('stone', lambda: paint(k.other, rough=0.6, coat=0.1)), 0.012)
    sky_ = box((3, 0.02, 2.4), (wx, 2.4, 1.6), mat('outside', lambda: glow(k.light, 1.15 if k.power > 2 else 0.35)), 0.001)
    sky_.visible_shadow = False
    main, rib = k.tile, k.other
    dome(0.2, (wx + 0.1, 2.1, 1.12), main, rib, 10)
    rod(0.17, 1.2, (wx + 0.1, 2.1, 0.54), mat('minaret', lambda: paint(k.other, rough=0.7, coat=0.1)), round=0.01)
    rod(0.205, 0.04, (wx + 0.1, 2.1, 1.11), mat('minaret', None), round=0.01)
    for x_ in (-0.13, 0.13):
        rod(0.012, 0.9, (wx + x_, 1.06, 1.46), brass('#8a6226', 0.5))
    for z_ in (1.3, 1.55):
        rod(0.012, 0.54, (wx, 1.06, z_), brass('#8a6226', 0.5), (0, 90, 0))
    # Tiles along the wall, over a bench of stone with a hearth in it.
    tiled(4.4, 0.42, k.tile, k.other, (0, 0.99, 0.79))
    ledge = mat('ledge', lambda: wood(number, '#5a3218', '#a4683a', 'x', 0.45, 0.3))
    box((4.4, 0.62, 0.07), (0, 0.74, 0.56), ledge, 0.015)
    front = rect(-2.2, 0, 2.2, 0.54)
    hx = -0.62
    mouth = arch(0.5, 0.42, hx, 0.02)
    upright(front.difference(mouth), 0.1, (0, 0.52, 0), wall_, 0.01)
    upright(mouth.buffer(0.045).difference(mouth).intersection(rect(-9, 0, 9, 9)), 0.03, (0, 0.44, 0), mat('stone', None), 0.008)
    box((0.7, 0.3, 0.5), (hx, 0.75, 0.25), mat('soot', lambda: paint('#1a100c', rough=0.95, coat=0)), 0.001)
    flame = [mat(f'flame{i}', lambda: glow(c, p)) for i, (c, p) in enumerate((('#ff7a1a', 5.0), ('#ffc24a', 7.0)))]
    for i in range(9):
        x_, h = hx + r.uniform(-0.17, 0.17), r.uniform(0.1, 0.24)
        lathe([(0, 0), (0.028, 0.02), (0.032, 0.05), (0.018, h * 0.6), (0, h)], (x_, 0.52 + r.uniform(-0.02, 0.05), 0.06), flame[i % 2], steps=16)
    for i in range(4):
        rod(0.028, 0.36, (hx + r.uniform(-0.06, 0.06), 0.5 + 0.03 * i, 0.05), mat('log', lambda: paint('#3a2214', rough=0.95, coat=0)), (0, 90, r.uniform(-20, 20)))
    # On the bench.
    copper = [brass(c, 0.24) for c in ('#e08a50', '#d97a42', '#f0b545')]
    pot(0.2, (hx, 0.66, 0.6), copper[0])
    jars = ['#2f8a8c', '#a5563a', '#e9d9b4', '#7a3f6c', '#c98a3a']
    x_ = -0.3
    for i in range(6):
        h = r.uniform(0.2, 0.32)
        jar(h, (x_, 0.8 + r.uniform(-0.05, 0.05), 0.6), jars[(i + number) % 5])
        x_ += h * 0.68 + 0.05
    # A rail with pans, and what is hung up to dry.
    rod(0.018, 4.2, (0, 0.9, 2.02), brass('#b87a22', 0.4), (0, 90, 0))
    free = [x for x in (-0.95, -0.7, -0.42, -0.14, 0.14, 0.42, 0.7, 0.95) if abs(x - wx) > 0.33]
    for i, x in enumerate(free):
        if (i + number) % 3 == 2:
            garland(x, 0.86, 2.0, r.uniform(0.42, 0.56), ('#c23a24', '#e6b04a', '#5a7a3a')[(i + number) % 3 if i % 2 else 0], i)
        else:
            pan(r.uniform(0.105, 0.15), (x, 0.84, 2.0), copper[(i + number) % 3], (0, r.uniform(-4, 4), 0))
    camera((0, -4.4, 1.36), (0, 1.0, 1.22), lens=84, up='Y')


def tile_frame():
    """Goes round a kitchen: dark wood with a row of diamonds let into it, and a plate of
    enamel for what it is worth. The tile is 2 units across."""
    from ashore import PLATE, PLATE_R
    lit(strength=0.62, sun=2.8)
    w = 0.135
    dark_ = [mat(f'dark{i}', lambda: wood(40 + i, '#260713', '#581a30', 'x' if i < 2 else 'y', 0.45, 0.25)) for i in range(4)]
    pale = [mat(f'inlay{i}', lambda: paint(c, rough=0.25, coat=0.6)) for i, c in enumerate(('#f3e6c8', GLAZE, '#e0a03a'))]
    n = 9
    for i, m in enumerate(dark_):
        turn = (0, 180, 90, 270)[i]
        board = Polygon([(-1, 1), (1, 1), (1 - w, 1 - w), (-1 + w, 1 - w)]).buffer(-0.003)
        solid(turned(board, turn), 0.085, (0, 0, 0), m, 0.01)
        for j in range(n):
            x = (j - (n - 1) / 2) * (2 - 2.3 * w) / n
            a, b = 0.062, 0.043
            for k, q in ((1.0, 0), (0.52, 1 if j % 2 else 2)):
                shape = Polygon([(x - a * k, 1 - w / 2), (x, 1 - w / 2 + b * k), (x + a * k, 1 - w / 2), (x, 1 - w / 2 - b * k)])
                solid(turned(shape, turn), 0.012, (0, 0, 0.08 + 0.004 * (k < 1)), pale[q], 0.002)
        line = turned(rect(-1 + w, 1 - w - 0.018, 1 - w, 1 - w + 0.008), turn)
        solid(line, 0.095, (0, 0, 0), brass('#ffd070', 0.24), 0.004)
    x, y = PLATE
    edge = Polygon([(x + p, y + q) for p, q in lobed(PLATE_R + 0.055, 12, 0.05)])
    solid(edge, 0.09, (0, 0, 0.06), brass('#e9ab3a', 0.28), 0.018)
    rod(PLATE_R - 0.03, 0.03, (x, y, 0.15), paint('#240519', rough=0.8, coat=0), round=0.005, sides=96)
    ring(PLATE_R - 0.022, 0.02, (x, y, 0.163), brass('#ffd070', 0.22))


# ---- the backs of the cards

GLAZES = {1: ('#134a52', '#256f74', '#a9d0c8'), 2: ('#6e3018', '#96502e', '#e6c094'), 3: ('#3b1a42', '#5e3368', '#cba6cc')}


def _tiles(tier, w):
    """The pattern of the tiles: which of two glazes each point has, and how near to a
    joint it is."""
    h = round(w * HIGH)
    k = 3
    W, H = w * k, h * k
    fill, gap = Image.new('L', (W, H), 0), Image.new('L', (W, H), 0)
    d, e = ImageDraw.Draw(fill), ImageDraw.Draw(gap)
    line = round(0.0125 * W)
    if tier == 1:
        # Stars with eight points, and the crosses that are left between them.
        a = 0.25 * W
        for j in range(-1, int(H / a) + 2):
            for i in range(-1, 6):
                x, y = i * a, H / 2 + (j - int(H / a / 2)) * a
                pts = [(x + a / 2 * f * math.sin(TAU * m / 16), y - a / 2 * f * math.cos(TAU * m / 16)) for m in range(16) for f in ((1.0 if m % 2 == 0 else math.cos(math.pi / 4) / math.cos(math.pi / 8)),)]
                d.polygon(pts, fill=255)
                e.line(pts + pts[:2], fill=255, width=line, joint='curve')
                q = a * 0.13
                e.ellipse((x - q, y - q, x + q, y + q), outline=255, width=round(line * 0.8))
    elif tier == 2:
        # Six-sided ones, with stars in them, and small ones between.
        r = W / 6
        for i in range(-2, 3):
            for j in range(-4, 5):
                x, y = W / 2 + i * r * 1.5, H / 2 + (j + 0.5 * (i % 2)) * r * math.sqrt(3)
                hexagon = [(x + r * math.cos(TAU * m / 6), y + r * math.sin(TAU * m / 6)) for m in range(6)]
                e.line(hexagon + hexagon[:2], fill=255, width=line, joint='curve')
                pts = [(x + r * f * math.cos(TAU * m / 12 + TAU / 12), y + r * f * math.sin(TAU * m / 12 + TAU / 12)) for m in range(12) for f in ((0.866 if m % 2 == 0 else 0.5),)]
                d.polygon(pts, fill=255)
                e.line(pts + pts[:2], fill=255, width=round(line * 0.9), joint='curve')
    else:
        # Scales, each with a leaf in it.
        r = 0.125 * W
        for j in range(-2, int(H / r) + 3):
            for i in range(-1, 6):
                x, y = (i + 0.5 * (j % 2)) * 2 * r, H / 2 + (j - 6 + 0.23) * r
                d.ellipse((x - r, y - r, x + r, y + r), fill=0)
                e.ellipse((x - r, y - r, x + r, y + r), fill=0, outline=255, width=line)
                pts = [(x + s * 0.42 * r * math.sin(math.pi * t) ** 0.9, y - 0.78 * r + 1.1 * r * t) for s, ts in ((1, np.linspace(0, 1, 16)), (-1, np.linspace(1, 0, 16))) for t in ts]
                d.polygon(pts, fill=255)
                e.line(pts + pts[:2], fill=255, width=round(line * 0.8), joint='curve')
    small = lambda im: np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    return small(fill), small(gap)


def back(tier):
    """Glazed tiles with joints of plaster, a line of brass round them, and studs of brass
    that count the tier."""
    lit(strength=0.55, sun=2.3)
    w = 1000
    h = round(w * HIGH)
    one, other, joint = (np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], np.float32) for c in GLAZES[tier])
    fill, gap = _tiles(tier, w)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) / w
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, HIGH - y))
    inside = np.clip((edge - 0.093) / 0.006, 0, 1)
    fill, gap = fill * inside, gap * inside
    pool = rough_field(max(w, h), 60, tier)[:h, :w]
    fine = rough_field(max(w, h), 7, tier + 4)[:h, :w]
    a = one + (other - one) * fill[..., None]
    a = a * (1 + 0.10 * pool + 0.03 * fine)[..., None]
    # The glaze is thin at the edges of a tile.
    from scipy.ndimage import gaussian_filter
    near = np.clip(gaussian_filter(gap, 9) * 2.2, 0, 1)
    a = a * (1 - 0.16 * near)[..., None]
    a = a + (joint * 0.62 - a) * (0.66 * gap)[..., None]
    a *= (1 - 0.22 * np.clip(1 - edge / 0.07, 0, 1))[..., None]
    height = 0.62 - 0.5 * np.clip(gaussian_filter(gap, 2.2) * 1.3, 0, 1) + 0.04 * pool
    im, up = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), Image.fromarray(np.clip(height * 255, 0, 255).astype(np.uint8))
    bpy.ops.mesh.primitive_plane_add(size=1)
    o = bpy.context.object
    o.scale = (2.0, 2 * HIGH, 1)
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(pictured(im, (1.0, HIGH), rough=0.3, coat=0.35, bump=up, deep=0.05))
    gilt = brass('#f0b545', 0.3)
    for far, t in ((0.15, 0.0125), (0.185, 0.006)):
        line = Outline(rounded([(-1 + far, -HIGH + far), (1 - far, -HIGH + far), (1 - far, HIGH - far), (-1 + far, HIGH - far)], 0.09, 8))
        s = np.linspace(0, line.total, 240, endpoint=False)
        pts = [(*p, 0.004) for p in line.at(s)]
        strands([pts + pts[:1]], gilt, t, smooth=False)
    # They are in the middle of the stars and the leaves, one above another in the left half:
    # that is what is seen of a back in a draw pile.
    apart = {1: 0, 2: math.sqrt(3) / 3, 3: 0.5}[tier]
    for i in range(tier):
        at = (-0.5, (i - (tier - 1) / 2) * apart, 0)
        lathe([(0.0, 0.05), (0.13, 0.05), (0.15, 0.07), (0.172, 0.07), (0.19, 0.045), (0.2, 0.0)], at, brass('#ffcf6a', 0.3), steps=72)
        lathe([(0.0, 0.14), (0.05, 0.135), (0.1, 0.112), (0.13, 0.075), (0.138, 0.04)], at, mat('ivory', lambda: paint('#f4e8cc', rough=0.3, coat=0.5)), steps=72)
    camera((0, 0, 9), ortho=2 * HIGH)
