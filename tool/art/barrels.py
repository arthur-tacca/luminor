"""The tokens of Plunder: open barrels in the shapes of the resources, full of what
pirates carry off, and for the wild one a chest of doubloons. There are a few large
things in each, as they are to be told apart where a barrel is 5 mm across.
"""
from PIL import ImageFont

from vessels import *

# From where the game sees each kind on the table (`vessels.painted`): on a screen that
# is wider than it is high, on an upright one, and on a large one, where all of them are
# in one rank under the market. A barrel is so high that a little more or less is to be
# seen.
SEEN = {
    'white': [(0.16, 0.485), (-0.045, 0.33), (-0.17, 0.24)],
    'blue': [(0.25, 0.485), (0.015, 0.33), (-0.105, 0.24)],
    'green': [(0.16, 0.365), (0.065, 0.305), (-0.025, 0.26)],
    'red': [(0.25, 0.365), (0.03, 0.26), (-0.065, 0.23)],
    'black': [(0.16, 0.26), (0.1, 0.235), (-0.015, 0.23)],
    'wild': [(0.23, 0.245), (0.09, 0.23)],
}

# The colour of the hoops of each. They are the outline by which its shape is known.
HOOP = {'white': '#ffffff', 'blue': '#1552ff', 'green': '#0fae3c', 'red': '#f3121f'}

# A barrel is as high as real ones are, and its ends are a sixth narrower than its belly.
HIGH, WALL, BULGE = 2.7, 0.085, 0.165
MIDDLE = 0.5 * HIGH


def inwards(z):
    """How far in the outside is at some height: it is widest at the belly."""
    return BULGE * abs((z - MIDDLE) / (HIGH - MIDDLE)) ** 2.0


def opening(line, more=0.0):
    return line.area(inwards(HIGH) + WALL + more)


def oak():
    return mat('oak', lambda: shaded(wood(3, '#8a5427', '#cf9a5a', 'z', 0.55, 0.12)))


def pale_oak():
    return mat('pale oak', lambda: shaded(wood(3, '#a8703a', '#e6b878', 'z', 0.55, 0.12)))


def iron():
    return mat('iron', lambda: nodes('iron', Base_Color=rgb('#4b4e56'), Metallic=0.85, Roughness=0.38)[0])


def enamel(colour):
    """Paint that keeps its colour in the shade as well."""
    c = rgb(colour)
    return mat('enamel ' + colour, lambda: nodes('enamel ' + colour, Base_Color=c, Roughness=0.3, Coat_Weight=0.5, Coat_Roughness=0.12, Emission_Color=c, Emission_Strength=0.18)[0])


def jet():
    return mat('jet', lambda: nodes('jet', Base_Color=rgb('#020203'), Roughness=0.5, Specular_IOR_Level=0.22)[0])


def hoop(line, z0, z1, thick, m):
    middle = inwards((z0 + z1) / 2) - thick
    band(line, [(inwards(z0) - thick * 0.6, z0), (middle, z0 + 0.012), (middle, z1 - 0.012), (inwards(z1) - thick * 0.6, z1),
                (inwards(z1) + 0.03, z1), (inwards(z0) + 0.03, z0)], m)


def barrel(line, kind):
    """Its hoops are all in the colour of the resource. The black ones are on paler wood
    than the others, so that they are seen to be black."""
    black = kind == 'black'
    outer = [(inwards(z), z) for z in np.linspace(0.0, HIGH, 12)]
    outer[-1] = (inwards(HIGH) + 0.002, HIGH - 0.018)
    top = inwards(HIGH)
    section = outer + [(top + 0.016, HIGH), (top + WALL - 0.02, HIGH), (top + WALL, HIGH - 0.022), (inwards(0.4) + WALL, 0.4), (inwards(0.08) + WALL, 0.08)]
    walls(line, round(line.total / 0.37), section, pale_oak() if black else oak(), 0.028, seed=KINDS.index(kind) + 3)
    # No light comes through between the staves.
    core = mat('core', lambda: paint('#1d1108', rough=0.95, coat=0))
    up, down = np.linspace(0.02, HIGH - 0.05, 7), np.linspace(HIGH - 0.05, 0.02, 7)
    band(line, [(inwards(z) + 0.035, z) for z in up] + [(inwards(z) + 0.05, z) for z in down], core)
    # Two hoops near each end and none about its belly, as a real one has them.
    for far, wide in ((0.045, 0.25), (0.538, 0.22)):
        for low in (far, HIGH - far - wide):
            hoop(line, low, low + wide, 0.04, jet() if black else enamel(HOOP[kind]))
    floor_(line, 0.14, 0.12, paint('#2b190d', rough=0.95, coat=0))


