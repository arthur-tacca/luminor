"""The market that is behind the first screen of Bazaar: a street with a vault over it,
stalls on both sides and a gate at its end, in the evening when the lamps are lit.

It goes away from the viewer, along y. What the game is about stands in front.
"""
import baskets
import caravan
import indoors
from caravan import arch, dome, heap, lamp, upright
from sculpt import *
from voyage import heavens


class Dusk:
    """The light of the evening, for what needs to know it."""
    kind = 'dusk'
    high, mid, low, cloud, sea, sun = '#2b2450', '#a0527a', '#ffb46a', '#ffd0a0', '#3a3050', '#ffd9a8'
    stone, dyed, shade, sand = '#d2a47c', '#1f8a8c', '#7a4a44', '#e0b088'


T = Dusk()
# What is on the stalls, where it is dark and where it is light: what the game is
# about, and a few other things.
GOODS = [('#d3dae4', '#ffffff'), ('#1428b4', '#4a78ff'), ('#2f7f24', '#8ccc55'), ('#a80a12', '#f0402a'), ('#141114', '#4a433e'), ('#d98208', '#ffc437'),
         ('#a5562c', '#d98a4c'), ('#c96a1e', '#f0a03c'), ('#7d4a2c', '#a8703f'), ('#c8a878', '#ecd6ac')]
CLOTHS = [('#1f7f84', '#f0dcb4'), ('#7a2f63', '#f3d9a4'), ('#b5532e', '#f4e0b6'), ('#54407e', '#efd29c')]


def stone(k=1.0):
    r, g, b = (min(255, int(int(T.stone[i:i + 2], 16) * k)) for i in (1, 3, 5))
    tone = f'#{r:02x}{g:02x}{b:02x}'
    return mat('hall stone' + tone, lambda: grained(tone, tone, (2.2, 2.2, 2.2), 0.22, 0.85, deep=0.012))


def dark_():
    return paint('#8a4a34', rough=0.9, coat=0)


def floor(half, far):
    """Flags that many feet have made smooth."""
    x, y = np.meshgrid(np.linspace(-half - 1.4, half + 1.4, 420), np.linspace(-6, far, 1500), indexing='xy')
    wide, long = 0.86, 0.6
    row = np.floor(y / long)
    u = x / wide + 0.5 * (row % 2)
    i = np.floor(u)
    edge = np.minimum(np.minimum(u - i, 1 - u + i) * wide, np.minimum(y / long - row, 1 - y / long + row) * long)
    joint = np.clip((0.024 - edge) / 0.016, 0, 1)
    tone = 0.84 + 0.26 * (np.sin(row * 12.9 + i * 78.2) * 43758.5 % 1)
    net(np.stack([x, y, -0.014 * joint], -1), lin('#8a5f4a') * (tone * (1 - 0.6 * joint))[..., None], mat('hall floor', lambda: toned(0.34, 0.25)))


