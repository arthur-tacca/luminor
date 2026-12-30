"""The ship of Plunder. It is on some of the cards and out at sea behind everything.
Its bow is to the right and it is a good two units long. The water is at z = 0."""
from sculpt import *
from captains import painted_clay, skull_and_bones


def _hull(band_, dark='#3b2013', light='#7b4a28', line='#e8a92c'):
    n, m = 360, 160
    s, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m), indexing='ij')
    x = -1.05 + 2.0 * s + 0.16 * s ** 3 * (1 - v) - 0.1 * (1 - s) ** 3 * (1 - v)
    top = 0.2 + 0.36 * np.clip((0.42 - s) / 0.42, 0, 1) ** 1.3 + 0.17 * np.clip((s - 0.55) / 0.45, 0, 1) ** 1.6
    keel = -0.3 + 0.32 * np.clip((s - 0.72) / 0.28, 0, 1) ** 2.2 + 0.12 * np.clip((0.12 - s) / 0.12, 0, 1)
    broad = 0.29 * np.clip(1 - np.clip((s - 0.5) / 0.5, 0, 1) ** 2.6, 0, 1) ** 0.62 * (0.8 + 0.2 * np.clip(s / 0.35, 0, 1))
    z = top + (keel - top) * v
    y = broad * (1 - v ** 3.2) ** 0.55 * (0.82 + 0.5 * np.sin(math.pi * np.clip(v * 1.05, 0, 1)) ** 1.2 * 0.6)
    # Planks along it, and a band with a line on both sides, which is of gold for most.
    lines = np.abs(((z - 0.10 * (top - 0.2)) * 17) % 1 - 0.5)
    tone = lin(dark) + (lin(light) - lin(dark)) * (0.35 + 0.65 * np.clip(lines * 5, 0, 1))[..., None]
    row = z - 0.32 * (top - 0.2)
    at = lambda a, b: np.clip((row - a) / 0.008, 0, 1) * np.clip((b - row) / 0.008, 0, 1)
    tone = tone + (lin(band_) - tone) * at(0.055, 0.125)[..., None]
    for a in (0.04, 0.125):
        tone = tone + (lin(line) - tone) * at(a, a + 0.016)[..., None]
    # Without a coat, as a few specks of the sun are seen in that where it is dark.
    m_ = mat('hull', lambda: toned(0.5, 0.0))
    out = []
    for side_ in (-1, 1):
        out.append(net(np.stack([x, side_ * y, z], -1), tone, m_))
    # The deck, and the stern with its windows.
    out.append(net(np.stack([np.stack([x[:, 0], -y[:, 0], z[:, 0] - 0.05], -1), np.stack([x[:, 0], y[:, 0], z[:, 0] - 0.05], -1)], 1), lin('#a9794a'), m_))
    back = np.stack([np.stack([x[0], -y[0], z[0]], -1), np.stack([x[0], y[0], z[0]], -1)], 1)
    out.append(net(back, lin('#5a3018'), m_))
    return out, (s[:, 0], x[:, 0], y[:, 0], top[:, 0])


