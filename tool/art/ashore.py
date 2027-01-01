"""What Plunder has round about its cards and captains: the porthole that a captain
looks out of, the harbours, the leather that the cards are backed with, and the bay
that the game lies in."""
import galleon as ship
from barrels import MIRROR, WARM
from sculpt import *
from vessels import lit
from voyage import HIGH, daylight, heavens, sea


# ---- the porthole

def porthole():
    """What the player to move looks out of. It is like the rim of a doubloon, with a little
    of the middle of one within that and a finer rim round the inside, which is 0.86 across
    from the middle."""
    lit(WARM, strength=0.78, sun=2.8)
    gold = {**MIRROR, 'Emission_Strength': 0.05}
    raised = mat('raised', lambda: nodes('raised', Base_Color=rgb('#ffe31c'), **gold)[0])
    field = mat('field', lambda: nodes('field', Base_Color=rgb('#ffb000'), **gold)[0])
    lathe([(0.86, 0.0), (0.86, 0.065), (1.0, 0.065)], (0, 0, 0), field, steps=200)
    lathe([(0.965, 0.05), (0.975, 0.09), (0.995, 0.13), (1.015, 0.14), (1.08, 0.14), (1.1, 0.125), (1.12, 0.08), (1.12, 0.0)], (0, 0, 0), raised, steps=200)
    lathe([(0.855, 0.0), (0.855, 0.085), (0.862, 0.1), (0.876, 0.1), (0.884, 0.085), (0.884, 0.05)], (0, 0, 0), raised, steps=200)


def behind(size, colour):
    """What a captain is before: one colour, a little lighter behind the head and darker
    towards the edge. With anything more there, they were hard to make out on a phone."""
    from grounds import field, hexed, mix, smooth
    x, y = field(size, size)
    a = np.broadcast_to(hexed(colour), (size, size, 3))
    return mix(np.clip(a + 0.06, 0, 1), a * 0.84, smooth(0.12, 0.6, np.hypot(x - 0.5, y - 0.42)))


# ---- the harbours

class Hour:
    """The light of a time of the day."""

    def __init__(self, high, mid, low, cloud, water, sun, power=2.8, lamps=0.0):
        self.high, self.mid, self.low, self.cloud, self.sea, self.sun, self.power, self.lamps = high, mid, low, cloud, water, sun, power, lamps


HOURS = {
    'dawn': Hour('#7f8fae', '#e7b7a0', '#ffe2ba', '#ffe9d2', '#6f9aa0', '#ffe2c0'),
    'noon': Hour('#3f97ab', '#8fcdd0', '#e2f3e6', '#ffffff', '#2f9a9f', '#fff6e0', 3.2),
    'gold': Hour('#b5793a', '#eab868', '#fff0c0', '#fff3d6', '#a08a4e', '#ffe0a0', 3.0),
    'dusk': Hour('#5a4f60', '#a86f72', '#fbc39a', '#f3bfa8', '#5f5a68', '#ffc9a0', 2.0, 3.5),
    'mist': Hour('#7d9a93', '#aec4b8', '#e6ecdc', '#f4f6ea', '#7fa096', '#f4f0dc', 2.0),
    'night': Hour('#172a3c', '#2c4a5c', '#54788a', '#466070', '#1a3242', '#bcd6ff', 1.0, 5.0),
}


