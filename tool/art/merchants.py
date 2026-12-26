"""The twelve merchants of Bazaar, from every country that the road goes through.
They are made as the captains of Plunder are (captains.py), and look out of the
picture in the same way.
"""
import captains
from captains import (LINEN, clay, cloth, earring, eye, gold, lid)
from sculpt import *
from sculpt import _edge
from shapely.geometry import LineString


def fine(k=1.0):
    return captains.FINE * k


# ---- what they wear

def prism(line, behind=0.15):
    """All that is seen within a closed [line] of (x, z), back to [behind]."""
    p, edge = np.array(line, float), _edge(line)
    return Shape(lambda q: np.maximum(edge(q[..., 0], q[..., 2]), q[..., 1] - behind),
                 (p[:, 0].min(), -9, p[:, 1].min()), (p[:, 0].max(), behind, p[:, 1].max()))


def along(line, wide):
    """The outline of a band along a [line] of (x, z)."""
    return [tuple(p) for p in LineString(line).buffer(wide / 2, cap_style=2, join_style=1).simplify(0.004).exterior.coords[:-1]]


def diamonds(line, wide, tone, ground, pitch=0.13):
    """The pattern on a band along a [line] of (x, z): a row of diamonds between two
    lines."""
    a = np.array(LineString(line).simplify(0.001).coords)
    d = np.diff(a, axis=0)
    long = np.linalg.norm(d, axis=1)
    start = np.concatenate([[0], np.cumsum(long)])[:-1]
    tone, ground = lin(tone), lin(ground)

    def do(p, was, out):
        q = p[:, [0, 2]][:, None] - a[:-1][None]
        t = np.clip((q * d).sum(-1) / long ** 2, 0, 1)
        off = q - t[..., None] * d
        side_ = (d[:, 0] * q[..., 1] - d[:, 1] * q[..., 0]) / long
        i = np.linalg.norm(off, axis=-1).argmin(1)
        r = np.arange(len(p))
        v = side_[r, i] / (wide / 2)
        u = (start[i] + t[r, i] * long[i]) / pitch % 1 - 0.5
        k = np.clip((0.44 - np.abs(u) - np.abs(v) * 0.62) / 0.06, 0, 1) - np.clip((0.2 - np.abs(u) - np.abs(v) * 0.62) / 0.06, 0, 1)
        k = np.maximum(k, np.clip((np.abs(v) - 0.76) / 0.05, 0, 1) * np.clip((0.95 - np.abs(v)) / 0.05, 0, 1))
        # Only the band itself has it.
        near = np.clip(1 - np.linalg.norm(was - ground, axis=1) / 0.04, 0, 1)
        return was + (tone - was) * (k * near)[:, None]
    return do


def robe(colour, trim, motif='#f0c25a', shirt=LINEN, z=-0.38, wide=1.0, deep=0.55, sash=None, open_=0.34, collar=True):
    """Shoulders in a robe that is folded over in front, with a woven border."""
    c = Clay(colour)
    c.add(lump((0, 0.12, z - 0.42), (wide, deep, 0.62)), colour)
    c.add(both(lambda s: lump((s * 0.72 * wide, 0.1, z - 0.3), (0.34, 0.36, 0.34))), colour, 0.16)
    c.worked(lambda p: 0.012 * np.sin(p[:, 0] * 15 + 3 * p[:, 2] + 2 * rough(p, 2, 3)) * np.clip((np.abs(p[:, 0]) - 0.45) / 0.2, 0, 1))
    body = c.shape()
    c.dye(prism([(-open_, z + 0.3), (open_, z + 0.3), (0.02, z - 0.66), (-0.06, z - 0.66)]), shirt, 0.02)
    # The one side lies over the other.
    for s in (1, -1):
        line = [(s * (open_ + 0.08), z + 0.24), (s * open_, z + 0.02), (s * 0.02, z - 0.62), (-s * 0.18, z - 1.0)]
        c.add(also(shell(body, -0.02, 0.045 if s > 0 else 0.07), prism(along(line, 0.2))), trim, 0.012)
        c.dyed(diamonds(line, 0.2, motif, trim))
    made = [c.mesh(cloth(), fine())]
    if collar:
        n = Clay(shirt)
        n.add(limb([(0.3 * math.sin(a), 0.06 - 0.4 * math.cos(a), z + 0.14 - 0.05 * math.cos(a)) for a in np.linspace(-2.2, 2.2, 9)], 0.075), shirt)
        made.append(n.mesh(cloth(), fine()))
    if sash:
        s = Clay(sash)
        for i in range(4):
            f = i * 0.085
            s.add(limb([(-0.98 + f * 0.6, 0.1, z - 0.02 - f), (-0.6, -0.3, z + 0.02 - f), (-0.12, -0.58, z - 0.34 - f), (0.4, -0.58, z - 0.66 - f), (0.8, -0.4, z - 0.9 - f)], [0.07, 0.075, 0.075, 0.075, 0.07]), sash, 0.03)
        made.append(s.mesh(cloth(), fine()))
    return made


def beads(tones, z=-0.28, far=0.42, deep=0.5, drop=0.26, size=0.055, y=0.06, pendant=None):
    """A string of them round the neck, in turns of the colours."""
    n = round(math.pi * (far + drop) / (2 * size) * 0.98)
    of = {}
    for i in range(n):
        a = math.pi * ((i + 0.5) / n - 0.5) * 1.12
        at = (far * math.sin(a), y - deep * math.cos(a) - 0.05, z - drop * math.cos(a) ** 2)
        of.setdefault(tones[i % len(tones)], []).append((at, (0, 0, 0), size * (1.0 if i % len(tones) else 1.12)))
    made = []
    for tone, places in of.items():
        m = gold() if tone == 'gold' else mat('bead ' + tone, lambda: paint(tone, rough=0.18, coat=0.9))
        laid(ball(1, (0, 0, -9), m), places)
    if pendant:
        at = (0, y - deep - 0.1, z - drop - 0.13)
        rod(0.12, 0.04, at, gold(), (90, 0, 0))
        ball(0.062, (at[0], at[1] - 0.03, at[2]), mat('bead ' + pendant, lambda: paint(pendant, rough=0.1, coat=1)), scale=(1, 0.6, 1))
    return made


def cap(z, colour, motif='#f0c25a', wide=0.5, tall=0.3, y=0.06, lean=(0, 0), tuft=None, x=0.0):
    """Small and round, of felt, with a pattern sewn round it."""
    c = Clay(colour)
    c.add(also(lump((0, 0, 0), (wide * 1.02, wide * 1.02, tall * 2.3)), side((0, 0, 0), (0, 0, -1)), side((0, 0, tall), (0, 0, 1)), k=0.05), colour, 0.02)
    tone = lin(motif)

    def sewn(p, was, out):
        a, up = np.arctan2(p[:, 0], -p[:, 1]), p[:, 2] / tall
        far = np.hypot(p[:, 0], p[:, 1]) / wide
        u = a / TAU * 13 % 1 - 0.5
        v = (up - 0.47) / 0.4
        k = np.clip((0.42 - np.abs(u) - np.abs(v) * 0.5) / 0.05, 0, 1) - np.clip((0.2 - np.abs(u) - np.abs(v) * 0.5) / 0.05, 0, 1)
        edge = np.clip((0.05 - np.abs(up - 0.07)) / 0.02, 0, 1)
        ring_ = np.clip((0.035 - np.abs(far - 0.5)) / 0.015, 0, 1) * (up > 0.9)
        k = np.maximum(np.maximum(k * (up < 0.92), edge), ring_)
        return was + (tone - was) * k[:, None]
    c.dyed(sewn)
    made = [c.mesh(cloth(), fine())]
    if tuft:
        made += tassel((0, 0, tall + 0.02), tuft, 0.42, (wide * 0.96, -0.12, tall - 0.12))
    return group(made, (x, y, z), (lean[1], lean[0], 0))


