"""The tokens of Plunder: open barrels in the shapes of the resources, full of what
pirates carry off, and for the wild one a chest of doubloons. There are a few large
things in each, as they are to be told apart where a barrel is 6 mm across.
"""
from vessels import *

# The colour of the painted hoop of each.
HOOP = {'white': '#f6f2e6', 'blue': '#2453e0', 'green': '#22a045', 'red': '#d81e2a', 'black': '#1b1b20'}
HIGH, WALL = 0.98, 0.085
MIDDLE = 0.5 * HIGH


def inwards(z):
    """How far in the outside is at some height: it is widest at the belly."""
    return 0.115 * abs((z - MIDDLE) / (HIGH - MIDDLE)) ** 2.0


def opening(line, more=0.0):
    return line.area(inwards(HIGH) + WALL + more)


def oak():
    return mat('oak', lambda: shaded(wood(3, '#8a5427', '#cf9a5a', 'z', 0.55, 0.12)))


def iron():
    return mat('iron', lambda: nodes('iron', Base_Color=rgb('#4b4e56'), Metallic=0.85, Roughness=0.38)[0])


def hoop(line, z0, z1, thick, m):
    middle = inwards((z0 + z1) / 2) - thick
    band(line, [(inwards(z0) - thick * 0.6, z0), (middle, z0 + 0.012), (middle, z1 - 0.012), (inwards(z1) - thick * 0.6, z1),
                (inwards(z1) + 0.03, z1), (inwards(z0) + 0.03, z0)], m)


def barrel(line, kind):
    outer = [(inwards(z), z) for z in np.linspace(0.0, HIGH, 12)]
    outer[-1] = (inwards(HIGH) + 0.002, HIGH - 0.018)
    top = inwards(HIGH)
    section = outer + [(top + 0.016, HIGH), (top + WALL - 0.02, HIGH), (top + WALL, HIGH - 0.022), (inwards(0.4) + WALL, 0.4), (inwards(0.08) + WALL, 0.08)]
    walls(line, round(line.total / 0.37), section, oak(), 0.028, seed=KINDS.index(kind) + 3)
    # No light comes through between the staves.
    core = mat('core', lambda: paint('#1d1108', rough=0.95, coat=0))
    up, down = np.linspace(0.02, HIGH - 0.05, 7), np.linspace(HIGH - 0.05, 0.02, 7)
    band(line, [(inwards(z) + 0.035, z) for z in up] + [(inwards(z) + 0.05, z) for z in down], core)
    hoop(line, 0.82 * HIGH, 0.925 * HIGH, 0.02, iron())
    hoop(line, 0.51 * HIGH, 0.64 * HIGH, 0.022, paint(HOOP[kind], rough=0.32, coat=0.5))
    hoop(line, 0.18 * HIGH, 0.32 * HIGH, 0.022, iron())
    floor_(line, 0.14, 0.12, paint('#2b190d', rough=0.95, coat=0))


# ---- what is in them. Each is told the outline, and leaves its things about the
# origin. The rim is at HIGH.

def placed(o, got, size=1.0, pick=None):
    laid(o, [(at, q, size) for w, at, q in got if pick is None or w == pick])


def aslant(kind):
    """Turns a place in a barrel with the shape of that."""
    t = -math.radians(leds.TILT[kind])
    return lambda x, y: (x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t))