def house(x, y, wide, deep, high, wall, roof, lamps, r, ground=0.0):
    bits = [box((wide, deep, high), (x, y, ground + high / 2), paint(wall, rough=0.8, coat=0), 0.012)]
    up = wide * r.uniform(0.42, 0.62)
    e = 0.05
    v = [(x - wide / 2 - e, y - deep / 2 - e, ground + high - 0.03), (x + wide / 2 + e, y - deep / 2 - e, ground + high - 0.03), (x, y - deep / 2 - e, ground + high + up),
         (x - wide / 2 - e, y + deep / 2 + e, ground + high - 0.03), (x + wide / 2 + e, y + deep / 2 + e, ground + high - 0.03), (x, y + deep / 2 + e, ground + high + up)]
    bits.append(mesh(v, [(0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1)], paint(roof, rough=0.7, coat=0)))
    front = [(x - wide / 2, y - deep / 2 - 0.002, ground + high - 0.02), (x + wide / 2, y - deep / 2 - 0.002, ground + high - 0.02), (x, y - deep / 2 - 0.002, ground + high + up * 0.96)]
    bits.append(mesh(front, [(0, 1, 2)], paint(wall, rough=0.8, coat=0)))
    dark = mat('pane', lambda: paint('#33424a', rough=0.15, coat=1))
    warm = mat('lamp', lambda: glow('#ffc766', max(lamps, 0.01)))
    frame = mat('frame', lambda: paint('#f3ead8', rough=0.6, coat=0))
    n, rows = max(1, int(wide / 0.2)), max(1, int(high / 0.27))
    for i in range(n):
        for j in range(rows):
            at = (x + (i - (n - 1) / 2) * wide / n * 0.92, y - deep / 2, ground + 0.15 + j * 0.27)
            box((0.105, 0.02, 0.15), at, frame, 0.004)
            box((0.078, 0.03, 0.122), at, warm if lamps and r.random() < 0.75 else dark, 0.002)
    box((0.07, 0.07, 0.22), (x + wide * 0.24, y, ground + high + up * 0.75), paint('#8b5a48', rough=0.9, coat=0), 0.006)
    return bits


WALLS = ['#f0dfc2', '#e9c9a8', '#d8c8b6', '#c9d2c6', '#e2b9a0', '#d9d9cf', '#e8d6a4', '#c4b6c4']
ROOFS = ['#a4543a', '#8a4a3c', '#5d6b70', '#7a5a4a', '#b5693f']


def harbour(hour, seed):
    """Houses along a quay with a lighthouse and some masts, as they are seen from the
    water. It is 2 units wide and high, and what there is to be seen is on the left and
    at the top, as somebody stands before the rest."""
    h = HOURS[hour]
    r = random.Random(seed)
    heavens(h, seed, 0.75, 1.0, spread_=0.5)
    daylight(h, h.power, (0.45, 0.8, -0.8))
    # Hills behind it.
    c = Clay('#6f7f62')
    for i in range(5):
        c.add(lump((-2.4 + 1.2 * i + r.uniform(-0.3, 0.3), 4.5, -0.3), (1.2, 0.9, r.uniform(0.9, 1.7))), None, 0.3)
    c.worked(lambda p: 0.06 * rough(p, 3, seed))
    c.mesh(mat('hill', lambda: painted_clay_(0.9)), 0.07)
    stone = grained('#7d7262', '#b3a68e', (9, 9, 9), 0.4, 0.85, deep=0.03)
    box((9, 3.0, 0.5), (0, 1.75, -0.05), stone, 0.02)
    for row, (y, up) in enumerate(((2.5, 0.42), (1.05, 0.0))):
        x = -2.1 + r.uniform(0, 0.2)
        while x < 2.0:
            w = r.uniform(0.36, 0.56)
            house(x + w / 2, y, w, 0.6, r.uniform(0.55, 0.98) + 0.1 * row, r.choice(WALLS), r.choice(ROOFS), h.lamps, r, 0.2 + up)
            x += w + r.uniform(0.02, 0.09)
    # The lighthouse, at one of the ends, and masts at the quay.
    lx = -0.72 + r.uniform(-0.12, 0.12)
    white, band_ = paint('#f2ead8', rough=0.6, coat=0), paint(r.choice(['#b5533c', '#3f6f78', '#7a4a5c']), rough=0.6, coat=0)
    for i in range(5):
        z, t = 0.2 + 0.32 * i, i / 5
        rod(0.19 - 0.075 * t, 0.32, (lx, 0.62, z + 0.16), band_ if i % 2 else white, top=0.19 - 0.075 * (t + 0.2))
    rod(0.17, 0.04, (lx, 0.62, 1.82), white, round=0.01)
    rod(0.085, 0.16, (lx, 0.62, 1.92), glow('#ffe2a0', 3.0 if h.lamps else 1.4))
    rod(0.15, 0.13, (lx, 0.62, 2.06), band_, top=0.01)
    spar, rope = wood(3, '#4e2e19', '#94622f', 'z', 0.5, 0.2), paint('#4a3a2c', rough=0.9, coat=0)
    for i in range(3):
        x = 0.35 + 0.5 * i + r.uniform(-0.1, 0.1)
        z = r.uniform(1.7, 2.2)
        rod(0.022, z, (x, 0.05, z / 2 - 0.1), spar, top=0.012)
        for f in (0.62, 0.84):
            rod(0.014, 0.5 * (1.5 - f), (x, 0.03, z * f), spar, (0, 90 + r.uniform(-4, 4), 0))
        strands([[(x, 0.05, z * 0.94), (x - 0.42, 0.05, -0.1)], [(x, 0.05, z * 0.94), (x + 0.42, 0.05, -0.1)]], rope, 0.007, smooth=False)
        rod(0.012, 0.1, (x, 0.05, z - 0.06), spar)
        net(np.array([[(x + 0.2 * q, 0.05 + 0.03 * math.sin(5 * q + i), z - 0.12 - 0.02 * q), (x + 0.2 * q, 0.05 + 0.03 * math.sin(5 * q + i), z - 0.23 + 0.03 * q)] for q in np.linspace(0, 1, 9)]), lin(r.choice(['#b5533c', '#e2b45a', '#3f7f86'])), mat('bunting', lambda: toned(0.7, 0.0)))
    sea(h, z=-0.12, near=-6, reach=40, high=0.7, seed=seed)
    lens = 50
    c = camera((0, -4.6, 1.02), (0, 0, 0.92), lens=lens, up='Y')
    c.data.shift_y = -0.02