def tassel(at, colour, long=0.34, over=None, thick=1.0):
    """Threads that hang from a knot; on a cord that goes [over] to there first."""
    m = mat('thread ' + colour, lambda: paint(colour, rough=0.55, coat=0.1))
    made, r = [], random.Random(len(colour) + round(at[0] * 100))
    end = over or at
    if over:
        made.append(strands([[at, ((at[0] + end[0]) / 2, (at[1] + end[1]) / 2, max(at[2], end[2]) + 0.05), end]], m, 0.022 * thick))
        made.append(ball(0.04, at, m))
    x, y, z = end
    made.append(ball(0.062 * thick, (x, y, z - 0.03), m, scale=(1, 1, 1.1)))
    made.append(ring(0.05 * thick, 0.016 * thick, (x, y, z - 0.085), gold()))
    lines = []
    for _ in range(46):
        a, q = r.uniform(0, TAU), 0.075 * thick * math.sqrt(r.random())
        lines.append([(x + 0.4 * q * math.cos(a), y + 0.4 * q * math.sin(a), z - 0.06), (x + q * math.cos(a), y + q * math.sin(a), z - 0.06 - long * 0.5), (x + q * 1.15 * math.cos(a), y + q * 1.15 * math.sin(a), z - 0.06 - long * r.uniform(0.92, 1.05))])
    made.append(strands(lines, m, 0.013 * thick))
    return made


def shawl(colour, stripe=None, z=-0.2, wide=0.62, deep=0.52, ends=True):
    """Wound loosely round the neck, with fringes at its end."""
    c = Clay(colour)
    for q, w, d in ((z + 0.1, wide * 0.92, deep * 0.94), (z - 0.03, wide, deep * 1.04), (z - 0.17, wide * 0.96, deep * 1.1)):
        c.add(limb([(-w, 0.08, q + 0.12), (-w * 0.66, -d * 0.84, q + 0.03), (0, -d - 0.08, q - 0.04), (w * 0.66, -d * 0.84, q + 0.03), (w, 0.08, q + 0.12)], [0.09, 0.105, 0.115, 0.105, 0.09]), colour, 0.03)
    if ends:
        c.add(limb([(0.34, -deep - 0.08, z - 0.12), (0.42, -deep - 0.14, z - 0.46), (0.38, -deep - 0.12, z - 0.9)], [0.09, 0.14, 0.15]), colour, 0.03)
    if stripe:
        t = lin(stripe)

        def do(p, was, out):
            a = np.arctan2(p[:, 0], -p[:, 1])
            u = np.where(p[:, 2] < z - 0.3, p[:, 2] / 0.16, a / 0.42) % 1
            return was + (t - was) * (np.clip((0.2 - np.abs(u - 0.5)) / 0.04, 0, 1) * 0.9)[:, None]
        c.dyed(do)
    c.worked(lambda p: 0.008 * np.sin(p[:, 0] * 9 + p[:, 2] * 34))
    return c.mesh(cloth(), fine())


def spectacles(x, y, z, r=0.18, turn=10, half=False, back=0.55):
    """Round ones of brass, or half a pair to look over."""
    for s in (-1, 1):
        ring(r, 0.022, (s * x, y, z), gold(), (90, 0, s * turn))
        strands([[(s * (x + r * 0.97), y + 0.03, z), (s * (x + r + 0.13), y + back * 0.6, z + 0.05), (s * (x + r + 0.12), y + back, z + 0.05)]], gold(), 0.015)
    strands([[(-(x - r), y - 0.02, z + 0.03), (0, y - 0.05, z + 0.07), (x - r, y - 0.02, z + 0.03)]], gold(), 0.018)


# ---- the merchants

def camel():
    """He has been everywhere, and did not think much of it."""
    fur, pale, dark = '#c99655', '#ecd2a2', '#5d3a20'
    c = Clay(fur)
    c.add(lump((0, 0.12, 0.98), (0.45, 0.48, 0.38)), fur)
    c.add(limb([(0, 0.34, -0.7), (0, 0.3, 0.0), (0, 0.16, 0.72)], [0.46, 0.37, 0.33]), fur, 0.15)
    c.add(limb([(0, -0.06, 0.92), (0, -0.46, 0.62), (0, -0.68, 0.36)], [0.37, 0.31, 0.27]), fur, 0.12)
    c.add(both(lambda s: lump((s * 0.13, -0.84, 0.32), (0.2, 0.16, 0.18), (0, s * 14, 0))), pale, 0.04, 0.14)
    c.add(lump((0, -0.72, 0.1), (0.21, 0.2, 0.1)), pale, 0.05, 0.12)
    c.cut(limb([(-0.32, -0.7, 0.24), (-0.16, -0.9, 0.17), (0, -0.93, 0.2), (0.16, -0.9, 0.17), (0.32, -0.7, 0.24)], [0.012, 0.02, 0.02, 0.02, 0.012]), dark, 0.03)
    c.cut(bar((0, -0.99, 0.2), (0, -0.95, 0.42), 0.014), dark, 0.03)
    c.cut(both(lambda s: limb([(s * 0.06, -0.93, 0.44), (s * 0.16, -0.86, 0.5)], [0.026, 0.016])), dark, 0.03)
    c.add(both(lambda s: lump((s * 0.3, -0.24, 1.08), (0.2, 0.18, 0.12), (0, s * 20, 0))), fur, 0.08)
    c.cut(both(lambda s: lump((s * 0.3, -0.42, 0.93), 0.11)), dark, 0.04)
    c.add([lid((s * 0.3, -0.34, 0.92), 0.138, 9, s * -8) for s in (-1, 1)], fur, 0.03)
    c.add([lid((s * 0.3, -0.34, 0.92), 0.138, 32, 0, up=False) for s in (-1, 1)], pale, 0.03)
    c.add(both(lambda s: leaf((s * 0.4, 0.12, 1.16), 0.36, 0.12, 0.06, (0, s * 62, 0), 0.08)), fur, 0.05)
    c.dye(both(lambda s: leaf((s * 0.44, 0.03, 1.17), 0.28, 0.07, 0.05, (0, s * 62, 0), 0.08)), dark, 0.05, 0.6)
    # Wool on its head and down its throat.
    c.add(lump((0, 0.06, 1.34), (0.26, 0.28, 0.16)), '#a87440', 0.06)
    c.add(lump((0, -0.1, 0.02), (0.26, 0.26, 0.4)), '#a87440', 0.1)
    c.worked(lambda p: 0.03 * np.abs(rough(p, 8, 4)) * np.maximum(np.clip((p[:, 2] - 1.2) / 0.1, 0, 1), np.clip((0.3 - p[:, 2]) / 0.1, 0, 1)) + 0.007 * rough(p * np.array([1, 1, 0.5]), 13, 2))
    head = c.shape()
    c.mesh(clay(), fine())
    for s in (-1, 1):
        eye((s * 0.3, -0.34, 0.92), 0.13, '#6b4320', pupil=0.55, wide=0.84)
        strands([[(s * 0.3 + 0.135 * math.sin(a), -0.35 - 0.14 * math.cos(a), 0.95), (s * 0.3 + 0.2 * math.sin(a), -0.38 - 0.2 * math.cos(a), 0.945), (s * 0.3 + 0.26 * math.sin(a), -0.4 - 0.24 * math.cos(a), 0.985)] for a in np.linspace(-1.1, 1.1, 10)], mat('lash', lambda: paint('#2a1a12', rough=0.5, coat=0)), 0.012)
    # What it wears on the road: a woven band with tassels.
    b = Clay('#7b1f4d')
    line = [(-0.5, 1.16), (-0.2, 1.2), (0.2, 1.2), (0.5, 1.16)]
    b.add(also(shell(head, 0.0, 0.05), prism(along(line, 0.15), 0.3)), '#7b1f4d', 0.01)
    line2 = [(-0.45, 0.62), (0, 0.56), (0.45, 0.62)]
    b.add(also(shell(head, 0.0, 0.045), prism(along(line2, 0.11), 0.1)), '#7b1f4d', 0.01)
    b.dyed(diamonds(line, 0.15, '#f2b63c', '#7b1f4d', 0.14))
    b.dyed(diamonds(line2, 0.11, '#f2b63c', '#7b1f4d', 0.11))
    b.mesh(cloth(), fine())
    for s in (-1, 1):
        tassel((s * 0.5, -0.12, 1.12), '#e2703a', 0.42, thick=1.5)
        tassel((s * 0.43, -0.34, 0.6), '#f0b23a', 0.3, thick=1.2)
    tassel((0, -0.4, 1.17), '#f0b23a', 0.12, thick=1.1)
    robe('#4a3b6b', '#d8743a', collar=False, open_=0.46)
    beads(['#e2703a', 'gold', '#f3e6cc'], z=-0.4, far=0.5, deep=0.5, drop=0.24, size=0.06)