def _sail(yard, wide, foot, high, belly, colour, turn, stripe=None, emblem=None, seams=7, torn=0.0):
    """Hangs from the middle of a [yard], and is blown out."""
    n, m = 60, 44
    u, v = np.meshgrid(np.linspace(-1, 1, n), np.linspace(0, 1, m), indexing='ij')
    w = wide + (foot - wide) * v
    across = u * w
    out = belly * np.sin(math.pi * np.clip(0.06 + 0.9 * v, 0, 1)) ** 0.8 * (1 - 0.72 * u ** 2)
    down = high * v * (1 - 0.14 * (1 - u ** 2) * v) - torn * v ** 6 * np.abs(np.sin(u * 19)) * 0.12
    p = np.stack([out, across, -down], -1)
    tone = np.ones((*u.shape, 3)) * lin(colour)
    seam = np.clip(np.abs(((u + 1) / 2 * seams) % 1 - 0.5) * 14 - 6.1, 0, 1)
    tone = tone * (1 - 0.22 * seam)[..., None]
    if stripe:
        k = np.clip((np.abs(np.abs(u) - 0.52) < 0.15).astype(float), 0, 1)
        tone = tone + (lin(stripe) - tone) * k[..., None]
    o = net(p, tone, mat('canvas', lambda: toned(0.8, 0.0, (40, 0.12), Transmission_Weight=0.0)))
    bits = [o]
    if emblem:
        k, ink = emblem
        for e in solid(skull_and_bones(k), 0.006, (0, 0, 0), ink, 0.002):
            for q in e.data.vertices:
                a, b, c = q.co
                vv = np.clip((high * 0.46 - b) / high, 0, 1)
                uu = a / (wide + (foot - wide) * vv)
                f = belly * math.sin(math.pi * min(1, 0.06 + 0.9 * vv)) ** 0.8 * (1 - 0.72 * uu * uu)
                q.co = (f + 0.012 + c, -a, -high * vv)
            e.data.update()
            bits.append(e)
    bits.append(rod(0.018, 2 * wide * 1.12, (-0.012, 0, 0.012), mat('spar', lambda: wood(3, '#4e2e19', '#94622f', 'y', 0.5, 0.2)), (90, 0, 0)))
    return group(bits, yard, (0, 0, turn))


