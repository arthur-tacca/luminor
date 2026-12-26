"""What is on the fronts of Plunder's cards. It grows with the tier: first what a
pirate needs, lying on a chart, then what a ship needs, on board of one, and then
what there is out at sea. All of it is seen in the light of a resource: that is
the colour of the chart, of the air and of the water.

A picture is the whole of a card, which is 2 units wide and 2 * [HIGH] high with its
middle at the origin. What it shows lies about [HERE], in the part of the card that
the cost and the strip leave free.
"""
from sculpt import *
from captains import gold, on, painted_clay, skull_and_bones
from vessels import lit

HIGH = 1.39
HERE = (0.31, -0.38)
FINE = 0.012


class Tone:
    """The light of a resource."""

    def __init__(self, kind):
        self.kind = kind
        # The chart and the ink on it, the sky from high up down to the horizon, a cloud,
        # the water, what is painted on things and the sun.
        self.chart, self.ink, self.high, self.mid, self.low, self.cloud, self.sea, self.paint, self.sun = {
            'white': ('#d9d0bc', '#a3947a', '#a9b4bd', '#cfd5d6', '#f6f1e4', '#fbf9f2', '#8d9ea4', '#f2ede0', '#fff6e2'),
            'blue': ('#2a59c4', '#8db0f5', '#0f38a6', '#2f66e0', '#a5ccff', '#d6e7ff', '#0e3aa6', '#2f62e6', '#ffffff'),
            'green': ('#2c8a49', '#97dc9c', '#0b5a35', '#2f9a58', '#c6ecab', '#e2f7d0', '#0d6a49', '#2aa04c', '#fdffe0'),
            'red': ('#b8242c', '#f79c8a', '#6a0f1e', '#c5312c', '#ffb375', '#ffcf9f', '#7a1620', '#d6262e', '#ffe2ae'),
            'black': ('#33343c', '#8b8d9a', '#07080d', '#1b1d27', '#4c5164', '#5b6075', '#11131b', '#2c2d34', '#dfe6ff'),
        }[kind]


KINDS = ['white', 'blue', 'green', 'red', 'black']


# ---- the first tier: on a chart

def chart(t, w=900):
    """Coasts with lines along them, and lines that run out from a rose."""
    h = round(w * HIGH)
    k = 2
    seed = KINDS.index(t.kind) + 3
    n = max(w, h) * k // 2
    land = rough_field(n, n / 3.2, seed) + 0.35 * rough_field(n, n / 9, seed + 9)
    im = Image.new('L', (w * k, h * k), 0)
    d = ImageDraw.Draw(im)
    rose = (0.76 * w * k, 0.76 * h * k)
    for i in range(32):
        a = TAU * i / 32
        d.line((*rose, rose[0] + 3 * w * k * math.cos(a), rose[1] + 3 * w * k * math.sin(a)), fill=95 if i % 2 else 140, width=2 if i % 2 else 3)
    r2 = (0.16 * w * k, 0.36 * h * k)
    for i in range(16):
        a = TAU * i / 16
        d.line((*r2, r2[0] + 3 * w * k * math.cos(a), r2[1] + 3 * w * k * math.sin(a)), fill=80, width=2)
    lines = np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    f = np.asarray(Image.fromarray(land).resize((max(w, h),) * 2, Image.BICUBIC))[:h, :w]
    level = lambda v, wide: np.clip(1 - np.abs(f - v) / (np.hypot(*np.gradient(f)) * wide + 1e-6), 0, 1)
    coast = np.maximum(level(0.3, 2.4), 0.55 * np.maximum(level(0.255, 1.3), np.maximum(level(0.2, 1.1), 0.7 * level(0.13, 1.0))))
    dry = np.clip((f - 0.3) / 0.02, 0, 1)
    paper = 1 + 0.07 * rough_field(max(w, h), 260, 4)[:h, :w] + 0.05 * rough_field(max(w, h), 22, 5)[:h, :w]
    base, ink = (np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], np.float32) for c in (t.chart, t.ink))
    a = base * paper[..., None] * (1 + (0.09 if t.kind != 'white' else -0.05) * dry[..., None])
    much = np.clip(0.34 * lines * (1 - 0.7 * dry) + 0.6 * coast, 0, 1)[..., None]
    a = a + (ink - a) * much
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def on_chart(t):
    """The chart, and light on what lies on it."""
    lit(strength=0.6, sun=2.6, soft=9)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    o = bpy.context.object
    o.scale = (2.0, 2 * HIGH, 1)
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(pictured(chart(t), (1.0, HIGH), rough=0.85))
    camera((0, 0, 9), ortho=2 * HIGH)


def leather(dark='#2c1710', light='#6b3a22'):
    return mat('leather' + light, lambda: grained(dark, light, (14, 14, 14), 0.5, 0.5, coat=0.2, spread=(0.2, 0.8), deep=0.01))


def steel():
    return mat('steel', lambda: nodes('steel', Base_Color=rgb('#d3d8de'), Metallic=1.0, Roughness=0.24)[0])