def fennec():
    """She hears what everybody else is paying."""
    fur, pale, dark = '#e2b878', '#fbf0dc', '#4a3020'
    c = Clay(fur)
    c.add(lump((0, 0.1, 0.5), (0.54, 0.5, 0.45)), fur)
    c.add(lump((0, 0.14, 0.0), (0.36, 0.36, 0.5)), fur, 0.2)
    c.add(both(lambda s: lump((s * 0.38, -0.08, 0.34), (0.3, 0.26, 0.22), (0, s * -18, 0))), pale, 0.1, 0.16)
    c.add(limb([(0, -0.2, 0.42), (0, -0.56, 0.35), (0, -0.8, 0.33)], [0.26, 0.15, 0.085]), pale, 0.08, 0.14)
    c.add(limb([(0, -0.3, 0.68), (0, -0.58, 0.46), (0, -0.78, 0.38)], [0.14, 0.08, 0.05]), fur, 0.06, 0.05)
    c.cut(limb([(-0.17, -0.58, 0.28), (0, -0.82, 0.255), (0.17, -0.58, 0.28)], [0.01, 0.014, 0.01]), dark, 0.02)
    # Ears nearly as large as the rest of it.
    pinna = lambda w, h: [tuple(p) for p in smoothed([(-w * 0.62, 0), (-w, h * 0.34), (-w * 0.72, h * 0.72), (-w * 0.12, h), (w * 0.2, h), (w * 0.76, h * 0.7), (w, h * 0.34), (w * 0.62, 0)], 2)]
    for s in (-1, 1):
        at, turn = (s * 0.36, 0.1, 0.72), (0, s * 25, s * -12)
        c.add(sheet_(pinna(0.34, 0.92), 0.09, lambda x, z: 0.85 * x * x - 0.04, at, turn), fur, 0.09)
        c.dye(sheet_([(x, z + 0.06) for x, z in pinna(0.24, 0.76)], 0.08, lambda x, z: 0.85 * x * x - 0.12, at, turn), '#f0c9a8', 0.06)
    c.cut(both(lambda s: lump((s * 0.23, -0.4, 0.57), 0.115)), dark, 0.03)
    c.add([lid((s * 0.23, -0.34, 0.57), 0.135, 26, s * -16) for s in (-1, 1)], fur, 0.02)
    c.add([lid((s * 0.23, -0.34, 0.57), 0.135, 40, s * -8, up=False) for s in (-1, 1)], pale, 0.02)
    c.add(both(lambda s: lump((s * 0.2, -0.36, 0.78), (0.1, 0.08, 0.045), (0, s * 12, 0))), pale, 0.05)
    c.worked(lambda p: 0.01 * np.abs(rough(p * np.array([1, 1, 0.45]), 14, 3)) * np.clip((p[:, 1] + 0.55) / 0.15, 0, 1))
    c.mesh(clay(), fine())
    n = Clay('#2a1d1a')
    n.add(lump((0, -0.88, 0.385), (0.075, 0.06, 0.058)))
    n.mesh(clay(rough_=0.15, coat=0.9, wash=0.3, edge=0.1), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.23, -0.34, 0.57), 0.132, '#8a4f1c', pupil=0.52, wide=0.84)
    spectacles(0.24, -0.56, 0.555, 0.185, 14, back=0.5)
    earring((0.72, 0.02, 1.02), 0.1)
    robe('#a8472f', '#3b2a55', shirt='#f1e6cf')
    shawl('#6a4a86', '#e6b04a', z=-0.16, wide=0.56, deep=0.48)


def on_brow(head, line, colour, motif, thick=0.05):
    """A cloth that hangs over the forehead, cut along a [line], with a border."""
    c = Clay(colour)
    c.add(also(shell(head, -0.01, thick), prism(line, 0.4)), colour, 0.01)
    p, tone = Polygon(line), lin(motif)
    rim = _edge([tuple(q) for q in p.exterior.coords[:-1]])
    star_ = _edge(list(star(8, 0.15, 0.07).exterior.coords)[:-1])
    cx, cz = p.centroid.x, p.centroid.y

    def do(q, was, out):
        d = -rim(q[:, 0], q[:, 2])
        k = np.clip((d - 0.03) / 0.008, 0, 1) * np.clip((0.055 - d) / 0.008, 0, 1)
        k = np.maximum(k, np.clip(-star_(q[:, 0] - cx, q[:, 2] - cz - 0.05) / 0.01, 0, 1))
        return was + (tone - was) * k[:, None]
    c.dyed(do)
    c.mesh(cloth(), fine())
    # A fringe of small gold drops along its lower edge.
    at = []
    for q in np.linspace(0, p.exterior.length, 40, endpoint=False):
        e = p.exterior.interpolate(q)
        if e.y < cz + 0.02:
            at.append((e.x, e.y))
    return at


def surface(head, x, z, y0=-1.6, y1=0.4):
    """Where the front of something is, as far as it is seen there."""
    y = np.linspace(y0, y1, 400)
    d = head.far(np.stack([np.full(400, x), y, np.full(400, z)], 1)[None])[0]
    inside = np.flatnonzero(d < 0)
    return float(y[inside[0]]) if len(inside) else 0.0


def elephant():
    """She never forgets what anybody owes her."""
    skin, pale, dark = '#8c8894', '#dca79c', '#4d4852'
    c = Clay(skin)
    c.add(lump((0, 0.12, 0.74), (0.55, 0.52, 0.52)), skin)
    c.add(both(lambda s: lump((s * 0.22, 0.04, 1.1), (0.3, 0.34, 0.26))), skin, 0.1)
    c.add(lump((0, 0.14, 0.0), (0.5, 0.46, 0.6)), skin, 0.2)
    c.add(both(lambda s: lump((s * 0.34, -0.22, 0.46), (0.26, 0.3, 0.26))), skin, 0.1)
    for s in (-1, 1):
        ear = [tuple(p) for p in smoothed([(0, 0.46), (0.3, 0.56), (0.62, 0.44), (0.76, 0.1), (0.62, -0.28), (0.34, -0.58), (0.12, -0.4), (0, -0.06)], 3)]
        c.add(sheet_([(s * x, z) for x, z in ear][::s], 0.1, lambda x, z: 0.25 * np.abs(x) + 0.05 * np.sin(5 * z + 2 * np.abs(x)), (s * 0.44, 0.06, 0.72)), skin, 0.07)
        c.dye(lump((s * 1.0, 0.1, 0.56), (0.24, 0.5, 0.38)), pale, 0.3, 0.75)
    trunk = [(0, -0.3, 0.74), (0, -0.62, 0.5), (0.0, -0.76, 0.12), (0.02, -0.8, -0.24), (0.2, -0.88, -0.48), (0.46, -0.94, -0.4), (0.5, -0.96, -0.2)]
    c.add(limb(trunk, [0.3, 0.235, 0.185, 0.155, 0.135, 0.115, 0.1]), skin, 0.08)
    c.cut(lump((0.5, -0.99, -0.09), (0.06, 0.05, 0.05)), dark, 0.02)
    c.cut(limb([(0.24, -0.4, 0.2), (0.14, -0.5, 0.06), (-0.14, -0.5, 0.06), (-0.24, -0.4, 0.2)], [0.03, 0.05, 0.05, 0.03]), dark, 0.05)
    c.cut(both(lambda s: lump((s * 0.36, -0.42, 0.8), 0.085)), dark, 0.04)
    c.add([lid((s * 0.35, -0.35, 0.8), 0.108, 14, s * 10) for s in (-1, 1)], skin, 0.025)
    c.add([lid((s * 0.35, -0.35, 0.8), 0.108, 34, 0, up=False) for s in (-1, 1)], skin, 0.025)
    rings = lambda p: -0.012 * np.clip(np.sin(p[:, 2] * 44 + 5 * p[:, 0]) - 0.35, 0, 1) * np.clip((0.55 - p[:, 2]) / 0.1, 0, 1) * np.clip((-p[:, 1] - 0.42) / 0.1, 0, 1)
    c.worked(lambda p: rings(p) + 0.006 * rough(p, 11, 5))
    head = c.shape()
    c.mesh(clay(rough_=0.5, coat=0.15), fine())
    for s in (-1, 1):
        eye((s * 0.35, -0.35, 0.8), 0.102, '#7a4a20', pupil=0.55, wide=0.84)
        t = Clay('#f6ecd4')
        t.add(limb([(s * 0.27, -0.42, 0.3), (s * 0.36, -0.68, 0.1), (s * 0.4, -0.95, 0.16)], [0.085, 0.07, 0.025]), None, 0.01)
        t.mesh(clay(rough_=0.25, coat=0.6), fine(0.9))
        ring(0.09, 0.026, (s * 0.335, -0.6, 0.155), gold(), (52, 0, s * 14))
    line = [tuple(p) for p in smoothed([(-0.42, 1.3), (0, 1.42), (0.42, 1.3), (0.3, 0.98), (0.0, 0.7), (-0.3, 0.98)], 1)]
    drops = on_brow(head, line, '#8e2352', '#f3bd48')
    laid(ball(1, (0, 0, -9), gold()), [((x, surface(head, x, z - 0.02) - 0.05, z - 0.035), (0, 0, 0), 0.036) for x, z in drops])
    robe('#d08a34', '#5a2a5c', '#f7d98c', shirt='#f3e9d6', wide=1.02)
    beads(['#c8452e', 'gold'], z=-0.34, far=0.5, deep=0.52, drop=0.2, size=0.058)