def painted_clay_(r):
    from captains import painted_clay
    return painted_clay(r, 0.0, 0.5, 0.2)


def rope(line, out, turns, thick, high):
    """One of three strands that are laid round one another. It goes along points on a
    [line] that comes back to where it began, and [out] is which way is outwards there."""
    hemp = mat('hemp', lambda: grained('#a07c48', '#ecd6a4', (60, 60, 60), 0.4, 0.85, coat=0, deep=0.01))
    lines = []
    for k in range(3):
        a = TAU * (np.linspace(0, turns, len(line), endpoint=False) + k / 3)
        side = line + out * thick * np.cos(a)[:, None]
        pts = np.column_stack([side, high + thick * np.sin(a)])
        lines.append([tuple(p) for p in np.vstack([pts, pts[:1]])])
    strands(lines, hemp, 1.2 * thick, smooth=False)


def tile_frame():
    """Goes round a harbour: boards with a rope along them, and a plate of brass for what
    it is worth. The tile is 2 units across."""
    lit(strength=0.6, sun=2.8)
    oak = [mat(f'oak{i}', lambda: wood(30 + i, '#4a2c18', '#8a5a34', 'x' if i < 2 else 'y', 0.5, 0.3)) for i in range(4)]
    w = 0.13
    for i, m in enumerate(oak):
        # Cut aslant where two of them meet.
        board = Polygon([(-1, 1), (1, 1), (1 - w, 1 - w), (-1 + w, 1 - w)]).buffer(-0.004)
        solid(turned(board, (0, 180, 90, 270)[i]), 0.09, (0, 0, 0), m, 0.012)
    q = 1 - w - 0.015
    line = Outline_([(-q, -q), (q, -q), (q, q), (-q, q)], 0.1)
    s = np.linspace(0, line.total, 900, endpoint=False)
    rope(line.at(s), line.out(s), round(line.total / 0.17), 0.02, 0.06)
    x, y = PLATE
    rod(PLATE_R + 0.045, 0.07, (x, y, 0.09), brass('#e9ab3a', 0.28), round=0.02, sides=96)
    rod(PLATE_R - 0.01, 0.03, (x, y, 0.118), paint('#0f2c35', rough=0.75, coat=0), round=0.005, sides=96)
    ring(PLATE_R + 0.012, 0.022, (x, y, 0.13), brass('#ffd070', 0.22))
    for a, b in ((-1, 1), (1, 1), (-1, -1)):
        rod(0.045, 0.03, (a * (1 - w / 2), b * (1 - w / 2), 0.095), brass(), round=0.01)


# Where the points are on a tile: the middle of that and how far it goes.
PLATE = (0.536, -0.484)
PLATE_R = 0.36


def Outline_(points, r):
    from vessels import Outline, rounded
    return Outline(rounded(points, r, 8))


# ---- the backs of the cards