def clear():
    """Thin glass, of which nothing is seen but what shines on it."""
    m = bpy.data.materials.new('clear')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    out, both_, through, shine, edge = (n.new(k) for k in ('ShaderNodeOutputMaterial', 'ShaderNodeMixShader', 'ShaderNodeBsdfTransparent', 'ShaderNodeBsdfGlossy', 'ShaderNodeLayerWeight'))
    shine.inputs['Roughness'].default_value = 0.04
    through.inputs['Color'].default_value = (0.96, 0.98, 1, 1)
    edge.inputs['Blend'].default_value = 0.32
    l.new(edge.outputs['Facing'], both_.inputs[0])
    l.new(through.outputs[0], both_.inputs[1])
    l.new(shine.outputs[0], both_.inputs[2])
    l.new(both_.outputs[0], out.inputs[0])
    return m


def spyglass(t):
    on_chart(t)
    x, bits = -0.98, []
    for i, (r, long) in enumerate(((0.225, 0.62), (0.18, 0.5), (0.14, 0.5), (0.105, 0.34))):
        body = leather() if i == 0 else brass()
        bits.append(rod(r, long, (x + long / 2, 0, 0), body, (0, 90, 0)))
        for e in (x + 0.02, x + long - 0.03):
            bits.append(rod(r + 0.03, 0.075, (e, 0, 0), brass('#e6a52c'), (0, 90, 0), 0.015))
        if i == 0:
            bits.append(rod(r + 0.012, 0.11, (x + long * 0.55, 0, 0), paint(t.paint, rough=0.35, coat=0.5), (0, 90, 0), 0.01))
        x += long - 0.04
    bits.append(rod(0.15, 0.06, (x + 0.04, 0, 0), brass('#e6a52c'), (0, 90, 0), 0.02))
    bits.append(ball(0.2, (-0.965, 0, 0), mat('glass', lambda: nodes('glass', Base_Color=rgb('#7fb7c9'), Roughness=0.03, Coat_Weight=1.0)[0]), scale=(0.22, 1, 1)))
    group(bits, (HERE[0] + 0.02, HERE[1], 0.27), (0, 0, 57), 0.93)


def cutlass(t):
    on_chart(t)
    # Along a bow: the back of the blade, and the edge.
    n, back, edge = 40, [], []
    for i in range(n + 1):
        u = i / n
        x, y = -0.36 + 1.42 * u, 0.3 * u * u - 0.02
        wide = 0.105 + 0.05 * math.sin(math.pi * min(1, u * 1.15)) * u
        if u > 0.86:
            wide *= 1 - ((u - 0.86) / 0.14) ** 1.6
        back.append((x, y + 0.07))
        edge.append((x, y + 0.07 - wide * 2))
    blade = Polygon(back + edge[::-1]).buffer(0)
    bits = solid(blade, 0.05, (0, 0, 0.1), steel(), 0.02)
    groove = LineString_([(x, y - 0.055) for x, y in back[2:27]]).buffer(0.013)
    bits += solid(groove, 0.012, (0, 0, 0.147), mat('dull', lambda: nodes('dull', Base_Color=rgb('#7d848d'), Metallic=1.0, Roughness=0.5)[0]), 0.002)
    # The grip, wound with leather and wire, and the shell round the hand.
    grip = [(-0.38, -0.045, 0.13), (-0.6, -0.06, 0.13), (-0.84, -0.13, 0.13)]
    bits.append(strands([grip], leather('#1a0f0a', '#4b2718'), 0.075))
    for i in range(9):
        u = (i + 0.5) / 9
        bits.append(ring(0.078, 0.012, (-0.4 - 0.42 * u, -0.045 - 0.075 * u * u, 0.13), brass(), (0, 90, 12 * u)))
    bits.append(ball(0.1, (-0.89, -0.15, 0.13), brass(), scale=(0.95, 1.1, 0.95)))
    c = Clay()
    c.add(also(shell(lump((-0.58, -0.17, 0.13), (0.34, 0.21, 0.19)), -0.018, 0.018), side((0, -0.13, 0), (0, 1, 0.15)), k=0.01))
    c.add(limb([(-0.32, 0.13, 0.13), (-0.325, -0.02, 0.13), (-0.31, -0.2, 0.13)], [0.045, 0.05, 0.03]))
    c.add(lump((-0.315, 0.15, 0.13), 0.055))
    bits.append(c.mesh(brass(), FINE))
    # A tassel in the colour of the card.
    cord = paint(t.paint, rough=0.7, coat=0)
    bits.append(strands([[(-0.9, -0.2, 0.12), (-0.98, -0.36, 0.06), (-0.84, -0.45, 0.05), (-0.78, -0.52, 0.05)]], cord, 0.022))
    bits.append(ball(0.05, (-0.77, -0.54, 0.06), cord))
    r = random.Random(2)
    bits.append(strands([[(-0.77 + r.uniform(-0.02, 0.02), -0.56, 0.05), (-0.76 + r.uniform(-0.05, 0.05), -0.68, 0.04), (-0.75 + r.uniform(-0.09, 0.09), -0.8, 0.02)] for _ in range(26)], cord, 0.012))
    group(bits, (HERE[0] + 0.07, HERE[1] + 0.03, 0), (0, 0, 60), 0.88)


def LineString_(points):
    from shapely.geometry import LineString
    return LineString(points)