def galleon(paint_, sails='#efe3c8', flag=None, ink='#2a211c', brace=26, emblem=True, torn=0.0, lamps=None, **hull_):
    """With a band of one colour along it, and flags of that or another. What else its hull
    has of its own is for [_hull]."""
    from barrels import GOLD
    before = set(bpy.data.objects)
    hull, (s, x, y, top) = _hull(paint_, **hull_)
    spar = mat('spar', lambda: wood(3, '#4e2e19', '#94622f', 'y', 0.5, 0.2))
    flag = flag or paint_
    # As little of a mirror as the doubloons are: it was green with a blue sky in it.
    gilt = mat('gilt', lambda: nodes('gilt', Base_Color=rgb('#ffc21a'), **GOLD)[0])
    rail = lambda q, up: (float(np.interp(q, s, x)), float(np.interp(q, s, y)), float(np.interp(q, s, top)) + up)
    for d in (-1, 1):
        strands([[(rail(q, 0.03)[0], d * rail(q, 0)[1], rail(q, 0.03)[2]) for q in np.linspace(0, 1, 40)]], gilt, 0.014)
        # Ports with the guns run out.
        for q in np.linspace(0.2, 0.74, 7):
            px, py, _ = rail(q, 0)
            z = 0.045 + 0.32 * (float(np.interp(q, s, top)) - 0.2)
            wide = py * 1.02 + 0.012
            box((0.075, 0.02, 0.062), (px, d * wide, z), paint('#1a0f0a', rough=1, coat=0), 0.004)
            box((0.085, 0.012, 0.03), (px, d * (wide + 0.022), z + 0.046), paint(paint_, rough=0.5), 0.004, turn=(d * 35, 0, 0))
            rod(0.016, 0.09, (px, d * (wide + 0.035), z - 0.004), mat('gun', lambda: paint('#24262c', rough=0.35, metal=0.8, coat=0.2)), (90, 0, 0))
    # Windows and lanterns at the stern.
    lamp = mat('lit', lambda: glow(lamps or '#ffd27a', 2.6))
    for row, z in enumerate((0.42, 0.27)):
        for d in (-1, 1):
            for i in range(3):
                q = 0.03 + 0.055 * i
                px, py, _ = rail(q, 0)
                box((0.052, 0.012, 0.075), (px, d * (py * 1.0 + 0.008), z), lamp, 0.006)
        for i in (-1, 0, 1):
            box((0.012, 0.075, 0.075), (-1.16 + 0.03 * row, i * 0.12, z), lamp, 0.006)
    for d in (-1, 0, 1):
        rod(0.008, 0.12, (-1.16, d * 0.17, 0.62), gilt)
        ball(0.04, (-1.16, d * 0.17, 0.7), lamp)
        rod(0.045, 0.03, (-1.16, d * 0.17, 0.745), gilt, top=0.004)
    # Masts with what hangs on them.
    cloth_ = sails
    ink_ = mat('ink', lambda: paint(ink, rough=0.8, coat=0))
    ropes = []
    for mx, tall, big, crest in ((0.02, 1.72, 1.0, True), (0.58, 1.52, 0.86, False), (-0.62, 1.42, 0.68, False)):
        foot = 0.12 if mx > -0.5 else 0.4
        # It goes on above its top sail, for the flag and the ropes there to be clear of that.
        deep = 0.17 if crest else 0.11
        peak = (tall if mx > -0.5 else 1.6) + deep + 0.12
        rod(0.034, peak - foot, (mx, 0, (peak + foot) / 2), spar, top=0.016)
        rows = ((0.40, 0.56, 0.62, 0.5, 0.2), (0.96, 0.42, 0.53, 0.44, 0.17), (1.4, 0.3, 0.39, 0.32, 0.12)) if mx > -0.5 else ((0.92, 0.36, 0.48, 0.4, 0.15), (1.28, 0.26, 0.34, 0.3, 0.11))
        for i, (low, wide, foot_, high, belly) in enumerate(rows):
            z = 0.1 + (low + high) * (tall - 0.1) / 1.72 if mx > -0.5 else low + 0.32
            _sail((mx + 0.045, 0, z), wide * big * 0.78, foot_ * big * 0.78, high * tall / 1.72 * 1.02, belly * big, cloth_, brace,
                  emblem=(0.17 * big, ink_) if emblem and crest and i == 1 else None, torn=torn)
        platform = 0.1 + 0.925 * (tall - 0.1) / 1.72 * 1.02
        rod(0.075, 0.05, (mx, 0, platform), spar, top=0.09)
        # A flag at the top, and ropes to the sides, which are behind all of its sails.
        n = 30
        u = np.linspace(0, 1, n)
        yy = 0.03 * np.sin(u * 8 + mx * 5) * u
        size = 0.34 if crest else 0.24
        z0 = peak + 0.01
        strip_ = np.stack([np.stack([mx + size * u, yy, z0 - 0.02 * u + 0 * u], -1), np.stack([mx + size * u, yy, z0 - deep * (1 - 0.25 * u) - 0.02 * u], -1)], 1)
        net(strip_, lin(flag), mat('bunting', lambda: toned(0.7, 0.0)))
        for d in (-1, 1):
            for k in range(5):
                q = 0.5 + 0.5 * mx + 0.03 * (k - 1.5)
                px, py, pz = rail(min(0.97, max(0.02, (mx + 1.05) / 2.05 + 0.035 * (k - 5))), 0.03)
                ropes.append([(mx, 0, platform - 0.025), (px, d * py, pz)])
    # The bowsprit, with a rope from there that is before all the sails, and a small one on that.
    strands([[(0.86, 0, 0.32), (1.56, 0, 0.62)]], spar, 0.03, smooth=False)
    stay = np.array([(1.55, 0, 0.62), (0.58, 0, 1.62)])
    p, q = (w[..., None] for w in np.meshgrid(np.linspace(0, 1, 60), np.linspace(0, 1, 60), indexing='ij'))
    luff = stay[0] + (stay[1] - stay[0]) * (0.05 + 0.48 * p) - (0, 0, 0.015)
    clew = np.array((1.0, 0.05, 0.47))
    w = luff + (clew - luff) * q + np.array([0, 0.08, 0]) * np.sin(math.pi * p) * np.sin(math.pi * q)
    # Its seams go across from the edge behind.
    leech = luff[-1, 0] - clew
    seam = np.clip(np.abs(((w - clew) @ leech / (leech @ leech) * 4) % 1 - 0.5) * 14 - 6.1, 0, 1)
    net(w, lin(cloth_) * (1 - 0.22 * seam)[..., None], mat('canvas', lambda: toned(0.8, 0.0, (40, 0.12))))
    ropes += [stay.tolist(), [(-1.1, 0, 0.55), (-0.62, 0, 1.3)], [(0.58, 0, 1.6), (0.02, 0, 1.82)], [(0.02, 0, 1.6), (-0.62, 0, 1.68)]]
    strands(ropes, paint('#3a2a1c', rough=0.9, coat=0), 0.0055, smooth=False)
    return group([o for o in bpy.data.objects if o not in before and o.parent is None])