# ---- what is in them. Each is told the outline and from where it is seen, and leaves
# its things about the origin. The rim is at HIGH.

class Sight:
    """From where a barrel is looked at, as in SEEN. Some of what is in them is laid for
    that, as a label is to be read and what lies higher is seen further off."""

    def __init__(self, x, y):
        self.lean = x, y
        self.eye = Vector((-x, -y, 1)).normalized()
        self.up = (Vector((0, 1, 0)) - self.eye * self.eye.y).normalized()
        self.right = self.up.cross(self.eye)

    def at(self, x, y, above):
        """The place that is seen [x] to the right of the middle of the rim and [y] up
        from it, and is so far [above] the rim."""
        p = self.right * x + self.up * y
        p += self.eye * ((above - p.z) / self.eye.z)
        return Vector((p.x, p.y, HIGH + above))


# A card shows it from straight above.
ABOVE = Sight(0, 0)


def put(made, where):
    for o in made:
        o.matrix_world = where @ o.matrix_basis


def placed(o, got, size=1.0, pick=None):
    laid(o, [(at, q, size) for w, at, q in got if pick is None or w == pick])


def aslant(kind):
    """Turns a place in a barrel with the shape of that."""
    t = -math.radians(leds.TILT[kind])
    return lambda x, y: (x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t))


def half_nut(r, seed):
    """Half a coconut, open above, with thick white flesh and the hairs of its husk all
    round. It was cracked and not sawn, so its edge is uneven."""
    rnd = random.Random(seed)
    waves = [(k, rnd.uniform(0, TAU), rnd.uniform(0.5, 1) / k ** 0.75) for k in (2, 3, 5, 8, 13, 19)]
    broken = lambda a: sum(m * np.sin(k * a + w) for k, w, m in waves)
    a = np.linspace(0, TAU, 420, endpoint=False)

    def bowl(profile, tones, m):
        """The third number of each point of the profile says how much it is of the edge."""
        q = np.array(profile, float)
        A, R = np.meshgrid(a, q[:, 0], indexing='ij')
        edge = np.broadcast_to(q[:, 2], A.shape)
        out = R * (1 + 0.012 * broken(a + 1.3)[:, None] * edge)
        up = q[:, 1] + broken(a)[:, None] * 0.03 * edge
        o = net(np.stack([out * np.cos(A), out * np.sin(A), up], -1)[::-1], np.broadcast_to(np.array(tones), A.shape + (3,)), m, (True, False))
        import bmesh
        b = bmesh.new()
        b.from_mesh(o.data)
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-4)
        b.to_mesh(o.data)
        b.free()
        return o

    # The shell: hairy outside, and thin.
    down = np.radians(np.linspace(-90, 0, 40))
    line = [(r * math.cos(t), r * math.sin(t), max(0, 1 + t / 0.5)) for t in down] + [(r * 0.985, 0.03, 1), (r * 0.94, 0.034, 1), (r * 0.925, 0.0, 1)]
    husk = mat('husk', lambda: grained('#3a1c0b', '#8f5a30', (2.2, 2.2, 13), 1.0, 0.85, spread=(0.3, 0.72), deep=0.08))
    shell = bowl(line, [lin('#5a3316')] * len(line), husk)
    # The flesh: as thick as a finger, and only darker where it is deep.
    inner = r * 0.66
    down = np.radians(np.linspace(4, 90, 40))
    line = [(r * 0.93, -0.03, 1), (r * 0.928, 0.035, 1), (r * 0.9, 0.058, 1), (inner + 0.05, 0.05, 1), (inner + 0.016, 0.034, 0.9)]
    line += [(inner * math.cos(t), -0.78 * inner * math.sin(t), max(0, 0.7 - t)) for t in down]
    deep = [0] * 5 + [np.clip((t - 0.1) / 1.1, 0, 1) ** 0.9 for t in down]
    flesh = bowl(line, [lin('#ffffff') * (1 - k) + lin('#b9bdb6') * k for k in deep], mat('flesh', lambda: toned(0.62, 0.0, bump=(16, 0.12))))
    hairs = []
    for _ in range(260):
        t, low = rnd.uniform(0, TAU), math.radians(rnd.uniform(-58, 3))
        p = np.array([math.cos(t), math.sin(t)])
        side = np.array([-p[1], p[0]]) * rnd.uniform(-0.5, 0.5)
        long, z = rnd.uniform(0.07, 0.16), r * math.sin(low)
        foot = p * r * math.cos(low)
        hairs.append([(*foot, z, 1)] + [(*(foot + (p + side * k) * long * k * 0.7), z + long * k * rnd.uniform(-0.3, 0.75), 1 - 0.7 * k) for k in (0.5, 1.0)])
    return [shell, flesh, strands(hairs, paint('#754721', rough=0.9, coat=0), 0.013, smooth=False)]