def rose(n=900, ink='#2c2016', pale='#f4ead0', accent='#b3392c'):
    """The face of a compass."""
    im = Image.new('RGB', (n * 2, n * 2), pale)
    d, c = ImageDraw.Draw(im), n
    for r, w in ((0.97, 10), (0.86, 6), (0.44, 5)):
        d.ellipse((c - c * r, c - c * r, c + c * r, c + c * r), outline=ink, width=w)
    for i in range(72):
        a = TAU * i / 72
        far, near = 0.955, 0.875 if i % 2 == 0 else 0.915
        d.line((c + c * near * math.cos(a), c + c * near * math.sin(a), c + c * far * math.cos(a), c + c * far * math.sin(a)), fill=ink, width=9 if i % 6 == 0 else 5)
    for turn, far, near in ((45, 0.62, 0.15), (0, 0.84, 0.2)):
        for i in range(4):
            a = math.radians(turn + 90 * i)
            tip = (c + c * far * math.sin(a), c - c * far * math.cos(a))
            for s in (-1, 1):
                b = a + s * math.pi / 4
                d.polygon([(c, c), tip, (c + c * near * math.sin(b), c - c * near * math.cos(b))], fill=(accent if turn == 0 and i == 0 else ink) if s > 0 else pale, outline=ink)
    return im.resize((n, n), Image.LANCZOS)


def compass(t):
    on_chart(t)
    bits = [lathe([(0, 0.0), (0.6, 0.0), (0.665, 0.03), (0.68, 0.1), (0.68, 0.2), (0.66, 0.235), (0.6, 0.24), (0.585, 0.21), (0.58, 0.15), (0, 0.15)], (0, 0, 0), brass()),
            ring(0.635, 0.02, (0, 0, 0.238), brass('#ffce62'))]
    face = solid(circle(0.585), 0.01, (0, 0, 0.15), pictured(rose(accent=t.paint if t.kind not in ('white', 'black') else '#b3392c'), (0.585, 0.585), rough=0.5), 0.001)
    needle = [mesh([(0, 0.5, 0), (0.06, 0, 0), (0, 0, 0.03), (-0.06, 0, 0)], [(0, 3, 2), (0, 2, 1)], paint('#c21f24', rough=0.3, coat=0.7), (0, 0, 0.2)),
              mesh([(0, -0.5, 0), (0.06, 0, 0), (0, 0, 0.03), (-0.06, 0, 0)], [(0, 1, 2), (0, 2, 3)], steel(), (0, 0, 0.2))]
    group([*needle, ball(0.045, (0, 0, 0.215), brass())], (0, 0, 0), (0, 0, 24))
    # The lid, open at the top, with a ring to hang it by.
    lid_ = [lathe([(0, 0.05), (0.45, 0.045), (0.6, 0.015), (0.665, 0.0), (0.68, 0.05), (0.6, 0.075), (0.4, 0.1), (0, 0.105)], (0, 0, 0), brass('#dda03a')),
            *solid(star(8, 0.4, 0.13), 0.02, (0, 0, 0.1), paint(t.paint, rough=0.35, coat=0.5), 0.006), ring(0.52, 0.018, (0, 0, 0.09), brass('#ffce62'))]
    top = group(lid_, (0.0, 0.86, 0.3), (62, 0, 0), 0.98)
    hinge = rod(0.05, 0.34, (0, 0.71, 0.18), brass('#c98f2c'), (0, 90, 0), 0.01)
    loop = ring(0.13, 0.03, (0, -0.8, 0.07), brass())
    group([*bits, *face, hinge, loop, top] + [o for o in bpy.data.objects if o.parent is None and o.name.startswith('group') and o is not top], (HERE[0] + 0.0, HERE[1] - 0.2, 0), (0, 0, -14), 0.8)


def hourglass(t):
    """The sand in it is of the colour of the card."""
    on_chart(t)
    dark = wood(4, '#5a2f17', '#9b5c30', 'y', 0.4, 0.4)
    bits = []
    for s in (-1, 1):
        bits.append(rod(0.52, 0.12, (0, s * 0.8, 0), dark, (90, 0, 0), 0.035))
        bits.append(rod(0.44, 0.08, (0, s * 0.71, 0), brass(), (90, 0, 0), 0.02))
    for i in range(4):
        a = math.radians(45 + 90 * i)
        x, z = 0.42 * math.cos(a), 0.42 * math.sin(a)
        post = [(0.035, -0.76), (0.05, -0.7), (0.03, -0.62), (0.05, -0.3), (0.032, -0.05), (0.065, 0.0), (0.032, 0.05), (0.05, 0.3), (0.03, 0.62), (0.05, 0.7), (0.035, 0.76)]
        bits.append(lathe(post, (x, 0, z), dark, (-90, 0, 0), steps=24))
    half = [(0.055, 0.0), (0.07, 0.05), (0.18, 0.16), (0.31, 0.3), (0.355, 0.46), (0.33, 0.6), (0.22, 0.68)]
    curve = [(a, -b) for a, b in half[::-1]] + half[1:]
    bits.append(lathe(curve, (0, 0, 0), mat('clear', clear), (-90, 0, 0)))
    sand = mat('sand', lambda: grained(t.paint if t.kind != 'white' else '#d8c9a4', {'white': '#fff8e4', 'blue': '#7ea6ff', 'green': '#6fd07c', 'red': '#ff6a5a', 'black': '#4a4b55'}[t.kind], (30, 30, 30), 0.3, 0.8, deep=0.01))
    c = Clay()
    c.add(also(lump((0, -0.46, 0), (0.33, 0.24, 0.33)), side((0, -0.36, 0), (0.05, 1, 0))))
    c.add(limb([(0, -0.38, 0), (0, -0.24, 0)], [0.17, 0.02]), k=0.08)
    c.add(also(limb([(0, 0.07, 0), (0, 0.18, 0), (0, 0.32, 0)], [0.05, 0.15, 0.27]), side((0, 0.33, 0), (-0.05, 1, 0))), k=0.01)
    c.add(bar((0, -0.3, 0), (0, 0.1, 0), 0.016), k=0.01)
    bits.append(c.mesh(sand, FINE))
    group(bits, (HERE[0] + 0.02, HERE[1] + 0.02, 0.54), (0, 0, 22), 0.85)