def tiger():
    """He is open to any reasonable offer."""
    fur, pale, dark = '#e2862a', '#fbf0dc', '#2b1a14'
    c = Clay(fur)
    c.add(lump((0, 0.08, 0.6), (0.66, 0.58, 0.54)), fur)
    c.add(lump((0, 0.12, 0.0), (0.5, 0.44, 0.5)), fur, 0.2)
    c.add(both(lambda s: lump((s * 0.46, 0.0, 0.34), (0.3, 0.28, 0.32), (0, s * -16, 0))), pale, 0.12, 0.2)
    c.add(both(lambda s: lump((s * 0.16, -0.52, 0.36), (0.22, 0.19, 0.17))), pale, 0.05, 0.12)
    c.add(lump((0, -0.44, 0.16), (0.2, 0.2, 0.13)), pale, 0.07, 0.12)
    c.add(limb([(0, -0.38, 0.9), (0, -0.54, 0.66), (0, -0.62, 0.52)], [0.14, 0.13, 0.11]), fur, 0.08)
    c.add(both(lambda s: lump((s * 0.27, -0.42, 0.86), (0.18, 0.1, 0.1), (0, s * 16, 0))), pale, 0.06, 0.1)
    for s in (-1, 1):
        c.add(lump((s * 0.5, 0.06, 1.06), (0.21, 0.08, 0.2), (0, s * 10, 0)), fur, 0.05)
        c.cut(lump((s * 0.5, -0.04, 1.06), (0.13, 0.06, 0.12)), pale, 0.03)
    c.cut([limb([(0, -0.7, 0.33), (s * 0.1, -0.72, 0.26), (s * 0.27, -0.62, 0.25)], [0.015, 0.016, 0.01]) for s in (-1, 1)], dark, 0.02)
    c.cut(both(lambda s: lump((s * 0.27, -0.5, 0.68), (0.13, 0.12, 0.11))), dark, 0.03)
    c.add([lid((s * 0.27, -0.42, 0.67), 0.138, 18, s * -24) for s in (-1, 1)], fur, 0.025)
    c.add([lid((s * 0.27, -0.42, 0.67), 0.138, 36, s * -10, up=False) for s in (-1, 1)], pale, 0.025)

    def stripes(p, was, out):
        x, y, z = p.T
        a = np.abs(x)
        brow = np.sin((z * 1.0 + a * 0.5) * 27 + 1.1 * np.sin(a * 9)) * np.clip((z - 0.82) / 0.08, 0, 1) * np.clip((0.4 - a) / 0.1, 0, 1)
        side_ = np.sin((z - 0.35 * a) * 21 + 1.4 * np.sin(y * 7 + 1)) * np.clip((a - 0.4) / 0.08, 0, 1)
        k = np.clip((np.maximum(brow, side_) - 0.38) / 0.22, 0, 1) * np.clip((0.2 + y + 0.62) / 0.12, 0, 1) * (z < 1.12)
        return was + (lin(dark) - was) * (0.95 * k)[:, None]
    c.dyed(stripes)
    c.worked(lambda p: 0.007 * rough(p * np.array([1, 1, 0.5]), 14, 2))
    c.mesh(clay(), fine())
    n = Clay('#c4655c')
    n.add(lump((0, -0.7, 0.475), (0.1, 0.06, 0.06)))
    n.mesh(clay(rough_=0.25, coat=0.6), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.27, -0.42, 0.67), 0.134, '#e7b52a', pupil=0.4, wide=0.86)
    white = mat('whisker', lambda: paint('#fbf7ee', rough=0.4, coat=0.2))
    strands([[(s * 0.24, -0.66, 0.37 - 0.05 * i), (s * 0.54, -0.7, 0.42 - 0.1 * i), (s * 0.88, -0.58, 0.43 - 0.17 * i)] for s in (-1, 1) for i in range(3)], white, 0.012)
    cap(1.04, '#5b1f4a', '#f0c25a', 0.44, 0.27, lean=(7, 0), tuft='#e8a62e')
    robe('#2f3e55', '#c9702c', '#fbe3a4')
    beads(['#f3e6cc', '#c8452e', 'gold'], z=-0.26, far=0.44, deep=0.5, drop=0.22, size=0.05)


def peacock():
    """Nobody lays out his wares as he does."""
    blue, pale, dark, horn = '#1d5fa6', '#f4eee0', '#14233f', '#8d8a84'
    eyes = [mat('barb', lambda: paint('#2c8a63', rough=0.45, coat=0.3)), mat('barb1', lambda: paint('#c8912f', rough=0.35, coat=0.5, metal=0.4)),
            mat('barb2', lambda: paint('#1f9c98', rough=0.3, coat=0.6)), mat('barb3', lambda: paint('#17296e', rough=0.25, coat=0.8))]
    stalk = mat('stalk', lambda: paint('#d8c78f', rough=0.5))
    for row, (far, count, y) in enumerate(((1.28, 13, 0.62), (1.02, 12, 0.54), (0.78, 9, 0.46))):
        for i in range(count):
            a = math.radians(-112 + 224 * (i + 0.5 * (row % 2) * 0) / (count - 1))
            x, z = far * math.sin(a), 0.3 + far * math.cos(a)
            turn = (0, math.degrees(a), 0)
            plume = affinity.scale(circle(1), 0.2, 0.31, origin=(0, 0))
            bits = solid(plume, 0.02, (0, 0, 0), eyes[0], 0.004) + solid(moved(affinity.scale(circle(1), 0.125, 0.155, origin=(0, 0)), 0, 0.1), 0.02, (0, 0, 0.014), eyes[1], 0.004) \
                + solid(moved(affinity.scale(circle(1), 0.092, 0.115, origin=(0, 0)), 0, 0.105), 0.02, (0, 0, 0.026), eyes[2], 0.004) + solid(moved(circle(0.052), 0, 0.09), 0.02, (0, 0, 0.038), eyes[3], 0.004)
            for o in bits:
                o.rotation_euler = (math.radians(90), 0, 0)
                o.location = (0, -o.location[2], 0)
            group(bits, (x, y - 0.02 * (i % 2), z), turn)
            strands([[(x * 0.2, y + 0.03, 0.3 + (z - 0.3) * 0.2), (x * 0.9, y + 0.03, 0.3 + (z - 0.3) * 0.9)]], stalk, 0.012)
    c = Clay(blue)
    c.add(lump((0, 0.02, 0.82), (0.36, 0.37, 0.33)), blue)
    c.add(limb([(0, 0.22, -0.6), (0, 0.16, 0.05), (0, 0.04, 0.76)], [0.5, 0.33, 0.3]), blue, 0.1)
    c.dye(both(lambda s: lump((s * 0.24, -0.26, 0.98), (0.2, 0.2, 0.05), (0, s * -14, 0))), pale, 0.03)
    c.dye(both(lambda s: lump((s * 0.25, -0.24, 0.74), (0.17, 0.2, 0.075), (0, s * 8, 0))), pale, 0.03)
    c.cut(both(lambda s: lump((s * 0.2, -0.32, 0.86), 0.07)), dark, 0.025)
    c.add([lid((s * 0.2, -0.26, 0.86), 0.097, 20, s * -18) for s in (-1, 1)], dark, 0.015)
    c.add([lid((s * 0.2, -0.26, 0.86), 0.097, 38, 0, up=False) for s in (-1, 1)], dark, 0.015)

    def sheen(p, was, out):
        k = np.clip((0.55 - p[:, 2]) / 0.9, 0, 1)[:, None]
        rows = (0.5 + 0.5 * np.sin(p[:, 2] * 46 + 1.4 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 12)))[:, None]
        return np.where(was.mean(1, keepdims=True) > 0.4, was, (was + (lin('#1c9c96') - was) * k) * (0.72 + 0.42 * rows))
    c.dyed(sheen)
    c.worked(lambda p: 0.009 * np.sin(p[:, 2] * 46 + 1.4 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 12)) * np.clip((0.7 - p[:, 2]) / 0.2, 0, 1))
    c.mesh(clay(rough_=0.32, coat=0.5), fine())
    b = Clay(horn)
    b.add(limb([(0, -0.26, 0.82), (0, -0.52, 0.8), (0, -0.68, 0.7)], [0.115, 0.085, 0.012]), horn)
    b.add(limb([(0, -0.26, 0.74), (0, -0.5, 0.71)], [0.09, 0.02]), horn, 0.02)
    b.cut(both(lambda s: lump((s * 0.07, -0.44, 0.84), (0.012, 0.045, 0.014))), dark, 0.01)
    b.mesh(clay(rough_=0.25, coat=0.6), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.2, -0.26, 0.86), 0.093, '#a3661e', pupil=0.55, wide=0.88)
    crest = mat('crest', lambda: paint('#1b6fb0', rough=0.35, coat=0.4))
    for a in np.linspace(-38, 38, 7):
        x, z = math.sin(math.radians(a)), math.cos(math.radians(a))
        strands([[(0.06 * x, 0.02, 1.1), (0.24 * x, 0.02, 1.1 + 0.22 * z), (0.42 * x, 0.02, 1.1 + 0.38 * z)]], stalk, 0.011)
        ball(0.055, (0.45 * x, 0.02, 1.1 + 0.41 * z), crest, scale=(1, 0.5, 1.25), turn=(0, a, 0))
    robe('#6d1c48', '#e0a13a', '#6d1c48', shirt='#f3e8d2', collar=False)
    beads(['gold'], z=-0.12, far=0.36, deep=0.4, drop=0.14, size=0.04)
    beads(['gold', '#f3e6cc'], z=-0.24, far=0.44, deep=0.48, drop=0.2, size=0.045, pendant='#c8452e')