def nacre(near, far, film):
    m, n, l, b = nodes('pearl', Roughness=0.12, Coat_Weight=1.0, Coat_Roughness=0.04, Thin_Film_Thickness=film, Thin_Film_IOR=1.7)
    face, ramp = n.new('ShaderNodeLayerWeight'), n.new('ShaderNodeValToRGB')
    face.inputs['Blend'].default_value = 0.42
    for e, at, c in zip(ramp.color_ramp.elements, (0.12, 0.85), (near, far)):
        e.position, e.color = at, rgb(c)
    l.new(face.outputs['Facing'], ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Base Color'])
    return m


def pearls(line):
    r = random.Random(2)
    mats = [nacre(*c) for c in (('#fdf8ef', '#a8979c', 400), ('#fbe9e2', '#a78c97', 480), ('#f2f6fb', '#8f98ab', 330))]
    radii = [r.uniform(0.1575, 0.1855) for _ in range(46)]
    got = [g for g in pour(opening(line, 0.005), [(i, a, None, None) for i, a in enumerate(radii)], floor=0.24, seed=5) if g[1].z < HIGH + 0.18]
    for k, m in enumerate(mats):
        laid(ball(1, (0, 0, -9), m), [(at, q, radii[i]) for i, at, q in got if i % 3 == k])


def anchor(k):
    """Upright, about two of [k] high, round the origin."""
    arms = circle(0.62 * k, 0, -0.12 * k).difference(circle(0.42 * k, 0, -0.12 * k)).intersection(rect(-1, -1, 1, -0.2 * k))
    return unary_union([rect(-0.075 * k, -0.7 * k, 0.075 * k, 0.4 * k), rect(-0.34 * k, 0.17 * k, 0.34 * k, 0.32 * k),
                        circle(0.2 * k, 0, 0.52 * k).difference(circle(0.085 * k, 0, 0.52 * k)), arms])


def indigo(line):
    """Cakes of the dye, each stamped with an anchor in a frame."""
    size = (0.46, 0.34, 0.23)
    mats = [worn(grained(a, b, (5, 5, 5), 0.25, 0.62, spread=(0.3, 0.75), deep=0.02), '#8fb0ff') for a, b in (('#1531c8', '#2f5cff'), ('#1d3dd6', '#416dff'), ('#1029ae', '#2850f2'))]
    cakes = [box(size, (0, 0, -9), m, 0.04, segments=6) for m in mats]
    got = [g for g in pour(opening(line, 0.005), [(i % 3, 0.24, hull(cakes[0]), None) for i in range(24)], floor=0.15, seed=3, frames=200) if g[1].z < HIGH + 0.2]
    for k, o in enumerate(cakes):
        placed(o, got, pick=k)
    a, b = size[0] * 0.37, size[1] * 0.35
    mark = unary_union([rect(-a, -b, a, b).difference(rect(-a + 0.02, -b + 0.02, a - 0.02, b - 0.02)), anchor(b * 0.9)])
    for z in (size[2] / 2 - 0.006, -size[2] / 2 - 0.006):
        for o in solid(mark, 0.012, (0, 0, -9), paint('#7da2ff', rough=0.7, coat=0), 0.001):
            o.data.transform(Matrix.Translation((0, 0, z)))
            placed(o, got)


def lime_skin(i):
    return grained('#2f8a1e', '#7fc433', (3, 3, 3), 0.08, 0.28, coat=0.5, spread=(0.3, 0.8), offset=(i * 9, 0, 0), deep=0.02)


LIME = [(0, -1.09), (0.13, -1.08), (0.21, -1.0), (0.41, -0.88), (0.68, -0.65), (0.88, -0.31), (0.93, 0.0), (0.88, 0.31), (0.70, 0.63), (0.46, 0.85), (0.26, 0.98), (0.18, 1.09), (0.11, 1.16), (0, 1.17)]


def lime_face():
    """The inside of one that is cut."""
    n = 700
    im = Image.new('RGB', (n, n), '#4f9a26')
    d, c = ImageDraw.Draw(im), n / 2
    for far, tone in ((0.94, '#f3f7cf'), (0.84, '#e4f0a4')):
        d.ellipse((c - c * far, c - c * far, c + c * far, c + c * far), fill=tone)
    r, m = random.Random(1), 8
    for i in range(m):
        a, b = TAU * (i + 0.09) / m, TAU * (i + 0.91) / m
        line = [(0.16, (a + b) / 2)] + [(0.79, a + (b - a) * k / 8) for k in range(9)]
        d.polygon([(c + c * q * math.cos(t), c + c * q * math.sin(t)) for q, t in line], fill='#8fcb2c')
        for _ in range(22):
            t, q = r.uniform(a + 0.08, b - 0.08), r.uniform(0.28, 0.66)
            d.line([(c + c * q * math.cos(t), c + c * q * math.sin(t)), (c + c * (q + 0.11) * math.cos(t), c + c * (q + 0.11) * math.sin(t))], fill=r.choice(('#a9dc45', '#7ab81f', '#c3e867')), width=6)
    return im


def limes(line):
    """Laid by hand: whole ones, and two that are cut in front."""
    big = 0.29
    fruit = [lathe([(a * big, z * big) for a, z in LIME], (0, 0, -9), lime_skin(i), steps=48) for i in range(3)]
    r, at = random.Random(3), aslant('green')
    t = -math.radians(leds.TILT['green'])
    under = [(x, y, HIGH - 0.4) for x in (-0.55, 0, 0.55) for y in (-0.22, 0.22)]
    whole = [(-0.56, 0.18, 0.02, 75), (0.03, 0.24, 0.04, 100), (0.58, 0.18, 0.0, -60), (-0.6, -0.26, -0.06, 20)]
    halves = [(-0.1, -0.2, 1.06, (20, -8, 15)), (0.52, -0.2, 1.0, (18, 10, 0))]
    for i, (x, y, z) in enumerate(under):
        laid(fruit[i % 3], [((*at(x, y), z), Euler((math.radians(90), 0, r.uniform(0, 6))), 1)])
    for i, (x, y, up, way) in enumerate(whole):
        laid(fruit[(i + 1) % 3], [((*at(x, y), HIGH - 0.1 + up), Euler((math.radians(90 + r.uniform(-14, 14)), 0, math.radians(way) + t)), 1)])
    far = big * 1.1
    for x, y, size, turn in halves:
        half = lathe([(0, -far), (far * 0.35, -far * 0.95), (far * 0.7, -far * 0.72), (far * 0.93, -far * 0.35), (far, 0.0)], (0, 0, 0), fruit[0].data.materials[0])
        face = solid(circle(far), 0.006, (0, 0, -0.003), pictured(lime_face(), (far, far), rough=0.2, coat=1), 0.001)
        group([half] + face, (*at(x, y), HIGH + 0.12), turn, size)


def ripe(m, big):
    """Yellow in the hollow at the top."""
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    was = b.inputs['Base Color'].links[0].from_socket
    place, sep, ramp, mix = n.new('ShaderNodeTexCoord'), n.new('ShaderNodeSeparateXYZ'), n.new('ShaderNodeMapRange'), n.new('ShaderNodeMix')
    rim, flat, above, both = n.new('ShaderNodeVectorMath'), n.new('ShaderNodeVectorMath'), n.new('ShaderNodeMath'), n.new('ShaderNodeMath')
    rim.operation, flat.operation = 'LENGTH', 'MULTIPLY'
    flat.inputs[1].default_value = (1, 1, 0)
    l.new(place.outputs['Object'], flat.inputs[0])
    l.new(flat.outputs[0], rim.inputs[0])
    l.new(place.outputs['Object'], sep.inputs[0])
    ramp.inputs['From Min'].default_value, ramp.inputs['From Max'].default_value = 0.62 * big, 0.26 * big
    l.new(rim.outputs['Value'], ramp.inputs['Value'])
    above.operation, above.inputs[1].default_value = 'GREATER_THAN', 0.3 * big
    l.new(sep.outputs['Z'], above.inputs[0])
    both.operation = 'MULTIPLY'
    l.new(ramp.outputs[0], both.inputs[0])
    l.new(above.outputs[0], both.inputs[1])
    mix.data_type = 'RGBA'
    l.new(both.outputs[0], mix.inputs['Factor'])
    l.new(was, mix.inputs[6])
    mix.inputs[7].default_value = rgb('#e8c545')
    l.new(mix.outputs[2], b.inputs['Base Color'])
    return m


def straw(line, z, tones=('#e9cf8f', '#d3b064', '#f3e0ad')):
    """What they are packed in: pale, so that they are seen on it."""
    r = random.Random(9)
    floor_(line, inwards(z) + WALL + 0.01, z - 0.05, paint('#b08f4c', rough=0.95, coat=0))
    room = opening(line, 0.03)
    of = [[] for _ in tones]
    x0, y0, x1, y1 = room.bounds
    for _ in range(420):
        x, y, a, long = r.uniform(x0, x1), r.uniform(y0, y1), r.uniform(0, math.pi), r.uniform(0.12, 0.34)
        p, q = Point(x - long * math.cos(a), y - long * math.sin(a)), Point(x + long * math.cos(a), y + long * math.sin(a))
        if room.contains(p) and room.contains(q):
            lift = r.uniform(-0.02, 0.12)
            r.choice(of).append([(p.x, p.y, z + r.uniform(-0.03, 0.08)), (x + r.uniform(-0.03, 0.03), y + r.uniform(-0.03, 0.03), z + lift + 0.04), (q.x, q.y, z + r.uniform(-0.03, 0.08))])
    for tone, lines in zip(tones, of):
        strands(lines, paint(tone, rough=0.6, coat=0.1), 0.014)


def apple(big, i=0):
    """An apple, the stalk it hangs by and a leaf, each about the origin."""
    curve = np.array([(0, -0.675), (0.15, -0.7), (0.35, -0.825), (0.6, -0.76), (0.85, -0.475), (0.98, -0.05), (1.0, 0.25), (0.9, 0.575), (0.675, 0.79), (0.45, 0.825), (0.25, 0.74), (0.1, 0.56), (0, 0.5)])
    for _ in range(2):
        curve = np.concatenate([curve[:1]] + [np.stack([p * 0.75 + q * 0.25, p * 0.25 + q * 0.75]) for p, q in zip(curve, curve[1:])] + [curve[-1:]])
    skin = grained('#b00d17', '#ee4030', (5, 5, 0.6), 0.03, 0.18, coat=1, spread=(0.36, 0.9), offset=(i * 7, 0, 0), deep=0.01)
    fruit = lathe([tuple(p * big) for p in curve], (0, 0, -9), ripe(skin, big), steps=64)
    leaf = solid(moved(lens(big * 1.05, big * 0.52), 0, big * 0.5), 0.012, (0, 0, -9), paint('#58b030', rough=0.35, coat=0.4), 0.004)[0]
    stalk = strands([[(0, 0, 0.45 * big), (0.03 * big, 0, 0.85 * big), (0.18 * big, 0.05 * big, 1.32 * big)]], paint('#4a2e17', rough=0.8, coat=0), 0.1 * big, (0, 0, -9))
    return fruit, stalk, leaf


def apples(line):
    big, r, at_ = 0.36, random.Random(5), aslant('red')
    kinds = [apple(big, i) for i in range(3)]
    straw(line, HIGH - 0.42)
    for i, (x, y) in enumerate(at_(u, v) for u in (-0.375, 0.375) for v in (-0.375, 0.375)):
        at = Vector((x, y, HIGH - 0.06 + r.uniform(-0.02, 0.02)))
        turn = Euler((math.radians(r.uniform(6, 22)), math.radians(r.uniform(-20, 20)), r.uniform(0, 6)))
        fruit, stalk, leaf = kinds[i % 3]
        laid(fruit, [(at, turn, 1)])
        laid(stalk, [(at, turn, 1)])
        laid(leaf, [(at + turn.to_matrix() @ Vector((0.02, 0.0, big * 0.98)), (turn[0] + 0.32, turn[1], turn[2] + (0.4, 2.6, 4.6, 1.2)[i]), 1)])


def shot(line):
    """Cannonballs, two of them on six others."""
    m = grained('#17171b', '#3b3b44', (3, 3, 3), 0.2, 0.26, metal=0.6, coat=0.45, spread=(0.25, 0.85), deep=0.02)
    straw(line, HIGH - 0.4)
    big, at = 0.262, aslant('black')
    laid(ball(big, (0, 0, -9), m), [((*at(u, v), HIGH - 0.12), (0, 0, 0), 1) for u in (-0.53, 0, 0.53) for v in (-0.25, 0.25)]
         + [((*at(u, 0), HIGH - 0.12 + big * 1.35), (0, 0, 0), 1) for u in (-0.265, 0.265)])


# ---- the wild one

def skull():
    """Looking out, about two units high round the origin."""
    head = unary_union([affinity.scale(circle(0.86), 1.0, 0.86, origin=(0, 0)), rect(-0.5, -0.96, 0.5, -0.3).buffer(0.08)])
    head = moved(head, 0, 0.12)
    out = [affinity.rotate(affinity.scale(circle(0.27, s * 0.37, 0.05), 1.0, 1.08, origin=(s * 0.37, 0.05)), s * 12, origin=(s * 0.37, 0.05)) for s in (-1, 1)]
    out.append(Polygon([(0, -0.16), (0.12, -0.42), (0, -0.35), (-0.12, -0.42)]))
    out += [rect(x - 0.028, -1.0, x + 0.028, -0.62) for x in (-0.24, 0, 0.24)]
    return head.difference(unary_union(out))


def coin(far, thick, draft=False):
    """A doubloon: both of its faces and its edge."""
    n = 150 if draft else 260
    line = np.linspace(-far, far, n)
    u, v = np.meshgrid(line, line[::-1])
    d = np.hypot(u, v)
    from scipy.ndimage import gaussian_filter
    face = gaussian_filter(mask(affinity.scale(skull(), 0.58 * far, 0.58 * far, origin=(0, 0)), n, far), n / 220)
    z = thick / 2 + far * (0.1 * face + 0.075 * np.clip((d - far * 0.86) / (far * 0.03), 0, 1) - 0.03 * np.clip((d - far * 0.955) / (far * 0.04), 0, 1))
    keep = d < far * 0.997
    struck = mat('struck', lambda: shaded(nodes('struck', Base_Color=(1, 1, 1, 1), Metallic=1.0, Roughness=0.27)[0]))
    up, down = relief(z, far, struck, (0, 0, -9), keep=keep), relief(z, far, struck, (0, 0, -9), keep=keep)
    light = np.clip(face * 1.4 + np.clip((d - far * 0.85) / (far * 0.02), 0, 1), 0, 1)[..., None]
    tone = lin('#ffc23a') * light + lin('#b8690c') * (1 - light)
    for o in (up, down):
        a = o.data.color_attributes.new('tone', 'FLOAT_COLOR', 'POINT')
        c = np.ones((n * n, 4), np.float32)
        c[:, :3] = tone.reshape(-1, 3)
        a.data.foreach_set('color', c.ravel())
    down.data.transform(Matrix.Rotation(math.pi, 4, 'X'))
    side = lathe([(far * 0.985, -thick / 2 - far * 0.045), (far, -thick / 2), (far, thick / 2), (far * 0.985, thick / 2 + far * 0.045)], (0, 0, -9), brass('#f7b52c', 0.25))
    return up, down, side


def eased(got, above, share=0.6, lean=18):
    """Those on top show their faces to whoever looks."""
    out = []
    want = Quaternion((1, 0, 0), math.radians(lean)) @ Vector((0, 0, 1))
    for w, at, q in got:
        q = q.to_quaternion()
        if (q @ Vector((0, 0, 1))).z < 0:
            q = q @ Quaternion((1, 0, 0), math.pi)
        if at.z > above:
            q = Quaternion().slerp((q @ Vector((0, 0, 1))).rotation_difference(want), share) @ q
            up = q @ Vector((0, 1, 0))
            q = q @ Quaternion((0, 0, 1), math.atan2(up.x, up.y) * 0.86)
        out.append((w, at, q.to_euler()))
    return out


def stacked(got, far, thick, above, most=0.17):
    """None of those on top goes through another: each is raised until it lies on
    whatever is under it, and left away if that is too much."""
    done, out = [], []
    round_ = [(0.0, 0.0)] + [(a * math.cos(w), a * math.sin(w)) for a in (far * 0.5, far * 0.98) for w in np.linspace(0, TAU, 24, endpoint=False)]
    for w, at, q in sorted(got, key=lambda g: g[1].z):
        n = q.to_quaternion() @ Vector((0, 0, 1))
        n = n if n.z > 0 else -n
        if at.z > above and n.z > 0.45:
            need = 0.0
            for b, m in done:
                if math.hypot(at.x - b.x, at.y - b.y) >= 2 * far:
                    continue
                for u, v in [(at.x + a, at.y + c) for a, c in round_] + [(b.x + a, b.y + c) for a, c in round_]:
                    if math.hypot(u - b.x, v - b.y) > far or math.hypot(u - at.x, v - at.y) > far:
                        continue
                    here = at.z - ((u - at.x) * n.x + (v - at.y) * n.y) / n.z
                    there = b.z - ((u - b.x) * m.x + (v - b.y) * m.y) / m.z
                    need = max(need, there + thick * 1.05 - here)
            if need > most:
                continue
            at = Vector((at.x, at.y, at.z + need))
            done.append((at, n))
        out.append((w, at, q))
    return out


# Half as wide and deep as it is, how high, and how far towards the viewer its
# middle is, as its lid lies open behind it.
CHEST = (0.95, 0.62, 0.62, -0.32)


def chest(kind=None):
    w, d, h, y = CHEST
    dark = mat('chest', lambda: shaded(wood(8, '#4d2412', '#8e4b22', 'x', 0.5, 0.2)))
    box_ = Outline([(-w, y - d), (w, y - d), (w, y + d), (-w, y + d)])
    walls(box_, 4, [(0.0, 0.0), (0.0, h - 0.015), (0.015, h), (0.075, h), (0.09, h - 0.015), (0.09, 0.05)], dark, 0.0, seed=2, uneven=0)
    for low, high in ((h - 0.13, h + 0.01), (0.0, 0.1)):
        band(box_, [(-0.02, low), (-0.02, high), (0.035, high), (0.035, low)], brass())
    floor_(box_, 0.02, 0.08, dark)
    for side in (-1, 1):
        box((0.12, 0.05, h), (side * 0.55, y - d - 0.01, h / 2), brass(), 0.02)
    box((0.26, 0.07, 0.3), (0, y - d - 0.03, h - 0.12), brass(), 0.03)
    rod(0.045, 0.03, (0, y - d - 0.07, h - 0.11), paint('#2a1608', rough=0.8, coat=0), (90, 0, 0))


def lid(open_=-105):
    """Half a barrel, hinged at the back and laid open: its hollow side is seen."""
    w, d, h, y = CHEST
    inner = mat('lining', lambda: shaded(wood(5, '#5f2c16', '#a05a2c', 'x', 0.55, 0.1)))
    n, rise = 9, 0.44
    # As it is when shut: over the box, with its hinge at (y + d, h).
    line = [(y - d * math.cos(math.pi * k / n), h + rise * math.sin(math.pi * k / n)) for k in range(n + 1)]
    ca, sa = math.cos(math.radians(open_)), math.sin(math.radians(open_))

    def back(x, v, z):
        v, z = v - (y + d), z - h
        return x, y + d + v * ca - z * sa, h + v * sa + z * ca

    block = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]

    def board(p, q, x0, x1, thick, m, seed):
        """A plank from p to q, [thick] towards the inside."""
        (a, b), (c, e) = p, q
        far = math.hypot(c - a, e - b)
        nx, nz = (e - b) / far * thick, -(c - a) / far * thick
        sec = [(a, b), (c, e), (c + nx, e + nz), (a + nx, b + nz)]
        sheet([back(x, *s) for x in (x0, x1) for s in sec], block, [[random.Random(seed).uniform(0.85, 1.12)] * 3] * 8, m, sharp=30)

    for k in range(n):
        p, q = line[k], line[k + 1]
        board(tuple(a + (b - a) * 0.03 for a, b in zip(p, q)), tuple(b + (a - b) * 0.03 for a, b in zip(p, q)), -w, w, 0.05, inner, k)
        for x in (-w - 0.012, -0.42, 0.34, w - 0.068):
            board(*(tuple(a + (a - b) * 0.02 for a, b in zip(r, (y, h))) for r in (p, q)), x, x + 0.08, 0.085, brass(), 1)
    for x in (-w, w - 0.05):
        for k in range(n):
            v = [back(a, *s) for a in (x, x + 0.05) for s in ((y, h), line[k], line[k + 1])]
            sheet(v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], [[0.9] * 3] * 6, inner, sharp=30)
    edge = ((y - d - 0.015, h - 0.005), (y - d - 0.015, h + 0.075), (y - d + 0.05, h + 0.075), (y - d + 0.05, h - 0.005))
    sheet([back(x, *s) for x in (-w, w) for s in edge], block, [[1] * 3] * 8, brass(), sharp=30)