# ---- what else there is at sea

def palm(at, size=1.0, lean=(0.3, 0.0), seed=0, leaf_='#3f8f3a', trunk='#8a6238'):
    r = random.Random(seed)
    x, y, z = at
    top = np.array([x + lean[0] * size, y + lean[1] * size, z + size])
    line = [(x, y, z - 0.05 * size), (x + 0.12 * lean[0] * size, y + 0.1 * lean[1] * size, z + 0.45 * size), tuple(top)]
    strands([[(*p, k) for p, k in zip(line, (1.25, 1, 0.8))]], paint(trunk, rough=0.8, coat=0), 0.045 * size)
    verts, faces, tones = [], [], []
    for i in range(11):
        a = TAU * i / 11 + r.uniform(-0.2, 0.2)
        way = np.array([math.cos(a), math.sin(a), 0])
        beside = np.array([-math.sin(a), math.cos(a), 0])
        long, up = size * r.uniform(0.5, 0.66), r.uniform(0.18, 0.5)
        n = 13
        base = len(verts)
        for k in range(n):
            t = k / (n - 1)
            mid = top + way * long * t + np.array([0, 0, long * (up * t - 1.05 * t * t)])
            w = 0.16 * size * math.sin(math.pi * min(1, 0.1 + 0.92 * t)) ** 0.7 * (1 if k % 2 else 0.5)
            verts += [tuple(mid + beside * w - np.array([0, 0, w * 0.6])), tuple(mid), tuple(mid - beside * w - np.array([0, 0, w * 0.6]))]
            c = lin(leaf_) * (0.7 + 0.6 * t)
            tones += [c * 0.85, c * 1.15, c * 0.85]
            if k:
                b = base + 3 * k
                faces += [(b - 3, b - 2, b + 1, b), (b - 2, b - 1, b + 2, b + 1)]
    sheet(verts, faces, tones, mat('palm', lambda: toned(0.5, 0.2)))
    for i in range(3):
        a = TAU * i / 3 + 0.4
        ball(0.05 * size, tuple(top + np.array([0.06 * math.cos(a), 0.06 * math.sin(a), -0.05]) * size), paint('#4a2f1c', rough=0.7, coat=0.1))


def rocky(c, amount=0.05, scale=2.4, seed=3):
    """Cracked and worn, with ledges."""
    def worn(p):
        q = p.copy()
        q[:, 2] *= 2.2
        return amount * (rough(p, scale, seed, 4) + 0.55 * np.abs(rough(q, scale * 1.6, seed + 2, 3)))
    c.worked(worn)
    return c