def redpanda():
    """All that she sells she carries on her head."""
    fur, pale, dark = '#b4501f', '#fbf0dc', '#38201a'
    c = Clay(fur)
    c.add(lump((0, 0.08, 0.56), (0.64, 0.54, 0.48)), fur)
    c.add(lump((0, 0.12, 0.0), (0.44, 0.42, 0.5)), dark, 0.18)
    c.add(both(lambda s: lump((s * 0.42, -0.06, 0.38), (0.3, 0.28, 0.24), (0, s * -14, 0))), pale, 0.1, 0.12)
    c.add(lump((0, -0.46, 0.38), (0.25, 0.24, 0.18)), pale, 0.08, 0.1)
    c.add(lump((0, -0.4, 0.24), (0.17, 0.18, 0.1)), pale, 0.06, 0.1)
    c.add(limb([(0, -0.38, 0.72), (0, -0.56, 0.5)], [0.12, 0.09]), fur, 0.07, 0.05)
    for s in (-1, 1):
        c.add(lump((s * 0.54, 0.06, 0.96), (0.2, 0.08, 0.24), (0, s * 26, 0)), pale, 0.05, 0.05)
        c.cut(lump((s * 0.55, -0.05, 0.96), (0.12, 0.06, 0.16), (0, s * 26, 0)), dark, 0.03)
        c.add(lump((s * 0.25, -0.38, 0.76), (0.13, 0.1, 0.075), (0, s * 14, 0)), pale, 0.05, 0.05)
        # A stripe from each eye down to the chin.
        c.dye(limb([(s * 0.27, -0.44, 0.56), (s * 0.34, -0.42, 0.36), (s * 0.3, -0.34, 0.18)], [0.09, 0.085, 0.07]), fur, 0.06)
    c.cut([limb([(0, -0.7, 0.36), (s * 0.08, -0.68, 0.29), (s * 0.19, -0.6, 0.3)], [0.013, 0.014, 0.01]) for s in (-1, 1)], dark, 0.02)
    c.cut(both(lambda s: lump((s * 0.25, -0.46, 0.6), 0.11)), dark, 0.03)
    c.add([lid((s * 0.25, -0.39, 0.6), 0.132, 30, s * 6) for s in (-1, 1)], fur, 0.02)
    c.add([lid((s * 0.25, -0.39, 0.6), 0.132, 42, 0, up=False) for s in (-1, 1)], fur, 0.02)
    c.worked(lambda p: 0.011 * np.abs(rough(p * np.array([1, 1, 0.45]), 14, 6)) * np.clip((p[:, 1] + 0.5) / 0.15, 0, 1))
    c.mesh(clay(), fine())
    n = Clay('#241a1a')
    n.add(lump((0, -0.69, 0.45), (0.085, 0.055, 0.055)))
    n.mesh(clay(rough_=0.15, coat=0.9, wash=0.3, edge=0.1), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.25, -0.39, 0.6), 0.128, '#4a2a16', pupil=0.6, wide=0.88)
    # A ring of cloth, and on it a basket that is full to the brim.
    ring(0.24, 0.07, (0, 0.04, 1.03), mat('pad', lambda: paint('#7b1f4d', rough=0.8, coat=0)))
    basket_((0, 0.04, 1.08), 0.42, 0.26, '#f0981e')
    robe('#7d6a3c', '#8e2b3e', '#f4cf74', shirt='#f1e6cf')
    shawl('#d9793a', '#fbe3a4', z=-0.18, wide=0.54, deep=0.48, ends=False)


def basket_(at, r, high, full):
    """A small round one, with a heap of something ground in it."""
    import baskets
    from vessels import Outline
    x, y, z = at
    before = set(bpy.data.objects)
    line = Outline([(r * math.cos(a), r * math.sin(a)) for a in np.arange(64) / 64 * TAU])
    thick = high / 6.6
    for j in range(4):
        baskets.coil(line, thick + 0.14 * r * (1 - j / 3) ** 1.5, thick + j * 1.8 * thick, thick, 30, 10, (0, 0.5, 0, 0.5)[j], '#8e2b3e', j, mat('straw', lambda: toned(0.6, 0.12, (40, 0.12))))
    n, a = 40, np.arange(48) / 48 * TAU
    t = np.linspace(0, 1, n)[:, None]
    f = (r - thick * 1.6) * t
    net(np.stack([f * np.cos(a), f * np.sin(a), high * 0.72 + r * 0.72 * (1 - t) ** 1.1 * np.ones_like(a)], -1), np.ones((n, 48, 1)) * lin(full), mat('ground', lambda: toned(0.85, 0.0, (60, 0.25))), (False, True))
    group([o for o in bpy.data.objects if o not in before], (x, y, z))