def vault(half, foot, high, near, far, step):
    """The roof, with an arch in every bay and a round hole between two of them, that the
    last of the day comes in by."""
    hull = np.array(arch(2 * half, high, 0, foot, 0.62).exterior.coords)
    hull = hull[hull[:, 1] > foot + 0.001]
    hull = hull[np.argsort(-np.arctan2(hull[:, 1] - foot, hull[:, 0]))]
    # As many points as the pattern on it needs.
    s_ = np.linspace(0, 1, 420)
    a_ = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(hull, axis=0).T))])
    hull = np.stack([np.interp(s_ * a_[-1], a_, hull[:, i]) for i in (0, 1)], 1)
    y = np.arange(near, far + 0.01, 0.03)
    pts = np.stack([np.repeat(hull[None, :, 0], len(y), 0), np.repeat(y[:, None], len(hull), 1), np.repeat(hull[None, :, 1], len(y), 0)], -1)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(hull, axis=0).T))])
    u, v = (along - along[-1] / 2)[None] / 0.62, y[:, None] / 0.62
    q = np.abs((u + v) % 1 - 0.5) * 2
    w = np.abs((u - v) % 1 - 0.5) * 2
    lines = np.clip((np.maximum(q, w) - 0.9) / 0.05, 0, 1)[..., None]
    spots = np.clip((0.2 - np.hypot(q, w)) / 0.05, 0, 1)[..., None]
    tone = lin(T.stone) * (0.78 * (1 - 0.3 * lines)) * (1 - spots) + lin('#2a8a8c') * spots
    net(pts, tone, mat('hall vault', lambda: toned(0.9, 0.0)))
    outer = arch(2 * half + 0.1, high + 0.05, 0, foot, 0.62)
    n = int((far - near) / step) + 1
    for i in range(n):
        y0 = near + step * i
        rib = outer.difference(arch(2 * half - 0.42, high - 0.24, 0, foot, 0.62)).intersection(rect(-9, foot, 9, 99))
        upright(rib, 0.34, (0, y0, 0), stone(1.02), 0.02)
        line = outer.difference(arch(2 * half - 0.30, high - 0.16, 0, foot, 0.62)).intersection(rect(-9, foot, 9, 99))
        upright(line, 0.4, (0, y0 + 0.03, 0), mat('hall band', lambda: paint('#1f7f84', rough=0.3, coat=0.6)), 0.01)
        # What it stands on.
        for s in (-1, 1):
            box((0.34, 0.46, 0.14), (s * (half - 0.1), y0 - 0.17, foot), stone(1.08), 0.02)
            box((0.3, 0.4, foot), (s * (half - 0.05), y0 - 0.17, foot / 2), stone(0.96), 0.02)
        if i < n - 1:
            rod(0.34, 0.05, (0, y0 + step / 2, foot + high - 0.12), mat('hall hole', lambda: glow('#9fb8ff', 2.4)), sides=8)
            ring(0.36, 0.05, (0, y0 + step / 2, foot + high - 0.14), stone(1.1))


def stall(s, half, y0, wide, number, r, sells=True):
    """What there is in one bay on the side [s]: a shop in the wall with shelves in it, an
    awning over that, and steps before it with what it sells."""
    main, other = CLOTHS[number % len(CLOTHS)]
    # The inside of it, which is lit.
    back = s * (half + 0.95)
    copied(once(f'joinery {s} {sells}', joinery, s, half, wide, sells), Matrix.Translation((0, y0, 0)))
    for z in SHELVES:
        y = y0 - wide * 0.4
        while y < y0 + wide * 0.4:
            h, tone = r.uniform(0.2, 0.31), JARS[r.randrange(len(JARS))]
            copied(once('jar' + tone, indoors.jar, 1.0, (0, 0, 0), tone), Matrix.Translation((back - s * 0.17, y, z + 0.02)) @ Matrix.Scale(h, 4))
            y += h * 0.72 + 0.04
    light((s * (half + 0.42), y0, 2.25), 26, '#ffb45a', 0.12)
    # The awning.
    n, k = 26, 80
    a, b = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, k), indexing='ij')
    out = 1.02
    x = s * (half - 0.02 - out * a)
    z = 2.62 - 0.5 * a - 0.09 * np.sin(math.pi * a) + 0.012 * np.sin(b * 44)
    y = y0 + (b - 0.5) * wide
    stripes = np.floor(b * 9).astype(int) % 2
    tone = np.where(stripes[..., None] == 0, lin(main), lin(other))
    cloth_ = mat('hall awning', lambda: toned(0.9, 0.0))
    net(np.stack([x, y, z], -1), tone, cloth_).modifiers.new('thick', 'SOLIDIFY').thickness = 0.012
    # What hangs down in front of it, cut in bows.
    a, b = np.meshgrid(np.linspace(0, 1, 6), np.linspace(0, 1, 163), indexing='ij')
    bow = 0.1 + 0.1 * np.abs(np.sin(b * 9 * math.pi)) ** 0.6
    front = np.stack([np.full_like(a, s * (half - 0.02 - out)), y0 + (b - 0.5) * wide, 2.12 - bow * a], -1)
    net(front, np.where((np.floor(b * 9).astype(int) % 2)[..., None] == 0, lin(main), lin(other)), cloth_).modifiers.new('thick', 'SOLIDIFY').thickness = 0.012
    if not sells:
        return
    for j, (off, high) in enumerate(STEPS):
        many = max(2, round(wide / 0.46))
        for i in range(many):
            size = 0.185 + 0.012 * j
            at = (s * (half - off - 0.05), y0 + (i - (many - 1) / 2) * wide * 0.92 / many, high + 0.025)
            basket(at, size, GOODS[(number * 3 + j * 4 + i * 7) % len(GOODS)], number + i + j)