def doubloons(draft=False):
    """What the chest is full of. One lies on top of all, with the skull the right
    way up."""
    w, d, rim, y = CHEST
    room = Polygon([(-w + 0.1, y - d + 0.1), (w - 0.1, y - d + 0.1), (w - 0.1, y + d - 0.1), (-w + 0.1, y + d - 0.1)])
    far, thick = 0.37, 0.07
    bits = coin(far, thick, draft)
    falling = rod(far, thick + 0.03, (0, 0, -9), None, sides=20)
    r = random.Random(4)
    got = pour(room, [(0, far, hull(falling), (r.uniform(-25, 25), r.uniform(-25, 25), r.uniform(0, 360))) for _ in range(26)], floor=rim - 0.62, seed=9, frames=220, layers=0.25)
    falling.hide_render = True
    inside = room.buffer(-far * 0.86)
    held = []
    for w_, at, q in eased([g for g in got if g[1].z < rim + 0.16], rim - 0.15):
        if at.z > rim - 0.15 and not inside.contains(Point(at.x, at.y)):
            from shapely.ops import nearest_points
            p = nearest_points(inside, Point(at.x, at.y))[0]
            at = Vector((p.x, p.y, at.z + 0.02))
        held.append((w_, at, q))
    got = stacked(held, far, thick, rim - 0.3)
    top = max(at.z for _, at, _ in got if math.hypot(at.x - 0.16, at.y + 0.36) < 0.5)
    got.append((0, Vector((0.16, -0.36, top + 0.1)), Euler((math.radians(17), math.radians(5), math.radians(-7)))))
    for o in bits:
        placed(o, got)