# ---- the air and the water

def heavens(t, seed=1, clouds=0.5, power=1.0, sun=None, spread_=0.42):
    """The sky, from the horizon up, with clouds that are painted rather than real."""
    bpy.context.scene.render.film_transparent = False
    w = bpy.data.worlds.new('sky')
    bpy.context.scene.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    n.clear()
    out, bg, tex, sep = n.new('ShaderNodeOutputWorld'), n.new('ShaderNodeBackground'), n.new('ShaderNodeTexCoord'), n.new('ShaderNodeSeparateXYZ')
    l.new(tex.outputs['Generated'], sep.inputs[0])
    up, ramp = n.new('ShaderNodeMapRange'), n.new('ShaderNodeValToRGB')
    up.inputs['From Min'].default_value, up.inputs['From Max'].default_value = -0.02, spread_
    l.new(sep.outputs['Z'], up.inputs['Value'])
    l.new(up.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].color, e[1].color = rgb(t.low), rgb(t.high)
    m = e.new(0.42)
    m.color = rgb(t.mid)
    last = ramp.outputs[0]
    if clouds:
        # Long and flat, and nearer to one another further down.
        scale, spots, edge, mix = n.new('ShaderNodeMapping'), n.new('ShaderNodeTexNoise'), n.new('ShaderNodeMapRange'), n.new('ShaderNodeMix')
        scale.inputs['Scale'].default_value, scale.inputs['Location'].default_value = (4.2, 4.2, 15), (seed * 3.7, 0, seed * 1.3)
        l.new(tex.outputs['Generated'], scale.inputs[0])
        l.new(scale.outputs[0], spots.inputs['Vector'])
        spots.inputs['Scale'].default_value, spots.inputs['Detail'].default_value, spots.inputs['Roughness'].default_value = 1.0, 7, 0.55
        edge.inputs['From Min'].default_value, edge.inputs['From Max'].default_value = 0.52, 0.66
        edge.inputs['To Max'].default_value = clouds
        edge.interpolation_type = 'SMOOTHSTEP'
        l.new(spots.outputs[0], edge.inputs['Value'])
        mix.data_type = 'RGBA'
        l.new(edge.outputs[0], mix.inputs['Factor'])
        l.new(last, mix.inputs[6])
        mix.inputs[7].default_value = rgb(t.cloud)
        last = mix.outputs[2]
    bg.inputs['Strength'].default_value = power
    l.new(last, bg.inputs[0])
    l.new(bg.outputs[0], out.inputs[0])


def daylight(t, power=2.6, way=(0.55, 0.75, -0.75), soft=6):
    d = bpy.data.lights.new('sun', 'SUN')
    d.energy, d.color, d.angle = power, rgb(t.sun)[:3], math.radians(soft)
    o = bpy.data.objects.new('sun', d)
    bpy.context.collection.objects.link(o)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector(way).to_track_quat('-Z', 'Y')


def sun(t, x, y, r=0.17, power=1.3):
    """The sun or the moon, far away and seen at (x, y) on the card."""
    high, z, up, here = seen
    away = high * LENS / 36
    k = high / (2 * HIGH) * (away + 40) / away
    at = ((x - here[0]) * k, 40, z + up + (y - here[1]) * k - up * (away + 40) / away)
    o = solid(circle(r * k), 0.01, at, glow(t.sun, power), 0.001, (90, 0, 0))[0]
    o.visible_shadow = o.visible_diffuse = False
    return o


def swell(x, y, high=1.0, seed=0):
    """How high the water stands at a place."""
    a = np.arctan2
    s = 0
    for i, (long, amp, way) in enumerate(((1.9, 0.055, 20), (1.15, 0.035, -35), (0.7, 0.02, 60), (0.42, 0.012, 5), (0.27, 0.007, -60))):
        w = math.radians(way)
        q = (x * math.sin(w) + y * math.cos(w)) * TAU / long + seed + i * 1.7
        s = s + amp * (1 - 2 * np.abs(np.sin(q / 2)) ** 1.4)
    return s * high