def skull_island(rock='#9a8a72', dark='#2a221c', leaf_='#3f8f3a', sand='#e8cf96', eyes=None):
    """An island that looks like a skull, about two units wide and as high. Its mouth
    is a cave that the sea goes into."""
    c = Clay(rock)
    c.add(lump((0, 0.35, 0.78), (0.86, 0.8, 0.74)), rock)
    c.add(lump((0, -0.05, 0.3), (0.56, 0.5, 0.4)), rock, 0.2)
    c.add(both(lambda s: lump((s * 0.58, -0.02, 0.5), (0.24, 0.28, 0.18))), rock, 0.12)
    c.add(limb([(-0.62, -0.18, 0.86), (0, -0.36, 0.8), (0.62, -0.18, 0.86)], [0.13, 0.12, 0.13]), rock, 0.12)
    c.cut(both(lambda s: lump((s * 0.33, -0.42, 0.6), (0.235, 0.44, 0.2), (0, s * 12, 0))), dark, 0.05)
    c.cut(both(lambda s: lump((s * 0.075, -0.46, 0.32), (0.07, 0.24, 0.13), (0, s * -18, 0))), dark, 0.03)
    c.cut(lump((0, -0.5, -0.05), (0.33, 0.6, 0.17)), dark, 0.05)
    for x in (-0.22, -0.075, 0.075, 0.22):
        c.add(block((x, -0.46 + 0.6 * x * x, 0.1), (0.115, 0.14, 0.2), 0.035), '#c9b992', 0.02)
    rocky(c, 0.045)
    c.add(lump((0.1, 0.1, -0.16), (1.35, 0.85, 0.2)), sand, 0.06, 0.05)
    c.cut(lump((0, -0.85, -0.05), (0.42, 0.75, 0.13)), None, 0.05)
    green = lin(leaf_)

    def grown_over(p, was, out):
        k = np.clip((out[:, 2] - 0.42 + 0.35 * rough(p, 5, 2)) / 0.2, 0, 1) * np.clip((p[:, 2] - 0.72 + 0.12 * rough(p, 3, 6)) / 0.12, 0, 1)
        stain = np.clip(rough(p * np.array([1, 1, 0.25]), 5, 9), 0, 1) * 0.3
        c_ = was * (1 - stain)[:, None]
        return c_ + (green * (0.75 + 0.5 * (rough(p, 12, 3) * 0.5 + 0.5))[:, None] - c_) * k[:, None]
    c.dyed(grown_over)
    c.mesh(mat('rock', lambda: painted_clay(0.75, 0.0, 0.7, 0.25, (30, 0.25))), 0.016)
    for i, (x, y, s, l) in enumerate(((-0.42, 0.05, 0.5, -0.4), (0.1, 0.2, 0.62, 0.2), (0.5, 0.1, 0.46, 0.5), (-0.1, 0.4, 0.5, -0.2))):
        palm((x, y, 1.36 - 0.55 * x * x), s, (l, -0.1), i, leaf_)
    palm((1.02, -0.2, 0.0), 0.62, (0.4, -0.1), 7, leaf_)
    palm((-1.0, -0.1, 0.0), 0.5, (-0.4, -0.1), 8, leaf_)
    if eyes:
        for s in (-1, 1):
            ball(0.07, (s * 0.33, -0.12, 0.6), glow(eyes, 6))