def goat():
    """He has read the small print."""
    fur, pale, dark, horn = '#b8a48a', '#f1e8d6', '#4b392c', '#7d5f41'
    c = Clay(fur)
    c.add(lump((0, 0.1, 0.78), (0.4, 0.44, 0.38)), fur)
    c.add(limb([(0, 0.3, -0.6), (0, 0.26, 0.05), (0, 0.14, 0.62)], [0.44, 0.35, 0.33]), fur, 0.14)
    c.add(limb([(0, -0.06, 0.74), (0, -0.44, 0.5), (0, -0.66, 0.34)], [0.34, 0.25, 0.185]), fur, 0.1)
    c.add(lump((0, -0.74, 0.34), (0.18, 0.13, 0.12)), pale, 0.06, 0.12)
    c.add(lump((0, -0.62, 0.2), (0.14, 0.16, 0.08)), pale, 0.05, 0.1)
    c.dye(limb([(0, -0.3, 0.98), (0, -0.56, 0.66), (0, -0.7, 0.48)], [0.13, 0.09, 0.07]), dark, 0.07, 0.7)
    c.cut(limb([(-0.17, -0.66, 0.29), (0, -0.88, 0.25), (0.17, -0.66, 0.29)], [0.01, 0.015, 0.01]), dark, 0.02)
    c.cut(both(lambda s: limb([(s * 0.04, -0.87, 0.36), (s * 0.11, -0.83, 0.42)], [0.02, 0.012])), dark, 0.02)
    c.add(both(lambda s: leaf((s * 0.34, 0.1, 0.86), 0.46, 0.13, 0.06, (0, s * 104, 0), 0.1)), fur, 0.05)
    c.dye(both(lambda s: leaf((s * 0.4, 0.0, 0.85), 0.36, 0.075, 0.06, (0, s * 104, 0), 0.1)), '#d9a99a', 0.05, 0.7)
    c.cut(both(lambda s: lump((s * 0.27, -0.36, 0.82), 0.09)), dark, 0.03)
    c.add([lid((s * 0.26, -0.29, 0.82), 0.115, 12, s * 12) for s in (-1, 1)], fur, 0.025)
    c.add([lid((s * 0.26, -0.29, 0.82), 0.115, 36, 0, up=False) for s in (-1, 1)], fur, 0.025)
    c.worked(lambda p: 0.012 * np.abs(rough(p * np.array([1, 1, 0.4]), 13, 5)) * np.clip((p[:, 1] + 0.42) / 0.15, 0, 1))
    c.mesh(clay(), fine())
    # Horns that go up like corkscrews.
    for s in (-1, 1):
        h = Clay(horn)
        a, b = np.array([s * 0.16, 0.06, 1.06]), np.array([s * 0.6, 0.2, 1.74])
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, (0, 1, 0))
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        long = np.linalg.norm(b - a)
        h.add(bar(a, b, 0.135, 0.03), horn)
        for turn in (0, math.pi):
            line = [a + d * long * t + (0.1 - 0.075 * t) * (math.cos(s * 9.5 * t + turn) * u + math.sin(s * 9.5 * t + turn) * v) for t in np.linspace(0, 1, 15)]
            h.add(limb(line, [0.075 - 0.055 * t for t in np.linspace(0, 1, 15)]), '#a5835c', 0.03, 0.03)
        h.worked(lambda p: 0.004 * np.sin((p @ d) * 90))
        h.mesh(clay(rough_=0.4, coat=0.3), fine())
    r = random.Random(4)
    white = mat('beard', lambda: paint('#f4ecdc', rough=0.6, coat=0))
    hairs = []
    for _ in range(260):
        a, f = r.uniform(0, TAU), math.sqrt(r.random())
        x, y = 0.14 * f * math.cos(a), -0.62 + 0.13 * f * math.sin(a)
        far = r.uniform(0.75, 1.05) * (1 - 0.35 * abs(x) / 0.14)
        hairs.append([(x, y, 0.2), (x * 1.5, y - 0.05, 0.18 - 0.32 * far), (x * 0.6 + r.uniform(-0.03, 0.03), y - 0.02 + r.uniform(-0.03, 0.03), 0.18 - 0.76 * far)])
    strands(hairs, white, 0.014)
    for s in (-1, 1):
        eye((s * 0.26, -0.29, 0.82), 0.11, '#d9a42a', pupil=0.45, wide=0.88)
    # He looks over his glasses.
    spectacles(0.175, -0.62, 0.62, 0.135, 12, back=0.52)
    robe('#5d3a63', '#d6a13c', '#5d3a63', shirt='#efe6d2')


def owl():
    """She only trades at night."""
    brown, pale, dark = '#8f6a44', '#f0dfbb', '#3a281c'
    c = Clay(brown)
    c.add(lump((0, 0.1, 0.62), (0.7, 0.58, 0.58)), brown)
    c.add(lump((0, 0.12, 0.0), (0.62, 0.48, 0.56)), brown, 0.2)
    for s in (-1, 1):
        c.add(leaf((s * 0.42, -0.06, 0.98), 0.5, 0.15, 0.07, (0, s * 28, 0), 0.05), brown, 0.07)
        c.dye(leaf((s * 0.43, -0.13, 1.02), 0.36, 0.07, 0.06, (0, s * 28, 0), 0.05), dark, 0.05, 0.8)
        c.add(lump((s * 0.29, -0.34, 0.62), (0.33, 0.2, 0.35), (0, 0, s * -14)), pale, 0.04, 0.03)
        c.cut(lump((s * 0.29, -0.6, 0.64), 0.205), dark, 0.03)
        c.add(lid((s * 0.28, -0.43, 0.64), 0.212, 34, s * -14), brown, 0.02, 0.01)
    c.add(limb([(-0.5, -0.42, 1.06), (-0.2, -0.52, 0.86), (0, -0.56, 0.74), (0.2, -0.52, 0.86), (0.5, -0.42, 1.06)], [0.05, 0.075, 0.07, 0.075, 0.05]), dark, 0.05, 0.05)

    def face(p, was, out):
        x, y, z = p.T
        s = np.sign(x)
        a, far = np.arctan2(z - 0.64, x - s * 0.29), np.hypot(z - 0.64, x - s * 0.29)
        near = np.clip((0.36 - far) / 0.02, 0, 1) * (y < -0.3)
        k = np.clip((np.sin(a * 22 + 3 * far) - 0.3) / 0.4, 0, 1) * near * 0.5
        rim_ = np.clip((0.03 - np.abs(far - 0.345)) / 0.015, 0, 1) * (y < -0.22) * (z < 0.9)
        rows = np.clip((np.sin(z * 30 + 1.2 * np.sin(np.arctan2(x, -y) * 14)) - 0.35) / 0.3, 0, 1) * (1 - near) * 0.6
        was = was + (lin('#b98a52') - was) * k[:, None]
        was = was + (lin(dark) - was) * np.maximum(rim_, rows * (was.mean(1) < 0.45))[:, None]
        return was
    c.dyed(face)
    c.worked(lambda p: 0.01 * np.sin(p[:, 2] * 30 + 1.2 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 14)))
    c.mesh(clay(), fine())
    b = Clay('#d79a2c')
    b.add(limb([(0, -0.46, 0.62), (0, -0.62, 0.55), (0, -0.62, 0.36)], [0.1, 0.095, 0.015]))
    b.mesh(clay(rough_=0.25, coat=0.6), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.28, -0.43, 0.64), 0.205, '#f2a51c', pupil=0.52, wide=0.86)
    cap(1.02, '#8e2b3e', '#f4cf74', 0.36, 0.24, y=0.06)
    robe('#39455c', '#b0572e', '#f7dfa0', shirt='#efe4cb', collar=False)
    beads(['#d8743a', 'gold', '#7b1f4d', 'gold'], z=-0.16, far=0.5, deep=0.5, drop=0.24, size=0.052, pendant='#f0b23a')


def pangolin():
    """It has thick skin, and drives a hard bargain."""
    skin, scale_, dark = '#dcb088', '#9b6a3a', '#3c2718'
    c = Clay(skin)
    c.add(lump((0, 0.14, 0.66), (0.46, 0.5, 0.42)), skin)
    c.add(limb([(0, 0.0, 0.62), (0, -0.44, 0.46), (0, -0.86, 0.34)], [0.4, 0.26, 0.12]), skin, 0.08)
    c.add(lump((0, 0.2, -0.05), (0.46, 0.44, 0.6)), skin, 0.18)
    c.add(both(lambda s: lump((s * 0.45, 0.02, 0.56), (0.07, 0.12, 0.13))), skin, 0.05)
    c.cut(limb([(-0.13, -0.7, 0.3), (0, -0.94, 0.26), (0.13, -0.7, 0.3)], [0.01, 0.014, 0.01]), dark, 0.02)
    c.cut(both(lambda s: lump((s * 0.24, -0.36, 0.62), 0.075)), dark, 0.03)
    c.add([lid((s * 0.235, -0.3, 0.62), 0.103, 30, s * 8) for s in (-1, 1)], skin, 0.025)
    c.add([lid((s * 0.235, -0.3, 0.62), 0.103, 36, 0, up=False) for s in (-1, 1)], skin, 0.025)
    c.worked(lambda p: 0.006 * rough(p, 12, 5))
    c.mesh(clay(), fine())
    n = Clay('#33211a')
    n.add(lump((0, -0.96, 0.36), (0.085, 0.06, 0.06)))
    n.mesh(clay(rough_=0.2, coat=0.8, wash=0.3, edge=0.1), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.235, -0.3, 0.62), 0.098, '#2a1a12', pupil=0.6, wide=0.92)
    # Its scales, each over the next one, from the nose up and over.
    one = Clay(scale_)
    line = [tuple(p) for p in smoothed([(-0.5, 0.0), (-0.52, 0.45), (-0.3, 0.86), (0, 1.04), (0.3, 0.86), (0.52, 0.45), (0.5, 0.0), (0, -0.12)], 2)]
    one.add(sheet_(line, 0.12, lambda x, z: 0.5 * x * x, round=0.05))
    one.dyed(lambda p, was, out: was * (0.62 + 0.75 * np.clip(p[:, 2], 0, 1)[:, None]) * (1 - 0.3 * (np.sin(p[:, 0] * 46) > 0.6))[:, None])
    one.worked(lambda p: 0.012 * np.sin(p[:, 0] * 46))
    o = one.mesh(clay(rough_=0.35, coat=0.45), 0.035)
    o.location = (0, 0, -9)
    places = []

    def cover(middle, r, rows, size, start, way=1):
        """Rows of them over an egg, from [start] degrees above the level in front."""
        m, r = Vector(middle), np.array(r, float)
        for i in range(rows):
            up = math.radians(start + i * 17)
            n_ = 9 + (i % 2)
            for j in range(n_):
                about = math.radians((j - (n_ - 1) / 2) * 23)
                d = np.array([math.sin(about) * 1.0, -math.cos(about) * math.cos(up), math.sin(up) * (0.55 + 0.45 * math.cos(about))])
                d /= np.linalg.norm(d)
                p = d * r
                out = d / r
                out /= np.linalg.norm(out)
                # Its tip points back over the head, and it lies on those behind it.
                back = np.array([0.25 * d[0], 1.0, 0.9])
                along_ = back - out * (back @ out)
                along_ /= np.linalg.norm(along_)
                across = np.cross(along_, -out)
                q = Matrix((across, -out, along_)).transposed().to_3x3()
                q = (q @ Matrix.Rotation(math.radians(-7), 3, 'X')).to_euler()
                places.append(((m + Vector(p * 1.0)), q, size))
    cover((0, 0.12, 0.64), (0.5, 0.56, 0.5), 8, 0.24, 36)
    laid(o, places)
    # And down its back, behind.
    behind = []
    for i in range(6):
        for j in range(-5, 6):
            a = math.radians(j * 17 + (8.5 if i % 2 else 0))
            far = 1.12 - 0.02 * i
            behind.append(((far * math.sin(a), 0.62 + 0.05 * i, 0.12 + (0.86 - i * 0.2) * math.cos(a)), (math.radians(14), a * 0.9, 0), 0.34))
    laid(o, behind)
    robe('#a33e2c', '#3d2c50', '#f0c25a', shirt='#f0e4cb')
    beads(['gold'], z=-0.2, far=0.42, deep=0.48, drop=0.24, size=0.05, pendant='#6a4a86')