def sea(t, z=0.0, high=1.0, reach=26.0, near=-5.0, seed=0, foam=(), spread_=0.75):
    """Water as far as the horizon. There is [foam] round (x, y, r) places."""
    u = np.linspace(0, 1, 420)
    y = near + (reach - near) * u ** 2.4
    x = np.linspace(-1, 1, 360)
    yy = np.repeat(y[:, None], len(x), 1)
    xx = x[None] * (3.0 + (yy - near) * spread_)
    zz = z + swell(xx, yy, high, seed) * np.clip(1.4 - (yy - near) / reach * 1.1, 0.12, 1)
    deep = lin(t.sea)
    tone = np.ones((*xx.shape, 3)) * deep
    crest = np.clip((zz - z) / (0.1 * high + 1e-6), 0, 1)[..., None]
    tone = tone * (1 + 0.8 * crest) + 0.12 * crest * lin(t.low)
    for fx, fy, r in foam:
        far = np.hypot(xx - fx, (yy - fy)) - r
        wob = 0.06 * np.sin(np.arctan2(yy - fy, xx - fx) * 9 + 5 * swell(xx * 3, yy * 3)) + 0.05 * np.sin(xx * 31) * np.sin(yy * 27)
        k = np.exp(-(((far + wob) / 0.075) ** 2)) + 0.6 * np.exp(-(((far - 0.17 + wob * 1.5) / 0.045) ** 2))
        tone = tone + (lin(t.cloud) * 1.0 - tone) * np.clip(k, 0, 0.92)[..., None]
    m = mat('water', lambda: toned(0.12, 0.6, (26, 0.25), IOR=1.33))
    return net(np.stack([xx, yy, zz], -1), tone, m)


LENS = 62
seen = None


def framed(high, z=0.0, up=0.0, here=HERE):
    """The camera, for the point (0, 0, z) to be seen at [here] on the card. The part of
    the world that is seen there is [high] from the top of the card to its foot."""
    global seen
    seen = high, z, up, here
    away = high * LENS / 36
    c = camera((0, -away, z + up), (0, 0, z + up), lens=LENS, up='Y')
    c.data.shift_x = -here[0] / (2 * HIGH)
    c.data.shift_y = -here[1] / (2 * HIGH) - up / high
    return c


# ---- the second tier: on board

def deck(t, z=-0.95, colour=True):
    """Planks that run away from the viewer, and a rail with the sea beyond it."""
    for i in range(-9, 10):
        box((0.3, 7.0, 0.1), (i * 0.31 + 0.1, 1.2, z - 0.05), mat(f'plank{i % 5}', lambda: wood(i % 5 + 20, '#5e3a20', '#a87a4c', 'y', 0.6, 0.1)), 0.012)
    rail = paint(t.paint if t.kind != 'white' else '#e9e1cf', rough=0.4, coat=0.4)
    box((9, 0.22, 0.12), (0, 2.3, z + 0.86), rail, 0.04)
    box((9, 0.1, 0.1), (0, 2.32, z + 0.18), rail, 0.02)
    for i in range(-7, 8):
        lathe([(0.05, 0.0), (0.085, 0.06), (0.05, 0.12), (0.1, 0.32), (0.06, 0.55), (0.085, 0.6), (0.05, 0.66)], (i * 0.42 + 0.12, 2.3, z + 0.18), rail, steps=24)


def cannon(t):
    heavens(t, 3)
    daylight(t, 2.8, (0.6, 0.55, -0.9))
    deck(t)
    sea(t, z=-3.0, near=3.5, reach=60)
    iron = mat('gun', lambda: grained('#1d1e23', '#4a4c55', (5, 5, 5), 0.15, 0.32, metal=0.75, coat=0.35, spread=(0.2, 0.85), deep=0.02))
    line = [(0.0, -0.9), (0.09, -0.9), (0.12, -0.84), (0.07, -0.76), (0.12, -0.72), (0.3, -0.68), (0.33, -0.62), (0.33, -0.56), (0.3, -0.52), (0.29, -0.2), (0.315, -0.18), (0.315, -0.1), (0.28, -0.07),
            (0.25, 0.35), (0.27, 0.37), (0.27, 0.42), (0.235, 0.45), (0.2, 0.86), (0.24, 0.92), (0.265, 0.98), (0.265, 1.04), (0.23, 1.07), (0.135, 1.07), (0.125, 1.0), (0.12, 0.4)]
    gun = [lathe(line, (0, 0, 0), iron, (0, 82, 0)), rod(0.075, 0.86, (0.02, 0, 0), iron, (90, 0, 0), 0.02)]
    top = group(gun, (0, 0, 0.24), (0, 0, 0))
    red = grained(*{'white': ('#c9bda4', '#f1e8d4'), 'blue': ('#1d44b0', '#3d72f2'), 'green': ('#1a6b33', '#37a855'), 'red': ('#8a141a', '#d8363a'), 'black': ('#222329', '#494b56')}[t.kind], (3, 14, 3), 0.25, 0.5, coat=0.25, spread=(0.2, 0.75))
    parts_ = [top]
    # The carriage goes up in steps.
    side_ = Polygon([(-0.85, -0.42), (0.62, -0.42), (0.66, 0.2), (-0.12, 0.2), (-0.12, 0.05), (-0.36, 0.05), (-0.36, -0.1), (-0.6, -0.1), (-0.6, -0.24), (-0.85, -0.24)])
    for y in (-0.36, 0.28):
        parts_ += solid(side_, 0.09, (0, y + 0.09, 0), red, 0.012, (90, 0, 0))
        parts_.append(rod(0.045, 0.1, (0.02, y + 0.02, 0.2), brass(), (90, 0, 0), 0.01))
    parts_.append(box((0.9, 0.6, 0.08), (0.1, 0, -0.34), red, 0.01))
    dark = wood(2, '#4c2c18', '#8a5a34', 'x', 0.6, 0.1)
    for x in (-0.55, 0.42):
        parts_.append(rod(0.05, 1.0, (x, 0, -0.5), dark, (90, 0, 0)))
        for y in (-0.44, 0.44):
            parts_ += [rod(0.22, 0.12, (x, y, -0.5), dark, (90, 0, 0), 0.02), rod(0.07, 0.15, (x, y, -0.5), brass(), (90, 0, 0), 0.02), ring(0.215, 0.02, (x, y - 0.045, -0.5), iron, (90, 0, 0))]
    group(parts_, (-0.07, 0.2, -0.34), (0, 0, -40), 0.8)
    for x, y, z in ((0.5, -0.95, 0), (0.78, -0.98, 0), (0.64, -0.74, 0), (0.64, -0.9, 0.22)):
        ball(0.135, (x, y, -0.815 + z), iron)
    framed(3.1, 0.0, 0.5)