def fort(t_paint, stone='#b0a189', dark='#2b2420', leaf_='#3f8f3a', lamp='#ffcf70'):
    """Walls on a rock, with a tower."""
    c = Clay('#83735e')
    c.add(lump((0, 0.3, -0.05), (1.05, 0.8, 0.42)), None)
    c.add(lump((-0.5, 0.1, -0.1), (0.6, 0.6, 0.34)), None, 0.1)
    c.add(lump((0.55, 0.15, -0.12), (0.62, 0.5, 0.3)), None, 0.1)
    rocky(c, 0.07, 2.0, 5)
    c.dyed(lambda p, was, out: was + (lin(leaf_) * (0.7 + 0.5 * (rough(p, 10, 3) * 0.5 + 0.5))[:, None] - was) * (np.clip((out[:, 2] - 0.6 + 0.3 * rough(p, 5, 2)) / 0.2, 0, 1) * np.clip((p[:, 2] - 0.1) / 0.1, 0, 1))[:, None])
    c.mesh(mat('rock', lambda: painted_clay(0.75, 0.0, 0.7, 0.25, (30, 0.25))), 0.018)
    w = Clay(stone)

    def tower(x, y, r, low, high):
        w.add(bar((x, y, low), (x, y, high - 0.02), r * 1.06, r), None, 0.01)
        w.add(also(lump((x, y, high), (r * 1.16, r * 1.16, 9)), side((0, 0, high + 0.09), (0, 0, 1)), side((0, 0, high - 0.02), (0, 0, -1))), None, 0.015)
        w.cut(also(lump((x, y, high), (r * 0.94, r * 0.94, 9)), side((0, 0, high + 0.0), (0, 0, -1))), None, 0.005)
        for i in range(10):
            a = TAU * i / 10
            w.cut(block((x + r * 1.1 * math.cos(a), y + r * 1.1 * math.sin(a), high + 0.09), (0.3 * r + 0.02, 0.2 * r + 0.02, 0.1), 0.005, (0, 0, math.degrees(a) + 90)), None, 0.005)
    tower(-0.1, 0.35, 0.3, 0.1, 1.42)
    tower(-0.72, 0.1, 0.2, 0.0, 0.76)
    tower(0.68, 0.12, 0.22, 0.0, 0.82)
    w.add(block((0, 0.12, 0.38), (1.36, 0.3, 0.56), 0.01), None, 0.01)
    for i in range(6):
        w.add(block((-0.45 + 0.18 * i, 0.0, 0.7), (0.1, 0.06, 0.1), 0.008), None, 0.006)
    # A gate, windows and openings for the guns.
    gate = [bar((0.02, -0.06, 0.2), (0.02, -0.06, 0.34), 0.115)]
    w.cut(gate, dark, 0.01)
    for x, y, z in ((-0.1, 0.03, 1.12), (-0.24, 0.06, 0.92), (0.05, 0.06, 0.92), (-0.72, -0.11, 0.56), (0.68, -0.11, 0.6)):
        w.cut(lump((x, y, z), (0.035, 0.1, 0.065)), dark, 0.008)
    guns = [(-0.36, -0.04, 0.5), (0.36, -0.04, 0.5), (-0.3, -0.04, 0.3), (0.38, -0.04, 0.3)]
    w.cut([lump(p, (0.055, 0.1, 0.05)) for p in guns], dark, 0.01)

    def courses(p, was, out):
        z = p[:, 2] / 0.085
        row = np.floor(z)
        a = np.where(np.abs(p[:, 0] - (-0.1)) < 0.36, np.arctan2(p[:, 1] - 0.35, p[:, 0] + 0.1) * 0.33, p[:, 0] + p[:, 1])
        q = (a / 0.15 + 0.5 * (row % 2))
        line = np.minimum(np.abs((z % 1) - 0.5) * -1 + 0.5, (0.5 - np.abs(q % 1 - 0.5)) * 1.7)
        h = np.modf(np.sin(row * 12.9 + np.floor(q) * 78.2) * 43758.5)[0]
        return was * (1 + 0.16 * h)[:, None] * (1 - 0.34 * np.clip((0.09 - line) / 0.05, 0, 1))[:, None] * (1 - 0.2 * np.clip(rough(p, 4, 8), 0, 1))[:, None]
    w.dyed(courses)
    w.mesh(mat('stone', lambda: painted_clay(0.8, 0.0, 0.6, 0.3, (40, 0.2))), 0.011)
    iron = paint('#22242a', rough=0.35, metal=0.8, coat=0.2)
    for x, y, z in guns:
        rod(0.028, 0.16, (x, y - 0.05, z), iron, (90, 0, 0), 0.006)
    for x, y, z in ((-0.1, 0.09, 1.12), (0.05, 0.11, 0.92), (0.68, -0.06, 0.6)):
        ball(0.05, (x, y, z), glow(lamp, 4))
    # A roof on one of the towers, and the flag.
    rod(0.27, 0.34, (-0.72, 0.1, 1.02), paint(t_paint, rough=0.5, coat=0.2), top=0.01)
    rod(0.014, 0.62, (-0.1, 0.35, 1.75), paint('#5a3a20', rough=0.6))
    u = np.linspace(0, 1, 40)
    y = 0.35 + 0.05 * np.sin(u * 9) * u
    rows = np.stack([np.stack([-0.1 + 0.62 * u, y, 2.04 - 0.03 * u + 0.02 * np.sin(u * 7)], -1), np.stack([-0.1 + 0.62 * u, y, 1.7 - 0.0 * u + 0.02 * np.sin(u * 7 + 1)], -1)], 1)
    net(rows, lin(t_paint), mat('bunting', lambda: toned(0.7, 0.0)))
    palm((0.98, -0.1, 0.02), 0.5, (0.35, -0.1), 3, leaf_)
    palm((-1.05, 0.0, -0.02), 0.44, (-0.3, -0.1), 4, leaf_)