def coconuts(line, sight):
    """Three halves, all with the white side up."""
    h = 0.2
    for t, seed, turn, tip in ((76, 3, 20, -4), (196, 5, 140, -6), (-44, 8, 250, -6)):
        out = 0.45 if seed == 3 else 0.48
        x, y = out * math.cos(math.radians(t)), out * math.sin(math.radians(t))
        # The higher they are the further off they are seen, so they are laid nearer.
        x, y = (a - s * h for a, s in zip((x, y), sight.lean))
        if sight is ABOVE:
            tip = -28
        put(half_nut(0.74, seed), Matrix.Translation((x, y, HIGH + h)) @ Matrix.Rotation(math.radians(tip), 4, 'X') @ Matrix.Scale(0.42 / 0.74, 4) @ Matrix.Rotation(math.radians(turn), 4, 'Z'))
    floor_(line, inwards(HIGH - 0.45) + WALL + 0.01, HIGH - 0.45, paint('#24150b', rough=0.95, coat=0))


# A stout bottle, from the middle of its foot up to that of its mouth.
BOTTLE = [(0, 0.0), (0.36, 0.0), (0.435, 0.03), (0.465, 0.1), (0.47, 0.2), (0.47, 0.82), (0.455, 0.93), (0.4, 1.05), (0.3, 1.16), (0.205, 1.25), (0.17, 1.32), (0.162, 1.39), (0.162, 1.5), (0.206, 1.51), (0.218, 1.55), (0.206, 1.6), (0.155, 1.61), (0.0, 1.61)]