def wheel(t):
    heavens(t, 5)
    daylight(t, 2.6, (0.6, 0.7, -0.8))
    deck(t, -1.25)
    sea(t, z=-3.4, near=3.5, reach=60)
    dark, pale = wood(6, '#5b3017', '#a4642f', 'z', 0.35, 0.5), wood(7, '#6b3c1d', '#b8753a', 'z', 0.35, 0.5)
    bits = []
    for i in range(8):
        line = [(0.03, 0.12), (0.045, 0.2), (0.032, 0.3), (0.05, 0.42), (0.034, 0.52), (0.045, 0.62), (0.045, 0.76), (0.03, 0.8), (0.055, 0.9), (0.06, 0.98), (0.04, 1.06), (0.0, 1.08)]
        bits.append(lathe(line, (0, 0, 0), pale, (0, 45 * i, 0), steps=24))
    around = lambda r: [(r * math.cos(TAU * i / 96), r * math.sin(TAU * i / 96)) for i in range(96)]
    bits.append(slab(around(0.78), 0.12, (0, 0.06, 0), dark, 0.02, (90, 0, 0), [around(0.62)[::-1]]))
    for r in (0.765, 0.635):
        bits.append(ring(r, 0.016, (0, -0.065, 0), brass(), (90, 0, 0)))
    band_ = paint(t.paint, rough=0.35, coat=0.5)
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        bits.append(ball(0.028, (0.7 * math.cos(a), -0.065, 0.7 * math.sin(a)), brass(), scale=(1, 0.6, 1)))
    bits.append(rod(0.2, 0.2, (0, 0, 0), band_, (90, 0, 0), 0.03))
    bits.append(rod(0.13, 0.26, (0, 0, 0), brass(), (90, 0, 0), 0.03))
    group(bits, (0.0, 0, 0.0), (0, 11, 0), 0.76)
    # What it stands on.
    box((0.34, 0.5, 1.25), (0, 0.42, -0.62), dark, 0.03)
    box((0.42, 0.58, 0.09), (0, 0.42, 0.02), pale, 0.03)
    box((0.5, 0.66, 0.12), (0, 0.42, -1.2), pale, 0.03)
    framed(3.05, 0.0, 0.35)


def flag(t):
    """The flag, which has the colour of the card."""
    heavens(t, 8, 0.7)
    daylight(t, 2.8, (0.5, 0.75, -0.6))
    pole = wood(3, '#5b3a20', '#a5774a', 'z', 0.5, 0.2)
    rod(0.05, 4.0, (-0.72, 0.05, -1.0), pole, top=0.04)
    ball(0.1, (-0.72, 0.05, 1.03), brass())
    w, h = 1.42, 1.02
    n, m = 150, 110
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m))
    wave = lambda a, b: a * (0.17 * np.sin(a * 7.4 - b * 1.6 + 0.4) + 0.06 * np.sin(a * 15 + b * 3))
    x = -0.7 + w * u * 0.98
    y = wave(u, v)
    # Its end is torn.
    ragged = np.where(u > 0.93, 0.035 * np.sin(v * 41) + 0.03 * np.sin(v * 23 + 1), 0)
    z = 0.86 - h * v - 0.12 * u * u + 0.03 * np.sin(u * 7 + 2) - 0.0 * u
    pts = np.stack([x + ragged, y, z], -1)
    ground_ = {'white': '#8d8676', 'blue': '#16337f', 'green': '#0f5a2c', 'red': '#8c1119', 'black': '#17171c'}[t.kind]
    colour = np.ones((*u.shape, 3)) * lin(ground_)
    c = net(pts, colour, mat('flag', lambda: toned(0.8, 0.0, (70, 0.15))))
    s = c.modifiers.new('thick', 'SOLIDIFY')
    s.thickness = 0.012
    k = 0.4
    from scipy.interpolate import RegularGridInterpolator
    for o in solid(skull_and_bones(k), 0.012, (0, 0, 0), paint('#f3ead2', rough=0.7, coat=0), 0.003):
        import bmesh
        b = bmesh.new()
        b.from_mesh(o.data)
        bmesh.ops.triangulate(b, faces=b.faces)
        for _ in range(3):
            long = [e for e in b.edges if e.calc_length() > 0.05]
            if long:
                bmesh.ops.subdivide_edges(b, edges=long, cuts=1)
                bmesh.ops.triangulate(b, faces=b.faces)
        b.to_mesh(o.data)
        for q in o.data.vertices:
            a, d, e = q.co
            uu, vv = (a + 0.74) / w, (0.5 - (d + 0.02) / h)
            f = float(wave(np.float64(uu), np.float64(vv)))
            q.co = (-0.7 + w * uu * 0.98, f - 0.012 - e, 0.86 - h * vv - 0.12 * uu * uu + 0.03 * math.sin(uu * 7 + 2))
        o.data.update()
    for q in (0.8, 0.4, 0.0, -0.12):
        strands([[(-0.78, 0, q), (-0.72, -0.07, q - 0.01), (-0.66, 0, q)]], paint('#d9c79a', rough=0.8, coat=0), 0.018)
    framed(3.2, 0.02, -0.5)