SHELVES = (1.2, 1.62, 2.02)
JARS = ['#2f8a8c', '#a5563a', '#e9d9b4', '#7a3f6c', '#c98a3a']
# How far each step is before the wall, and how high.
STEPS = ((0.1, 0.78), (0.5, 0.46), (0.88, 0.14))
_kept = {}


def once(name, do, *a):
    """What [do] makes, made only the first time and out of the picture, to be copied."""
    if name not in _kept:
        _kept[name] = collected(do, *a)
    return _kept[name]


def joinery(s, half, wide, sells):
    """All that is of wood in a stall about y = 0, and the poles that hold up its awning."""
    back = s * (half + 0.95)
    box((0.05, wide, 2.6), (back, 0, 1.3), mat('hall inside', dark_), 0.001)
    for z in SHELVES:
        box((0.3, wide * 0.94, 0.04), (back - s * 0.16, 0, z), mat('hall shelf', lambda: wood(3, '#4a2614', '#8a5430', 'y', 0.4, 0.3)), 0.006)
    if sells:
        for q in (-1, 1):
            rod(0.024, 2.2, (s * (half - 1.0), q * wide * 0.47, 1.08), brass('#a06a20', 0.45))
        # Steps with what it sells on them.
        for off, high in STEPS:
            box((0.42, wide * 0.95, 0.05), (s * (half - off - 0.05), 0, high), mat('hall step', lambda: wood(6, '#4e2814', '#925a30', 'y', 0.4, 0.3)), 0.01)
            box((0.03, wide * 0.95, high), (s * (half - off - 0.25), 0, high / 2), mat('hall front', lambda: wood(7, '#3a1c10', '#6e3f22', 'y', 0.4, 0.3)), 0.004)


def basket(at, size, goods, seed):
    """A round one with a heap in it."""
    straw = mat('hall straw', lambda: grained('#a87a3a', '#e0b870', (3, 3, 26), 0.6, 0.8, deep=0.03))
    made = once('basket', lathe, [(0.74, 0), (0.98, 0.42), (1.06, 0.5), (1.02, 0.58), (0.92, 0.54), (0.8, 0.3)], (0, 0, 0), straw, (0, 0, 0), 40)
    copied(made, Matrix.Translation(at) @ Matrix.Rotation(seed, 4, 'Z') @ Matrix.Scale(size, 4))
    m = mat('hall goods' + goods[0], lambda: grained(*goods, (40, 40, 40), 0.5, 0.85, spread=(0.3, 0.72), deep=0.014))
    x, y, z = at
    heap(size * 0.95, size * (1.0 + 0.25 * (seed % 3) / 2), m, (x, y, z + size * 0.46), seed % 7, 0.012, n=54)


def light(at, power, tone, size=0.1):
    d = bpy.data.lights.new('lamp', 'POINT')
    d.energy, d.color, d.shadow_soft_size = power, rgb(tone)[:3], size
    o = bpy.data.objects.new('lamp', d)
    bpy.context.collection.objects.link(o)
    o.location = at
    return o


def hung(x, y, z, size, tone, power):
    """A lamp of coloured glass, and what it throws about."""
    copied(once('lamp' + tone, lamp, T, 0, 0, 0, 1.0, tone, 4.2, 1.25), Matrix.Translation((x, y, z)) @ Matrix.Scale(size, 4))
    light((x, y, z - 0.2), power, tone, 0.2)