def yak():
    """From where the road is highest."""
    fur, pale, dark, horn = '#4d382d', '#d9c3ab', '#241813', '#e2d4b6'
    c = Clay(fur)
    c.add(lump((0, 0.1, 0.72), (0.52, 0.5, 0.48)), fur)
    c.add(lump((0, 0.14, 0.0), (0.66, 0.5, 0.6)), fur, 0.2)
    c.add(limb([(0, -0.1, 0.68), (0, -0.42, 0.42)], [0.4, 0.32]), fur, 0.12)
    c.add(lump((0, -0.58, 0.3), (0.35, 0.26, 0.24)), pale, 0.07, 0.12)
    c.add(lump((0, -0.5, 0.1), (0.24, 0.2, 0.11)), pale, 0.06, 0.1)
    c.cut(both(lambda s: lump((s * 0.16, -0.82, 0.36), (0.07, 0.07, 0.045), (0, s * 24, 0))), dark, 0.03)
    c.cut(limb([(-0.28, -0.62, 0.19), (0, -0.84, 0.13), (0.28, -0.62, 0.19)], [0.012, 0.02, 0.012]), dark, 0.03)
    c.add(both(lambda s: leaf((s * 0.46, 0.08, 0.84), 0.42, 0.13, 0.07, (0, s * 112, 0), 0.08)), fur, 0.05)
    c.cut(both(lambda s: lump((s * 0.29, -0.42, 0.72), 0.085)), dark, 0.03)
    c.add([lid((s * 0.285, -0.34, 0.72), 0.112, 22, s * 8) for s in (-1, 1)], '#6b4f3f', 0.025)
    c.add([lid((s * 0.285, -0.34, 0.72), 0.112, 34, 0, up=False) for s in (-1, 1)], '#6b4f3f', 0.025)
    c.worked(lambda p: 0.016 * np.abs(rough(p * np.array([1, 1, 0.35]), 11, 5)) * np.clip((p[:, 1] + 0.5) / 0.15, 0, 1))
    c.mesh(clay(), fine())
    for s in (-1, 1):
        eye((s * 0.285, -0.34, 0.72), 0.107, '#8a5a2a', pupil=0.5, wide=0.88)
        h = Clay(horn)
        h.add(limb([(s * 0.34, 0.06, 1.0), (s * 0.76, 0.02, 1.02), (s * 1.0, -0.04, 1.26), (s * 0.9, -0.08, 1.56)], [0.14, 0.125, 0.085, 0.02]), horn)
        h.dye(lump((s * 0.92, -0.08, 1.6), (0.3, 0.3, 0.22)), dark, 0.2, 0.9)
        h.worked(lambda p: 0.004 * np.sin(p[:, 0] * 70))
        h.mesh(clay(rough_=0.3, coat=0.5), fine())
        ring(0.135, 0.024, (s * 0.6, 0.03, 0.995), gold(), (0, 84, 0))
    # Hair that falls over its eyes and down both sides.
    r = random.Random(3)
    tones = [mat(f'hair{i}', lambda i=i: paint(('#3a2820', '#5b4335', '#6f5443')[i], rough=0.6, coat=0.05)) for i in range(3)]
    lines = [[], [], []]
    for _ in range(420):
        a = r.gauss(0, 0.5)
        if abs(a) > 1.25:
            continue
        x, z = 0.1 * a, 1.2 + r.uniform(-0.03, 0.06)
        far = r.uniform(0.7, 1.0)
        out = 0.44 * math.sin(a)
        y = -0.42 * math.cos(a)
        end = 0.9 - 0.12 * far + 0.1 * (abs(a) < 0.35)
        lines[r.randrange(3)].append([(x, 0.0 + r.uniform(-0.06, 0.06), z), (out * 0.7, y * 0.78 - 0.02, 1.13 + r.uniform(-0.02, 0.03)), (out * 1.05, y - 0.06, 0.98), (out * 1.12, y - 0.09 - 0.02 * far, end)])
    for _ in range(520):
        s = r.choice((-1, 1))
        x, y, z = s * r.uniform(0.42, 0.56), r.uniform(-0.2, 0.2), r.uniform(0.2, 0.62)
        far = r.uniform(0.5, 0.95)
        lines[r.randrange(3)].append([(x, y, z), (x + s * 0.12, y - 0.08, z - 0.32 * far), (x + s * r.uniform(0.04, 0.16), y - 0.12, z - 0.8 * far)])
    for m, some in zip(tones, lines):
        strands(some, m, 0.015)
    ring(0.11, 0.024, (0, -0.86, 0.24), gold(), (78, 0, 0))
    robe('#b5652c', '#4a2a55', '#f4cf74', shirt='#efe2c8', wide=1.04)
    beads(['#c8452e', '#c8452e', '#3b8f9a', 'gold'], z=-0.34, far=0.5, deep=0.54, drop=0.22, size=0.06)