def anchor(t):
    """Hung up at the bow, with its rope round it."""
    heavens(t, 11, 0.6)
    daylight(t, 2.9, (0.45, 0.8, -0.7))
    sea(t, z=-1.9, near=-1, reach=50, high=1.3)
    iron = mat('iron', lambda: grained({'white': '#4d5058', 'black': '#5d606c'}.get(t.kind, '#30333b'), {'white': '#8b8f98', 'black': '#a9adba'}.get(t.kind, '#6f747f'), (6, 6, 6), 0.2, 0.36, metal=0.7, coat=0.3, spread=(0.2, 0.85), deep=0.02))
    c = Clay()
    c.add(bar((0, 0, 0.72), (0, 0, -0.72), 0.075, 0.105), k=0.03)
    bow = [(0.74 * math.sin(a), 0, -0.06 - 0.72 * math.cos(a)) for a in np.linspace(-1.02, 1.02, 13)]
    c.add(limb(bow, [0.05 + 0.055 * math.cos(1.45 * a) for a in np.linspace(-1.02, 1.02, 13)]), k=0.05)
    for s in (-1, 1):
        x, z = s * 0.63, -0.43
        w = np.array([s * 0.5, 0, 0.87])
        w /= np.linalg.norm(w)
        beside = np.array([w[2], 0, -w[0]])
        c.add(spike((x, 0, z), tuple(np.array([x, 0, z]) + w * 0.27), 0.07), k=0.02)
        tri = [(x, z) + 0 * w[[0, 2]] + (w * 0.24)[[0, 2]], (x, z) + (beside * 0.2 - w * 0.07)[[0, 2]], (x, z) - (beside * 0.2 + w * 0.07)[[0, 2]]]
        for i in range(3):
            c.add(bar((tri[i][0], 0, tri[i][1]), (tri[(i + 1) % 3][0], 0, tri[(i + 1) % 3][1]), 0.035), k=0.05)
        c.add(leaf((x, -0.02, z + 0.04), 0.4, 0.3, 0.05, (90, 0, 0)) if False else lump((x + w[0] * 0.05, 0, z + w[2] * 0.05), (0.12, 0.05, 0.12)), k=0.08)
    c.add(hoop((0, 0, 0.88), 0.15, 0.036, (90, 0, 0)), k=0.01)
    c.mesh(iron, FINE)
    oak = wood(4, '#5a3418', '#a2693a', 'x', 0.5, 0.2)
    rod(0.075, 1.02, (0, 0, 0.53), oak, (0, 90, 0), 0.03)
    for x in (-0.36, -0.13, 0.13, 0.36):
        rod(0.082, 0.05, (x, 0, 0.53), iron, (0, 90, 0), 0.008)
    # The rope comes down from above and goes round the shank.
    hemp = mat('hemp', lambda: grained('#a07c48', '#e6cd98', (60, 60, 60), 0.4, 0.85, coat=0, deep=0.01))
    line = [(-0.9, 0.3, 1.9), (-0.4, 0.05, 1.3), (-0.02, -0.02, 1.0), (0.05, 0.02, 0.86)]
    line += [(0.13 * math.cos(a), 0.13 * math.sin(a), 0.36 - 0.075 * a / TAU * 1.0) for a in np.arange(math.pi / 2, TAU * 5.2, 0.7)]
    line += [(0.2, -0.2, -0.1), (0.38, -0.12, -0.2), (0.3, -0.1, -0.5), (0.08, -0.16, -0.62), (-0.2, -0.12, -0.7), (-0.3, -0.1, -0.95), (-0.26, -0.1, -1.4)]
    strands([line], hemp, 0.043)
    group([o for o in bpy.data.objects if o.parent is None and o.type in ('MESH', 'CURVE') and o.name != 'net'], (0.0, 0, 0.02), (0, -14, 0), 0.84)
    # The planks of the ship behind it.
    hull = [mat(f'hull{i}', lambda: wood(5 + i, '#3d2213', '#7a4a28', 'x', 0.55, 0.15)) for i in range(3)]
    for i in range(12):
        z = -1.75 + 0.27 * i
        end = -0.12 - 0.045 * i + 0.012 * i * i
        line = paint(t.paint, rough=0.4, coat=0.4) if i == 8 else hull[i % 3]
        strands([[(end, 1.3, z), (end - 0.35, 1.0, z + 0.01), (end - 1.2, 0.72, z + 0.05), (end - 3, 0.5, z + 0.1)]], line, 0.133)
    framed(3.0, 0.02, -0.1)