FULL_OF = {'white': pearls, 'blue': indigo, 'green': limes, 'red': apples, 'black': shot}

# The strength of the light of the sky that they are seen in.
SKY = 0.62


def vessel(kind, draft=False):
    if kind == 'wild':
        w, d, h, y = CHEST
        around = [(-w, y - d), (w, y - d), (w, y + d), (-w, y + d)]
        # One that stands in another is only seen over the edge of that.
        shell = collected(lambda: band(Outline(around), [(-0.035, 0.0), (-0.035, h + 0.012), (0.06, h + 0.012), (0.06, 0.0)], None))
        filled = collected(lambda: (lid(), doubloons(draft)))
        return Vessel(collected(chest), filled, shell, h)
    line = outline_of(kind)
    zs = np.linspace(0.0, HIGH - 0.02, 16)
    shell = collected(lambda: band(line, [(inwards(z) + 0.002, z) for z in zs] + [(inwards(z) + 0.07, z) for z in zs[::-1]], None))
    return Vessel(collected(barrel, line, kind), collected(FULL_OF[kind], line), shell, HIGH)


def casks():
    """Three small ones that are closed, for tokens of no kind in particular."""
    r = random.Random(2)
    line = Outline([(0.5 * math.cos(a), 0.5 * math.sin(a)) for a in np.arange(72) / 72 * TAU])
    high = 0.92
    bow = lambda z: 0.105 * (2 * z / high - 1) ** 2

    def cask():
        outer = [(bow(z), z) for z in np.linspace(0, high, 12)]
        walls(line, 13, outer + [(bow(high) + 0.05, high), (bow(high) + 0.05, high - 0.1), (0.12, 0.05)], oak(), 0.012, seed=5, uneven=0.004)
        band(line, [(bow(z) + 0.03, z) for z in np.linspace(0.02, high - 0.05, 7)] + [(0.2, high - 0.05), (0.2, 0.02)], mat('core', lambda: paint('#1d1108', rough=0.95, coat=0)))
        for a, b, m in ((0.08, 0.2, iron()), (0.36, 0.56, brass('#d99a34', 0.35)), (0.72, 0.84, iron())):
            zs = np.linspace(a * high, b * high, 5)
            band(line, [(bow(z) - 0.022, z) for z in zs] + [(bow(z) + 0.02, z) for z in zs[::-1]], m)
        for i in range(5):
            y = -0.32 + 0.16 * i
            half = math.sqrt(max(0, 0.375 ** 2 - y * y))
            box((2 * half, 0.15, 0.03), (0, y, high - 0.055), mat(f'top{i}', lambda: wood(40 + i, '#7a4f2c', '#b98853', 'x', 0.6, 0.1)), 0.006)
        rod(0.06, 0.05, (0.1, -0.08, high - 0.03), mat('bung', lambda: wood(3, '#4a2c18', '#7a5230', 'z')), round=0.01)
    one = collected(cask)
    for x, y, t in ((-1.02, 0.2, 20), (1.02, 0.24, 100), (0.0, -0.4, 60)):
        copied(one, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(t), 4, 'Z'))