def kraken(skin, pale, dark, eye_='#f2c01e'):
    """Most of it is under water. What is not is quite enough."""
    from captains import clay, eye as eyeball, lid
    c = Clay(skin)
    c.add(lump((0.02, 0.55, 0.3), (0.62, 0.55, 0.78)), skin)
    c.add(both(lambda s: lump((0.02 + s * 0.3, 0.1, 0.24), (0.22, 0.2, 0.2))), skin, 0.1)
    c.cut(both(lambda s: lump((0.02 + s * 0.3, -0.12, 0.26), 0.13)), dark, 0.03)
    for s in (-1, 1):
        c.add(lid((0.02 + s * 0.3, 0.0, 0.26), 0.165, 14, s * -26), skin, 0.02)
        c.add(lid((0.02 + s * 0.3, 0.0, 0.26), 0.165, 38, 0, up=False), pale, 0.02)
    arms = [([(-0.62, 0.0, -0.4), (-0.78, -0.08, 0.3), (-0.5, -0.06, 0.95), (-0.78, -0.05, 1.42), (-1.0, -0.06, 1.22), (-0.86, -0.08, 1.08)], 0.19),
            ([(0.72, 0.1, -0.4), (0.92, 0.0, 0.35), (0.62, 0.02, 1.0), (0.78, 0.0, 1.5), (1.02, 0.0, 1.46), (1.0, 0.0, 1.24)], 0.19),
            ([(0.42, -0.5, -0.4), (0.66, -0.56, 0.12), (0.42, -0.56, 0.5), (0.62, -0.56, 0.74), (0.8, -0.56, 0.6)], 0.14),
            ([(-0.5, -0.55, -0.4), (-0.34, -0.6, 0.1), (-0.56, -0.6, 0.4), (-0.4, -0.6, 0.62), (-0.24, -0.6, 0.5)], 0.125),
            ([(0.05, 1.0, 0.0), (0.24, 1.0, 1.0), (-0.02, 1.0, 1.5), (0.18, 1.0, 1.86), (0.34, 1.0, 1.7)], 0.17),
            ([(1.25, 0.5, -0.4), (1.3, 0.5, 0.1), (1.1, 0.5, 0.42), (1.22, 0.5, 0.62)], 0.13),
            ([(-1.15, 0.5, -0.4), (-1.25, 0.5, 0.2), (-1.05, 0.5, 0.5), (-1.2, 0.5, 0.66)], 0.13)]
    cups = []
    from scipy.interpolate import CubicSpline
    for line, big in arms:
        n = len(line)
        c.add(limb(line, [big * (1 - 0.86 * i / (n - 1)) for i in range(n)]), skin, 0.04)
        curve = CubicSpline(np.linspace(0, 1, n), np.array(line))
        for q in np.linspace(0.2, 0.96, 15):
            p, d = curve(q), curve(q, 1)
            g = big * (1 - 0.86 * q)
            # Two rows, on the side that is turned to the viewer.
            across = np.cross(d / np.linalg.norm(d), (0, -1, 0))
            for s in (-1, 1):
                w = p + across * s * g * 0.36 + np.array([0, -g * 0.9, 0])
                cups.append((tuple(w), (math.radians(90), 0, 0), g * 0.3))
    r = random.Random(3)
    for _ in range(14):
        a, b, s = r.uniform(-1.2, 1.2), r.uniform(0.2, 1.3), r.uniform(0.05, 0.11)
        c.dye(lump((0.02 + 0.62 * math.sin(a) * math.cos(b), 0.55 - 0.55 * math.cos(a) * math.cos(b), 0.3 + 0.78 * math.sin(b)), s), pale, 0.03, 0.6)
    c.worked(lambda p: 0.007 * rough(p, 9, 5))
    c.mesh(clay(rough_=0.22, coat=0.8, wash=0.6, edge=0.3), 0.014, low=(-1.5, -0.9, -0.4), high=(1.6, 1.3, 2.05))
    laid(ring(0.8, 0.32, (0, 0, -9), paint(pale, rough=0.3, coat=0.6)), cups)
    for s in (-1, 1):
        eyeball((0.02 + s * 0.3, 0.0, 0.26), 0.16, eye_, pupil=0.42, wide=0.86)