# ---- the third tier: out at sea

def galleon(t):
    import galleon as ship
    heavens(t, 2, 0.75)
    daylight(t, 3.0, (0.5, 0.8, -0.75))
    g = ship.galleon(t.paint if t.kind != 'white' else '#dcd3bf', {'black': '#3c3d47', 'red': '#f6dcb8'}.get(t.kind, '#f4ead4'), ink={'black': '#c9ccd8'}.get(t.kind, '#2a211c'), torn=1.0 if t.kind == 'black' else 0)
    g.rotation_euler = (math.radians(3), math.radians(-3), math.radians(-38))
    g.location = (-0.24, 0.0, -0.86)
    sea(t, z=-0.9, near=-3.6, reach=40, seed=1, foam=[(0.5, -0.56, 0.12), (0.08, -0.36, 0.3), (-0.62, 0.2, 0.34)])
    framed(3.7, -0.05, -0.42, (0.36, HERE[1]))
    sun(t, 0.7, 0.38)


def kraken(t):
    import galleon as ship
    heavens(t, 4, 0.7)
    daylight(t, 2.8, (0.5, 0.8, -0.75))
    skin, pale, dark = {'white': ('#b9b4aa', '#f4efe2', '#4c4a4a'), 'blue': ('#1f5be0', '#bcd6ff', '#0a1c55'), 'green': ('#1f9a55', '#cdf2c0', '#06371f'),
                        'red': ('#c92a2c', '#ffc9a8', '#4a0a10'), 'black': ('#2c2d36', '#9a9dad', '#0a0a0e')}[t.kind]
    ship.kraken(skin, pale, dark, {'white': '#3f7f8c'}.get(t.kind, '#f7c52c'))
    group([o for o in bpy.data.objects if o.parent is None and o.type in ('MESH', 'EMPTY')], (0, 0, -0.82), (0, 0, 0), 0.8)
    sea(t, z=-0.86, near=-3.6, reach=40, high=1.4, seed=2, foam=[(-0.62, -0.02, 0.2), (0.72, 0.05, 0.2), (0.44, -0.5, 0.15), (-0.44, -0.54, 0.14), (0.02, 0.5, 0.6)])
    framed(3.2, 0.0, -0.32)
    sun(t, 0.02, 0.34)


def island(t):
    import galleon as ship
    heavens(t, 6, 0.8)
    daylight(t, 3.0, (0.55, 0.8, -0.8))
    rock, leaf_, sand = {'white': ('#c6beae', '#8f9f86', '#ede4cf'), 'blue': ('#8f97ad', '#3a7f86', '#d9d8cf'), 'green': ('#8f9270', '#3f9a3a', '#e6dba0'),
                         'red': ('#a8705a', '#7a6a32', '#f0bd86'), 'black': ('#5c5e6c', '#39483f', '#8a8a92')}[t.kind]
    ship.skull_island(rock, '#17110e', leaf_, sand, {'black': '#9fffe2', 'red': '#ffb13a'}.get(t.kind))
    group([o for o in bpy.data.objects if o.parent is None and o.type in ('MESH', 'CURVE')], (0, 0.1, -0.82), (0, 0, -8), 0.86)
    sea(t, z=-0.86, near=-3.6, reach=40, seed=3, foam=[(0.05, 0.1, 1.08), (0.0, -0.3, 0.5)])
    framed(3.3, 0.0, -0.36)
    sun(t, 0.74, 0.36)


def fort(t):
    import galleon as ship
    heavens(t, 9, 0.75)
    daylight(t, 3.0, (0.55, 0.8, -0.8))
    stone, leaf_ = {'white': ('#ddd5c4', '#93a289'), 'blue': ('#a9b3cb', '#3a7f86'), 'green': ('#b8bd98', '#3f9a3a'), 'red': ('#d29a7c', '#7a6a32'), 'black': ('#6c6e7c', '#39483f')}[t.kind]
    ship.fort(t.paint if t.kind != 'white' else '#8f8570', stone, '#1b1512', leaf_)
    group([o for o in bpy.data.objects if o.parent is None and o.type in ('MESH', 'CURVE')], (0, 0.1, -0.74), (0, 0, -16), 0.86)
    sea(t, z=-0.86, near=-3.6, reach=40, seed=4, foam=[(0.0, 0.2, 0.98)])
    framed(3.2, 0.02, -0.36)
    sun(t, 0.78, 0.3)


TIERS = [[spyglass, cutlass, compass, hourglass], [cannon, wheel, flag, anchor], [galleon, kraken, island, fort]]