def table(at, wide, deep, high, tone, kinds, size, turn=0):
    """In front, with a cloth on it and what the game is about."""
    x0, y0, _ = at
    before = set(bpy.data.objects)
    hang = high * 0.86
    # The cloth lies on it, and falls in folds at its front and its sides.
    u = np.linspace(-wide / 2 - hang, wide / 2 + hang, 260)
    v = np.linspace(-deep / 2 - hang, deep / 2, 130)
    uu, vv = np.meshgrid(u, v, indexing='xy')
    ox, oy = np.clip(np.abs(uu) - wide / 2, 0, None), np.clip(-vv - deep / 2, 0, None)
    drop = np.maximum(ox, oy)
    r = 0.05
    fold = np.clip(drop / 0.4, 0, 1)
    px = np.sign(uu) * (np.minimum(np.abs(uu), wide / 2) + np.where(ox >= oy, 1, 0) * (r * np.clip(drop / r, 0, 1) + fold * 0.035 * (1 + np.sin(vv * 17))))
    py = np.maximum(vv, -deep / 2) - np.where(oy > ox, 1, 0) * (r * np.clip(drop / r, 0, 1) + fold * 0.035 * (1 + np.sin(uu * 15)))
    pz = high - np.maximum(0, drop - r * 0.4)
    im = caravan.print_()
    h, w = im.shape
    much = 0.42 * im[((vv + 4) / 2.6 * w).astype(int) % h, ((uu + 4) / 2.6 * w).astype(int) % w][..., None]
    base, ink = lin(tone[0]), lin(tone[1])
    colour = base * (1 - much) + ink * much
    line = np.clip((0.03 - np.abs(hang - drop - 0.12)) / 0.008, 0, 1) + np.clip((0.012 - np.abs(hang - drop - 0.19)) / 0.006, 0, 1)
    colour = colour + (lin('#f0b545') - colour) * np.clip(line, 0, 1)[..., None]
    net(np.stack([px, py, pz], -1), colour, mat('hall cloth', lambda: toned(0.92, 0.0, (90, 0.1))))
    for i, kind in enumerate(kinds):
        v_ = baskets.vessel(kind)
        x = (i - (len(kinds) - 1) / 2) * wide / len(kinds)
        # They lean on something behind them, for all to see what is in them.
        copied(v_.made + v_.filled, Matrix.Translation((x, 0.02, high + 0.55 * size)) @ Matrix.Rotation(math.radians(33), 4, 'X') @ Matrix.Scale(size, 4))
    new = [o for o in bpy.data.objects if o not in before and o.parent is None and o.type in ('MESH', 'CURVE') and not o.hide_render]
    return group(new, (x0, y0, 0), (0, 0, turn))