LEATHER = {1: ('#2d6f70', '#8fc7bd'), 2: ('#8f5a34', '#e6b982'), 3: ('#573560', '#c39acb')}


# How far the studs on the back of a card are from its left edge, and from each other, for a
# card that is 1 wide. They are in the half of it that is seen in a draw pile, and where the
# dots of one that is in a hand are.
STUDS = 0.29, 0.273


def _marks(tier, w):
    """What is pressed into the leather, from 0 to 1, for a card [w] wide."""
    h = round(w * HIGH)
    k = 3
    im = Image.new('L', (w * k, h * k), 0)
    d = ImageDraw.Draw(im)
    s = w * k
    thick = round(0.011 * s)
    if tier == 1:
        # Waves, each row before the one above it.
        r = 0.125 * s
        for j in range(-1, int(h * k / (r * 0.5)) + 4):
            y = j * r * 0.5 + r * 0.2
            for i in range(-1, 6):
                x = (i + 0.5 * (j % 2)) * 2 * r * 0.8
                d.ellipse((x - r * 0.8, y - r * 0.8, x + r * 0.8, y + r * 0.8), fill=0, outline=255, width=thick)
                for f in (0.54, 0.28):
                    d.ellipse((x - r * f, y - r * f, x + r * f, y + r * f), outline=255, width=round(thick * 0.8))
    elif tier == 2:
        # A net, with a knot wherever two ropes cross.
        a, b = 0.2 * s, 0.2 * s
        for sgn in (-1, 1):
            for i in range(-12, 24):
                pts = [(i * a + sgn * q * a, q * b) for q in (-1, 12)]
                d.line([(x, y) for x, y in pts], fill=255, width=round(thick * 1.25))
        for j in range(0, 18):
            for i in range(-1, 8):
                x, y = (i + 0.5 * (j % 2)) * a, j * b / 2
                q = 0.026 * s
                d.ellipse((x - q, y - q, x + q, y + q), fill=255)
    else:
        # Stars, with one under each of the studs.
        a = 0.25 * s
        for j in range(-8, 9):
            for i in range(-3, 4):
                x, y = (0.5 + (i + 0.5 * (j % 2)) * (0.5 - STUDS[0])) * s, (HIGH + j * STUDS[1]) / 2 * s
                for turn, far, near in ((45, 0.19, 0.07), (0, 0.36, 0.085)):
                    pts = []
                    for m in range(8):
                        t = math.radians(turn + 45 * m)
                        q = (far if m % 2 == 0 else near) * a
                        pts.append((x + q * math.sin(t), y - q * math.cos(t)))
                    d.polygon(pts, fill=255)
                q = 0.045 * a
                d.ellipse((x - q, y - q, x + q, y + q), fill=0)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def back(tier):
    """Leather that a pattern is pressed into, with a line of gold round it, and studs
    of brass that count the tier."""
    lit(strength=0.5, sun=2.3)
    w = 1000
    h = round(w * HIGH)
    deep, _ = LEATHER[tier]
    marks = _marks(tier, w)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) / w
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, HIGH - y))
    r = np.random.default_rng(tier)
    grain = rough_field(max(w, h), 16, tier)[:h, :w] * 0.5 + rough_field(max(w, h), 5, tier + 5)[:h, :w] * 0.5
    wear = rough_field(max(w, h), 300, tier + 9)[:h, :w]
    inside = np.clip((edge - 0.093) / 0.006, 0, 1)
    marks = marks * inside
    base = np.array([int(deep[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
    a = base * (1 + 0.10 * wear + 0.05 * grain)[..., None] * (1 - 0.34 * marks)[..., None]
    a *= (1 - 0.3 * np.clip(1 - edge / 0.07, 0, 1))[..., None]
    height = 0.5 + 0.10 * grain - 0.42 * marks
    im, up = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), Image.fromarray(np.clip(height * 255, 0, 255).astype(np.uint8))
    bpy.ops.mesh.primitive_plane_add(size=1)
    o = bpy.context.object
    o.scale = (2.0, 2 * HIGH, 1)
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(pictured(im, (1.0, HIGH), rough=0.5, coat=0.12, bump=up, deep=0.055))
    gilt = brass('#f0b545', 0.3)
    for d, t in ((0.15, 0.0125), (0.185, 0.006)):
        line = Outline_([(-1 + d, -HIGH + d), (1 - d, -HIGH + d), (1 - d, HIGH - d), (-1 + d, HIGH - d)], 0.09)
        s = np.linspace(0, line.total, 240, endpoint=False)
        pts = [(*p, 0.004) for p in line.at(s)]
        strands([pts + pts[:1]], gilt, t, smooth=False)
    # The studs, one under another in the left half, which is what is seen of a back in a draw pile.
    x0, apart = STUDS
    for i in range(tier):
        y0 = (i - (tier - 1) / 2) * apart * 2
        lathe([(0.0, 0.13), (0.07, 0.122), (0.12, 0.095), (0.15, 0.05), (0.158, 0.03), (0.2, 0.028), (0.21, 0.0)], (-1 + 2 * x0, y0, 0), brass('#f6bd4d', 0.22), steps=72)
    camera((0, 0, 9), ortho=2 * HIGH)


# ---- the bay

def bay(upright):
    """What is behind the first screen: the island on the left, a galleon that makes for
    it, and all the sea between them."""
    day = Hour('#1f8fb4', '#63c1cf', '#e6f6e4', '#ffffff', '#0f8f9c', '#fff4da', 3.3)
    heavens(day, 12, 0.95, 1.0, spread_=0.42)
    daylight(day, 3.3, (0.5, 0.75, -0.8))
    before = set(bpy.data.objects)
    ship.skull_island('#b39d80', '#1a120e', '#3c9a3c', '#f0dba6')
    isle = group([o for o in bpy.data.objects if o not in before and o.parent is None and o.type in ('MESH', 'CURVE')])
    before = set(bpy.data.objects)
    # Dark, with a stripe as golden as the title and the button that starts a game.
    g = ship.galleon('#eaa615', '#fbf1dc', flag='#17161a', dark='#0f0b0a', light='#3a2a22', line='#0f0b0a')
    before2 = set(bpy.data.objects)
    small = ship.galleon('#8a5a34', '#f4e6cc', emblem=False)
    if upright:
        isle.location, isle.scale, isle.rotation_euler = (-1.55, 6.2, -0.05), (1.5,) * 3, (0, 0, math.radians(14))
        g.location, g.scale, g.rotation_euler = (1.0, 0.6, 0.0), (0.98,) * 3, (math.radians(2), math.radians(-3), math.radians(214))
        # Far off between the two, where it is behind neither.
        small.location, small.scale, small.rotation_euler = (0.45, 50, 0.0), (1.15,) * 3, (0, 0, math.radians(226))
        foam = [(-1.55, 6.3, 1.75), (1.0, 0.6, 0.62)]
    else:
        isle.location, isle.scale, isle.rotation_euler = (-4.6, 4.4, -0.05), (1.62,) * 3, (0, 0, math.radians(20))
        g.location, g.scale, g.rotation_euler = (4.1, 1.6, 0.0), (1.42,) * 3, (math.radians(2), math.radians(-3), math.radians(206))
        small.location, small.scale, small.rotation_euler = (1.4, 19, 0.0), (1.2,) * 3, (0, 0, math.radians(200))
        foam = [(-4.6, 4.5, 1.9), (4.1, 1.6, 0.9)]
    sea(day, z=0.02, near=-7, reach=70, high=1.25, seed=5, foam=foam, spread_=1.5)
    # Gulls.
    white = paint('#ffffff', rough=0.7, coat=0)
    r = random.Random(6)
    for x, y, z, s in ((-1.6, 5, 4.1, 0.34), (-0.9, 6, 4.5, 0.26), (1.4, 5, 3.7, 0.3), (0.2, 8, 4.4, 0.22)):
        x = x * (0.5 if upright else 1)
        line = [(-1, 0, -0.02, 0.25), (-0.5, 0, 0.42, 0.8), (-0.12, 0, 0.1, 1.2), (0.12, 0, 0.1, 1.2), (0.55, 0, 0.4, 0.8), (1, 0, 0.0, 0.25)]
        strands([[(x + a * s, y, z + c * s * 1.2, d) for a, b, c, d in line]], white, 0.06 * s)
    c = camera((0, -8.4, 1.75), (0, 0, 1.75), lens=30 if not upright else 40, up='Y')
    c.data.shift_y = 0.045 if not upright else 0.09