def blue_glass():
    """Lighter at its edges, where it is thin."""
    m, n, l, b = nodes('blue glass', Roughness=0.07, Coat_Weight=1.0, Coat_Roughness=0.03, Transmission_Weight=0.35, IOR=1.45)
    face, ramp = n.new('ShaderNodeLayerWeight'), n.new('ShaderNodeValToRGB')
    face.inputs['Blend'].default_value = 0.35
    for e, at, c in zip(ramp.color_ramp.elements, (0.1, 0.9), ('#1a45e8', '#7fb0ff')):
        e.position, e.color = at, rgb(c)
    l.new(face.outputs['Facing'], ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Base Color'])
    return m


def bottle():
    """Of rum, with a cork, a cord round its neck, and a label that says so at its front."""
    made = [lathe(BOTTLE, (0, 0, 0), mat('blue glass', blue_glass), steps=128),
            rod(0.138, 0.2, (0, 0, 1.63), mat('cork', lambda: grained('#b98a52', '#e2bd85', (7, 7, 7), 0.4, 0.8, spread=(0.3, 0.7))), round=0.025)]
    made += [ring(0.168, 0.028, (0, 0, z), mat('cord', lambda: grained('#a37a3f', '#e3c184', (3, 3, 30), 0.6, 0.85))) for z in (1.35, 1.4, 1.45)]
    half, low, high, far = math.radians(80), 0.23, 0.77, 0.4755
    a, z = np.meshgrid(np.linspace(-half, half, 260), np.linspace(low, high, 180), indexing='ij')
    n, reach = 900, 0.5
    im = Image.new('L', (n, n), 0)
    font = ImageFont.truetype(os.path.join(bench.ROOT, 'assets', 'looks', 'plunder', 'cutlass-bold.ttf'), 318)
    ImageDraw.Draw(im).text((n / 2, n / 2), 'RUM', font=font, fill=255, anchor='mm')
    # It is stretched towards the sides, so that it looks flat from in front.
    x, y = far * np.sin(a), z - (low + high) / 2
    place = lambda v: np.clip(((v / reach + 1) * n / 2).astype(int), 0, n - 1)
    ink = (np.asarray(im).astype(np.float32) / 255)[place(-y), place(x)][..., None]
    tones = lin('#f9efd6') * (1 - ink) + lin('#1a1420') * ink
    line = np.abs(np.abs(y) - (high - low) / 2 + 0.035) < 0.013
    tones = np.where(line[..., None], lin('#c08a34'), tones)
    made.append(net(np.stack([x, -far * np.cos(a), z], -1), tones, mat('label', lambda: toned(0.6, 0.1))))
    return made


def rum(line, sight):
    """Two bottles, whose labels look at whoever looks."""
    straw(line, HIGH - 0.32)
    if sight is ABOVE:
        feet, rise, size = ((sight.at(-0.5, -0.66, 0.1), 84), (sight.at(0.28, -0.54, 0.1), 71)), math.radians(5), 0.8
    else:
        feet, rise, size = ((sight.at(-0.5, -0.47, -0.02), 66), (sight.at(0.18, -0.38, -0.02), 57)), math.radians(27), 0.71
    for foot, way in feet:
        way = math.radians(way)
        axis = Vector((math.cos(way) * math.cos(rise), math.sin(way) * math.cos(rise), math.sin(rise)))
        back = (axis * sight.eye.dot(axis) - sight.eye).normalized()
        put(bottle(), Matrix.Translation(foot) @ Matrix((back.cross(axis), back, axis)).transposed().to_4x4() @ Matrix.Scale(size, 4))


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


def limes(line, sight):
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


def apples(line, sight):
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


# How much a cannonball gives back of the light that falls on it.
DULL = 0.02


def cast():
    """Black iron. It gives back as little from wherever it is seen. Of anything else the
    edges would shine, and those are to stay black."""
    m, n, l, b = nodes('cast')
    n.remove(b)
    b, end = n.new('ShaderNodeBsdfAnisotropic'), next(x for x in n if x.type == 'OUTPUT_MATERIAL')
    b.inputs['Color'].default_value, b.inputs['Roughness'].default_value = (DULL, DULL, DULL * 1.04, 1), 0.24
    # It is not quite smooth.
    place, spots, up = n.new('ShaderNodeTexCoord'), n.new('ShaderNodeTexNoise'), n.new('ShaderNodeBump')
    spots.inputs['Scale'].default_value, spots.inputs['Detail'].default_value, spots.inputs['Roughness'].default_value = 3, 8, 0.62
    up.inputs['Strength'].default_value, up.inputs['Distance'].default_value = 0.1, 0.02
    l.new(place.outputs['Object'], spots.inputs['Vector'])
    l.new(spots.outputs['Fac'], up.inputs['Height'])
    l.new(up.outputs[0], b.inputs['Normal'])
    l.new(b.outputs[0], end.inputs['Surface'])
    return m


def shot(line, sight):
    """Eight cannonballs, two of them on the six others."""
    straw(line, HIGH - 0.4)
    big, at = 0.262, aslant('black')
    places = [(u, v, 0) for u in (-0.53, 0, 0.53) for v in (-0.25, 0.25)] + [(u, 0, big * 1.35) for u in (-0.265, 0.265)]
    laid(ball(big, (0, 0, -9), mat('cast', cast)), [((*at(u, v), HIGH - 0.12 + z), (0, 0, 0), 1) for u, v, z in places])


def shine():
    """Light for the cannonballs, if there are any, that falls on nothing else. What all the
    rest has would hardly be seen on anything so black. From the point where the sun is seen
    in it, a ball gets darker all the way to its edge, and so it looks round."""
    balls = [o for o in bpy.data.objects if o.type == 'MESH' and not o.hide_render and 'cast' in o.data.materials]
    if not balls:
        return
    only = bpy.data.collections.new('balls')
    bpy.context.scene.collection.children.link(only)
    for o in balls:
        only.objects.link(o)

    def disc(far, bright):
        """It goes [far] degrees from its middle. One that is as [bright] as 1 is white."""
        o = beam(bright / DULL * math.pi * math.sin(math.radians(far)) ** 2, '#f7fbff', 2 * far)
        o.light_linking.receiver_collection = only

    disc(7, 1.3)
    # One over the other, ever larger, they make one that fades out.
    for k in range(9):
        disc(80 * (k + 1) / 9, 0.34 * ((1 - k / 9) ** 2 - (1 - (k + 1) / 9) ** 2))


# ---- the wild one

def skull():
    """Looking out, about two units high round the origin."""
    head = unary_union([affinity.scale(circle(0.86), 1.0, 0.86, origin=(0, 0)), rect(-0.5, -0.96, 0.5, -0.3).buffer(0.08)])
    head = moved(head, 0, 0.12)
    out = [affinity.rotate(affinity.scale(circle(0.27, s * 0.37, 0.05), 1.0, 1.08, origin=(s * 0.37, 0.05)), s * 12, origin=(s * 0.37, 0.05)) for s in (-1, 1)]
    out.append(Polygon([(0, -0.16), (0.12, -0.42), (0, -0.35), (-0.12, -0.42)]))
    out += [rect(x - 0.028, -1.0, x + 0.028, -0.62) for x in (-0.24, 0, 0.24)]
    return head.difference(unary_union(out))


def coin(far, thick, draft=False, stamp=None):
    """A doubloon: both of its faces and its edge. There is a skull on them, or else what
    [stamp] has, in units of [far]: what stands out, and the holes in it, which are dark."""
    n = 150 if draft else 420 if stamp else 260
    bone, holes = stamp or (affinity.scale(skull(), 0.58, 0.58, origin=(0, 0)), None)
    line = np.linspace(-far, far, n)
    u, v = np.meshgrid(line, line[::-1])
    d = np.hypot(u, v)
    from scipy.ndimage import gaussian_filter
    face = gaussian_filter(mask(bone, n, 1), n / 220)
    z = thick / 2 + far * (0.1 * face + 0.075 * np.clip((d - far * 0.86) / (far * 0.03), 0, 1) - 0.03 * np.clip((d - far * 0.955) / (far * 0.04), 0, 1))
    if holes:
        hollow = gaussian_filter(mask(holes, n, 1), n / 220)
        z -= far * 0.05 * hollow
    keep = d < far * 0.997
    # Not as much of a mirror as gold is, or it would be as dark as what is round it.
    gold = {'Metallic': 0.85, 'Roughness': 0.34}
    struck = mat('struck', lambda: shaded(nodes('struck', Base_Color=(1, 1, 1, 1), **gold)[0]))
    up, down = relief(z, far, struck, (0, 0, -9), keep=keep), relief(z, far, struck, (0, 0, -9), keep=keep)
    light = np.clip(face * 1.4 + np.clip((d - far * 0.85) / (far * 0.02), 0, 1), 0, 1)[..., None]
    tone = lin('#ffdc68') * light + lin('#eaa124') * (1 - light)
    if holes:
        tone += (lin('#5a2806') - tone) * hollow[..., None]
    for o in (up, down):
        a = o.data.color_attributes.new('tone', 'FLOAT_COLOR', 'POINT')
        c = np.ones((n * n, 4), np.float32)
        c[:, :3] = tone.reshape(-1, 3)
        a.data.foreach_set('color', c.ravel())
    down.data.transform(Matrix.Rotation(math.pi, 4, 'X'))
    side = lathe([(far * 0.985, -thick / 2 - far * 0.045), (far, -thick / 2), (far, thick / 2), (far * 0.985, thick / 2 + far * 0.045)], (0, 0, -9), mat('edge', lambda: nodes('edge', Base_Color=rgb('#ffc53d'), **gold)[0]))
    return up, down, side


def set_down(bits, at, turn=(0, 0, 0)):
    """A coin where it is to be seen, turned by so many degrees."""
    for o in bits:
        o.location, o.rotation_euler = at, [math.radians(a) for a in turn]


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


# Half as wide and deep as it is, how high without its lid, and how far towards the
# viewer its middle is, as its lid lies open behind it. And how high the lid is.
CHEST = (0.95, 0.62, 1.24, -0.32)
LID = 0.5

# By how many degrees the lid is open in each of the pictures of a chest. Only one of
# them is open in the game, and the lids are seen to move.
LIDS = [105, 84, 62, 40, 20, 0]


def chest():
    w, d, h, y = CHEST
    dark = mat('chest', lambda: shaded(wood(8, '#4d2412', '#8e4b22', 'x', 0.5, 0.2)))
    box_ = Outline([(-w, y - d), (w, y - d), (w, y + d), (-w, y + d)])
    # Three boards high, on every side.
    for i in range(3):
        a, b = h * i / 3, h * (i + 1) / 3
        walls(box_, 4, [(0.012, a), (0.0, a + 0.014), (0.0, b - 0.014), (0.012, b), (0.075, b), (0.09, b - 0.015), (0.09, a + 0.01)], dark, 0.0, seed=2 + i, uneven=0)
    for low, high in ((h - 0.13, h + 0.01), (0.0, 0.12)):
        band(box_, [(-0.02, low), (-0.02, high), (0.035, high), (0.035, low)], brass())
    floor_(box_, 0.02, 0.08, dark)
    for side in (-1, 1):
        box((0.12, 0.05, h), (side * 0.55, y - d - 0.01, h / 2), brass(), 0.02)
    box((0.26, 0.07, 0.3), (0, y - d - 0.03, h - 0.12), brass(), 0.03)
    rod(0.045, 0.03, (0, y - d - 0.07, h - 0.11), paint('#2a1608', rough=0.8, coat=0), (90, 0, 0))


def lid(open_):
    """Hinged at the back, and open by so many degrees: its hollow side is seen then. It
    is flat enough for another chest to stand on it when it is shut."""
    w, d, h, y = CHEST
    inner = mat('lining', lambda: shaded(wood(5, '#5f2c16', '#a05a2c', 'x', 0.55, 0.1)))
    # As it is when shut: over the box, with its hinge at (y + d, h).
    side = [(0.0, 0.0), (0.0, 0.2), (0.05, 0.36), (0.17, LID)]
    a, b = y - d + side[-1][0], y + d - side[-1][0]
    line = [(y - d + u, h + v) for u, v in side] + [(a + (b - a) * k / 4, h + LID) for k in range(1, 4)] + [(y + d - u, h + v) for u, v in reversed(side)]
    n = len(line) - 1
    ca, sa = math.cos(math.radians(-open_)), math.sin(math.radians(-open_))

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


FULL_OF = {'white': coconuts, 'blue': rum, 'green': limes, 'red': apples, 'black': shot}

# The strength of the light of the sky that they are seen in.
SKY = 0.62


def filled(kind, line, sight):
    """What is in it. All of that was laid out for barrels with ends that are not as
    narrow, and so it is somewhat smaller here."""
    before = set(bpy.data.objects)
    FULL_OF[kind](line, sight)
    bpy.context.view_layer.update()
    about = Matrix.Translation((0, 0, HIGH)) @ Matrix.Scale((1 - BULGE) / (1 - 0.115), 4) @ Matrix.Translation((0, 0, -HIGH))
    for o in bpy.data.objects:
        if o not in before and o.parent is None:
            o.matrix_world = about @ o.matrix_world


def vessel(kind, sight, draft=False, open_=LIDS[0]):
    """One of a kind. A chest that is shut is empty, as nobody sees that."""
    if kind == 'wild':
        return Vessel(collected(lambda: (chest(), lid(open_), doubloons(draft) if open_ else None)), CHEST[2])
    line = outline_of(kind)
    return Vessel(collected(lambda: (barrel(line, kind), filled(kind, line, sight))), HIGH)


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