def hall(tall):
    """Wide, or for a screen that is held upright."""
    _kept.clear()
    r = random.Random(11)
    heavens(T, 4, 0.8, 0.95, spread_=0.32)
    half = 1.75 if tall else 2.95
    step, bays, near = 2.9, 7, -2.2
    foot, high = (2.75, 1.85) if tall else (2.7, 2.05)
    far = near + step * bays
    floor(half, far + 1)
    vault(half, foot, high, near - step, far, step)
    # The walls, with a shop in each bay.
    shops = [arch(step * 0.72, 2.52, near + step * (i + 0.5), 0.0, 0.7) for i in range(-1, bays)]
    wall_ = rect(near - step, 0, far, foot + 0.4).difference(unary_union(shops))
    for s in (-1, 1):
        for o in solid(wall_, 0.2, (s * half + (0 if s > 0 else -0.2), 0, 0), stone(), 0.02):
            o.rotation_mode = 'QUATERNION'
            o.rotation_quaternion = Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))).to_quaternion()
        box((0.05, step * (bays + 1), foot), (s * (half + 1.02), (near - step + far) / 2, foot / 2), mat('hall inside', dark_), 0.001)
        for i in range(-1, bays):
            stall(s, half, near + step * (i + 0.5), step * 0.86, i + (2 if s > 0 else 0) + 4, r, i >= 0)
    # A gate at the end, and the city behind it.
    gate = rect(-half - 0.3, 0, half + 0.3, foot + high + 0.4).difference(arch(min(2.7, 1.62 * half), 3.3, 0, 0, 0.62))
    upright(gate, 0.3, (0, far + 0.2, 0), stone(0.94), 0.02)
    edge = arch(min(2.7, 1.62 * half) + 0.36, 3.5, 0, 0, 0.62).difference(arch(min(2.7, 1.62 * half), 3.3, 0, 0, 0.62))
    upright(edge.intersection(rect(-9, 0, 9, 9)), 0.1, (0, far - 0.02, 0), mat('hall band', None), 0.01)
    ground = mat('hall ground', lambda: paint('#5a3a50', rough=0.95, coat=0))
    box((160, 120, 0.02), (0, far + 60.6, -0.02), ground, 0.001)
    shade = mat('hall far', lambda: paint('#7a4a70', rough=0.9, coat=0))
    for x, y, r_, h in ((0.95, 46, 1.25, 2.0), (-2.5, 50, 0.8, 1.7), (3.0, 52, 0.8, 1.9)):
        rod(r_ * 0.95, h, (x, far + y, h / 2), shade)
        dome(r_, (x, far + y, h), '#6a4a80', '#f0b45a', 14)
    for x, y, h in ((-1.0, 44, 4.6), (2.75, 45, 5.2)):
        rod(0.2, h, (x, far + y, h / 2), shade, top=0.15)
        dome(0.29, (x, far + y, h), '#6a4a80', '#f0b45a', 8)
    # Lamps, all down the street.
    glass_ = ['#ffa63d', '#f2604a', '#ffc861', '#c86ab8', '#ff9a3a', '#4fc0ba']
    where = [(-0.52, 0.4, 2.62, 0.62), (0.5, 1.5, 2.95, 0.6), (-0.12, 3.0, 2.72, 0.58), (0.56, 4.3, 2.55, 0.56), (-0.6, 5.4, 2.9, 0.56), (0.1, 7.2, 2.6, 0.56), (-0.4, 9.4, 2.8, 0.56), (0.42, 11.6, 2.62, 0.56), (-0.1, 14, 2.7, 0.56)]
    for i, (x, y, z, size) in enumerate(where):
        x = x * half / 1.15
        hung(x, y, z, size, glass_[i % 6], 16)
    for s in (-1, 1):
        for i in range(3):
            x, y, z = s * half * (0.66 if not tall else 0.62), -1.4 + 2.9 * i, 3.1 - 0.12 * i
            hung(x, y, z, 0.6, glass_[(i * 2 + (s > 0) * 3) % 6], 18)
    # In front.
    if tall:
        table((0, -2.4, 0), 2.9, 0.7, 0.72, ('#17656a', '#5fb3ae'), ('white', 'blue', 'green'), 0.36)
        table((0, -3.15, 0), 2.9, 0.7, 0.2, ('#7a1546', '#c2577f'), ('red', 'black', 'wild'), 0.36)
        area((0, -6.6, 3.4), (0, -2.7, 0.6), 1.6, 80, '#fff0e0')
    else:
        table((-2.16, -3.05, 0), 1.8, 0.7, 0.8, ('#7a1546', '#c2577f'), ('white', 'blue', 'green'), 0.285, 12)
        table((2.16, -3.05, 0), 1.8, 0.7, 0.8, ('#17656a', '#5fb3ae'), ('red', 'black', 'wild'), 0.285, -12)
        for s in (-1, 1):
            area((s * 2.9, -6.4, 3.3), (s * 2.3, -3.05, 0.9), 1.4, 70, '#fff0e0')
    area((-1.5, -6.5, 4.6), (0, -2.2, 0.8), 2.2, 210, '#ffd9b0')
    area((0, far + 3, 3.4), (0, 0, 1), 2.4, 240, '#ff9a6a')
    c = camera((0, -7.6, 1.95), (0, 0, 1.95), lens=27 if not tall else 31, up='Y')
    c.data.shift_y = 0.02 if not tall else 0.03