def hoopoe():
    """He was there before you, and he will tell you so."""
    sand, dark, pale = '#d98f52', '#231c1e', '#f6ecd8'
    before = set(bpy.data.objects)
    c = Clay(sand)
    c.add(lump((0, 0.06, 0.66), (0.42, 0.46, 0.4)), sand)
    c.add(limb([(0, 0.2, -0.6), (0, 0.16, 0.0), (0, 0.08, 0.6)], [0.5, 0.36, 0.34]), sand, 0.12)
    c.cut(both(lambda s: lump((s * 0.33, -0.22, 0.74), 0.07)), dark, 0.03)
    c.add([lid((s * 0.31, -0.18, 0.74), 0.108, 24, s * -16) for s in (-1, 1)], sand, 0.02)
    c.add([lid((s * 0.31, -0.18, 0.74), 0.108, 40, 0, up=False) for s in (-1, 1)], sand, 0.02)
    c.dyed(lambda p, was, out: was * (0.86 + 0.2 * np.sin(p[:, 2] * 40 + 1.3 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 11)))[:, None])
    c.worked(lambda p: 0.009 * np.sin(p[:, 2] * 40 + 1.3 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 11)))
    c.mesh(clay(), fine())
    b = Clay(dark)
    b.add(limb([(0, -0.3, 0.68), (0, -0.66, 0.64), (0, -1.02, 0.5), (0, -1.28, 0.3)], [0.125, 0.08, 0.05, 0.015]), dark)
    b.dye(lump((0, -0.3, 0.68), (0.2, 0.32, 0.2)), '#b08a6a', 0.2)
    b.mesh(clay(rough_=0.25, coat=0.6), fine(0.8))
    for s in (-1, 1):
        eye((s * 0.31, -0.18, 0.74), 0.104, '#3a2418', pupil=0.6, wide=0.9)
    # His crown, which he only puts up when it pays.
    one = Clay(sand)
    line = [tuple(p) for p in smoothed([(-0.045, 0), (-0.1, 0.35), (-0.125, 0.62), (-0.07, 0.84), (0, 0.92), (0.07, 0.84), (0.125, 0.62), (0.1, 0.35), (0.045, 0)], 2)]
    one.add(sheet_(line, 0.05, lambda x, z: 0.8 * x * x, round=0.02))
    one.cut(bar((0, -0.05, 0), (0, -0.05, 0.86), 0.022), '#a8602c', 0.02)

    def tips(p, was, out):
        z = p[:, 2] + 1.2 * p[:, 0] ** 2
        was = was + (lin(pale) - was) * (np.clip((z - 0.6) / 0.02, 0, 1) * np.clip((0.7 - z) / 0.02, 0, 1))[:, None]
        return was + (lin(dark) - was) * np.clip((z - 0.7) / 0.02, 0, 1)[:, None]
    one.dyed(tips)
    o = one.mesh(clay(), fine())
    o.location = (0, 0, -9)
    laid(o, [((0.012 * (-1) ** i, -0.3 + 0.075 * i, 0.93 + 0.08 * math.sin(math.pi * i / 7)), (Euler((math.radians(46 - 15.5 * i), 0, 0)).to_matrix() @ Euler((0, 0, math.radians(90))).to_matrix()).to_euler(), 0.94 - 0.018 * (i - 3) ** 2) for i in range(8)])
    group([o for o in bpy.data.objects if o not in before], (0.08, 0, 0), (0, 0, -52))
    robe('#34505a', '#c2452f', '#f4cf74', shirt='#efe2c8')
    shawl('#e4b04a', '#8e2b3e', z=-0.2, wide=0.5, deep=0.46)


def chameleon():
    """He looks at your goods with one eye, and at your purse with the other."""
    skin, belt, pale, dark = '#7fa83a', '#d9772c', '#e9e2a4', '#2f3b1c'
    before = set(bpy.data.objects)
    c = Clay(skin)
    c.add(lump((0, 0.1, 0.58), (0.44, 0.56, 0.36)), skin)
    c.add(limb([(0, 0.0, 0.52), (0, -0.5, 0.46), (0, -0.82, 0.42)], [0.36, 0.26, 0.13]), skin, 0.1)
    c.add(limb([(0, 0.26, -0.6), (0, 0.22, 0.0), (0, 0.14, 0.5)], [0.44, 0.34, 0.34]), skin, 0.14)
    c.add(limb([(0, 0.0, 0.26), (0, -0.44, 0.24), (0, -0.72, 0.3)], [0.32, 0.22, 0.1]), pale, 0.07, 0.05)
    # A helmet of its own, with a ridge along it.
    c.add(limb([(0, -0.5, 0.66), (0, -0.05, 0.96), (0, 0.4, 1.36)], [0.1, 0.2, 0.07]), skin, 0.16)
    c.add(both(lambda s: limb([(s * 0.16, -0.66, 0.58), (s * 0.34, -0.3, 0.84), (s * 0.3, 0.1, 0.96), (s * 0.05, 0.4, 1.32)], [0.045, 0.06, 0.06, 0.04])), belt, 0.05, 0.03)
    for i in range(9):
        y = -0.42 + 0.1 * i
        c.add(spike((0, y, 0.84 + 0.64 * (y + 0.4)), (0, y + 0.03, 0.97 + 0.72 * (y + 0.4)), 0.05), belt, 0.03, 0.03)
    c.cut([limb([(s * 0.4, 0.02, 0.5), (s * 0.35, -0.34, 0.33), (s * 0.2, -0.72, 0.35), (0, -0.96, 0.38)], [0.012, 0.024, 0.024, 0.02]) for s in (-1, 1)], dark, 0.03)
    c.cut(both(lambda s: lump((s * 0.08, -0.9, 0.51), 0.022)), dark, 0.02)
    # Eyes like turrets, each with a mind of its own.
    looks = {-1: np.array([-0.62, -0.7, 0.42]), 1: np.array([0.72, -0.72, -0.36])}
    for s in (-1, 1):
        at, way = np.array([s * 0.38, -0.24, 0.66]), looks[s] / np.linalg.norm(looks[s])
        c.add(lump(at, 0.235), skin, 0.04)
        c.add(bar(at + way * 0.1, at + way * 0.25, 0.185, 0.115), skin, 0.05)
        c.cut(lump(at + way * 0.325, 0.088), dark, 0.02)
    r = random.Random(6)
    for _ in range(30):
        s, a, b = r.choice((-1, 1)), r.uniform(0.2, 2.2), r.uniform(-0.9, 0.9)
        c.dye(lump((s * 0.46 * math.sin(a), 0.1 - 0.56 * math.cos(a), 0.56 + 0.4 * math.sin(b)), r.uniform(0.03, 0.055)), pale, 0.03, 0.8)

    def bands(p, was, out):
        k = np.clip((np.sin(p[:, 2] * 19 + np.abs(p[:, 0]) * 4) - 0.35) / 0.25, 0, 1) * np.clip((0.1 - p[:, 2]) / 0.06, 0, 1) * 0.9
        for s in (-1, 1):
            d = p - np.array([s * 0.38, -0.24, 0.66])
            f = np.linalg.norm(d, axis=1)
            u = d @ looks[s] / np.linalg.norm(looks[s]) / np.maximum(f, 1e-6)
            k = np.maximum(k, np.clip((np.sin(np.arccos(np.clip(u, -1, 1)) * 17) - 0.35) / 0.25, 0, 1) * (f < 0.33) * 0.85)
        return was + (lin(belt) - was) * k[:, None]
    c.dyed(bands)
    c.worked(lambda p: 0.008 * np.clip(rough(p, 26, 5, 1), -0.2, 1))
    c.mesh(clay(rough_=0.38, coat=0.35), fine())
    for s in (-1, 1):
        at, way = np.array([s * 0.38, -0.24, 0.66]), looks[s] / np.linalg.norm(looks[s])
        ball(0.082, tuple(at + way * 0.27), mat('dark eye', lambda: paint('#0c0b0d', rough=0.05, coat=1)))
        ring(0.08, 0.014, tuple(at + way * 0.287), gold(), tuple(math.degrees(v) for v in Vector(way).to_track_quat('Z', 'Y').to_euler()))
    group([o for o in bpy.data.objects if o not in before], (0.06, 0, 0), (0, 0, -40))
    # He keeps his tail rolled up behind him.
    t = Clay(skin)
    turns = np.linspace(0, 1, 26)
    t.add(limb([(0.62, 0.5, -1.0), (1.12, 0.46, -0.66), (1.32, 0.42, -0.2)] + [(0.86 + (0.44 - 0.36 * q) * math.cos(q * 11.6), 0.42, 0.3 + (0.44 - 0.36 * q) * math.sin(q * 11.6)) for q in turns], [0.17, 0.155, 0.145] + [0.135 - 0.09 * q for q in turns]), skin, 0.01)

    def rings(p, was, out):
        a = np.arctan2(p[:, 2] - 0.3, p[:, 0] - 0.86)
        k = np.where(p[:, 2] < 0.1, np.sin(p[:, 2] * 24), np.sin(a * 11))
        return was + (lin(belt) - was) * (0.85 * np.clip((k - 0.3) / 0.25, 0, 1))[:, None]
    t.dyed(rings)
    t.mesh(clay(rough_=0.38, coat=0.35), fine())
    robe('#5b3a76', '#dca040', '#5b3a76', shirt='#f3e8d2')
    beads(['#f3e6cc', '#e2703a'], z=-0.24, far=0.46, deep=0.5, drop=0.2, size=0.05)


MERCHANTS = {'camel': camel, 'fennec': fennec, 'elephant': elephant, 'tiger': tiger, 'peacock': peacock, 'redpanda': redpanda,
             'goat': goat, 'owl': owl, 'pangolin': pangolin, 'yak': yak, 'hoopoe': hoopoe, 'chameleon': chameleon}
