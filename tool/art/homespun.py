"""Makes the pictures of Homespun, from the models in this folder.

    pip install bpy numpy pillow fonttools
    python tool/art/homespun.py [--draft] <what> [<which> ...]

It works as `make.py` does, which has the pictures of the other looks. The
avatars and the patrons are made out of the toys, and the cards out of the
scenes and the felts, so those are to be made first.
"""
import math
import sys

import bpy
import numpy as np
from PIL import Image

import buttons as sewn
import cloth
import crafts
import finish
import grounds
import knits
import quilt
import toys as models
import word
from bench import Bench
from cloth import felt
from kit import *
from leds import KINDS

bench = Bench('homespun', raw='homespun')
makes, raw, out = bench.makes, bench.raw, bench.out


def begin(samples, size):
    bench.begin(samples, size)
    cloth.forget()


def settled(a, corner=0.03):
    """Without the trace of a shade that lies over the whole of what a shadow
    was caught on, however far away from anything. It is seen by itself in one
    of the corners at least."""
    h, w = a.shape[:2]
    n = max(2, round(min(h, w) * corner))
    base = min(float(np.median(a[y, x, 3])) for y in (slice(0, n), slice(-n, None)) for x in (slice(0, n), slice(-n, None)))
    out_ = a.copy()
    clear = np.clip((a[..., 3] - base * 1.15) / (1 - base * 1.15), 0, 1)
    # What is solid stays as it is.
    keep = grounds.smooth(0.55, 0.95, a[..., 3])
    out_[..., 3] = clear * (1 - keep) + a[..., 3] * keep
    out_[..., :3] *= (out_[..., 3] / np.maximum(a[..., 3], 1e-4))[..., None]
    return out_


# ---- the tokens

@makes
def tokens(kind):
    begin(96, (576, 576))
    sewn.by_day()
    sewn.round_(kind)
    if kind == 'wild':
        g = sewn.wool()
        g.scale, g.location = (0.86,) * 3, (-0.03, 0.03, 0.4)
    else:
        g = sewn.button(kind)
        g.scale, g.location = (0.66,) * 3, (0, 0, 0.05)
    # The token fills the picture from edge to edge.
    camera((0, 0, 8), ortho=2.0)
    shoot(raw(f'token-{kind}'))
    finish.save(finish.load(raw(f'token-{kind}')), out(f'token-{kind}'), 288, 90)


tokens.names = [*KINDS, 'wild']

# How much of the picture of a button the button itself takes up. What is round
# it is left to its shadow.
SEWN = 0.84


@makes
def buttons(kind):
    """A button by itself, as a card shows what it gives."""
    begin(96, (576, 576))
    sewn.by_day()
    g = sewn.button(kind)
    g.scale = (SEWN,) * 3
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
    camera((0, 0, 8), ortho=2.0)
    shoot(raw(f'button-{kind}'))
    finish.save(finish.faded(settled(finish.load(raw(f'button-{kind}'))), 0.05), out(f'button-{kind}'), 224, 90)


buttons.names = KINDS


# ---- the toys

@makes
def toys(name):
    begin(40, (800, 800))
    models.in_daylight()
    getattr(models, name)()
    shoot(raw(f'toy-{name}'))


toys.names = [t.__name__ for t in models.TOYS]

# The cotton behind each: its own colour, what is printed on it, and with what.
# None of them is a colour of the game.
COTTONS = {
    'bear': ('#a9c4b4', '#c3d8ca', 'checks'), 'elephant': ('#e9c9a0', '#f5dfc0', 'dots'), 'bunny': ('#9db28a', '#b7c8a4', 'flowers'),
    'monster': ('#e6d79a', '#f3e9bd', 'stripes'), 'fox': ('#8fb3b8', '#abc9cc', 'dots'), 'frog': ('#e3b9b0', '#f0d0c8', 'checks'),
    'sheep': ('#b9a5c4', '#cebfd8', 'flowers'), 'sock': ('#7f9f9c', '#9ab6b2', 'stripes'), 'pig': ('#c9cfa6', '#dbe0c0', 'dots'),
    'lion': ('#9aa9c0', '#b4c0d3', 'checks'), 'cat': ('#c99a80', '#dab49e', 'stripes'), 'dino': ('#d9a9b0', '#e8c4c9', 'flowers'),
}


def cotton(name, w, h, apart=0.125, seed=0):
    """A piece of printed cotton."""
    ground, second, pattern = COTTONS[name]
    x, y = grounds.field(w, h)
    c, s = math.cos(0.12), math.sin(0.12)
    u, v = (x * c - y * s) / apart, (x * s + y * c) / apart
    near = lambda t: np.abs(t - np.floor(t) - 0.5)
    soft = 0.6 / (w * apart)
    if pattern == 'checks':
        much = 0.5 * (grounds.smooth(0.25 + soft, 0.25 - soft, near(u)) + grounds.smooth(0.25 + soft, 0.25 - soft, near(v)))
    elif pattern == 'stripes':
        much = grounds.smooth(0.24 + soft, 0.24 - soft, near(u + v))
    else:
        row = np.floor(v)
        du, dv = u + (row % 2) / 2, v
        du, dv = du - np.floor(du) - 0.5, dv - np.floor(dv) - 0.5
        far, turn = np.hypot(du, dv), np.arctan2(dv, du)
        if pattern == 'dots':
            much = grounds.smooth(0.21 + soft, 0.21 - soft, far)
        else:
            # Five petals round a middle.
            much = grounds.smooth(soft, -soft, far - 0.2 - 0.09 * np.cos(5 * turn + row)) * grounds.smooth(0.07 - soft, 0.07 + soft, far)
    a = grounds.mix(grounds.hexed(ground)[None, None], grounds.hexed(second)[None, None], much)
    # It is woven, and lies a little uneven.
    r = np.random.default_rng(seed + 5)
    threads = (r.random((1, w)) - 0.5) + (r.random((h, 1)) - 0.5)
    folds = grounds.blurred(r.random((h, w)) > 0.5, w / 7) - 0.5
    return np.clip(a * (1 + 0.045 * threads + 1.6 * folds)[..., None], 0, 1).astype(np.float32)


def shaded(a, toy, at=(0.02, 0.035), much=0.5, soft=0.028):
    """The shadow that a toy throws on what is behind it."""
    w = a.shape[1]
    dark = grounds.blurred(toy[..., 3], w * soft)
    across, down = round(at[0] * w), round(at[1] * w)
    fallen = np.zeros_like(dark)
    fallen[down:, across:] = dark[:-down, :-across]
    return a * (1 - much * fallen)[..., None]


@makes
def avatars(name):
    """A toy before its cotton, as a player has it. It is shown in a circle."""
    a = finish.load(raw(f'toy-{name}'))
    edge = round(a.shape[0] * (1 - models.ACROSS / models.FRAME) / 2)
    a = a[edge:-edge, edge:-edge]
    size = a.shape[0]
    picture = grounds.over(shaded(cotton(name, size, size, seed=toys.names.index(name)), a), a)
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'avatar-{name}'), 320, 88)


avatars.names = toys.names

# Who comes to visit, by the number the patron has in assets/data.
VISITORS = {1: 'lion', 2: 'elephant', 3: 'cat', 4: 'monster', 5: 'fox', 6: 'sheep', 7: 'frog', 8: 'sock', 9: 'dino', 10: 'pig'}


@makes
def frames(name):
    """What is round a visitor: felt, sewn on all the way round. It is made
    once for all of them, and the hoop that an avatar is in as well."""
    if name == 'tile':
        begin(64, (800, 800))
        quilt.lit(0.1)
        rim = _rounded(2.0, 2.0, 0.24)
        slab(rim, 0.1, mat=felt('#f7ecd6'), round=0.03, holes=[_rounded(1.78, 1.78, 0.15)[::-1]])
        brown = cloth.thread('#b98a5a')
        cloth.running(_rounded(1.89, 1.89, 0.19), brown, z=0.1, long=0.085, gap=0.06, thick=0.014)
        # What it is worth is written on a round of the same felt.
        (x, y), r = FIGURE, 0.39
        around = lambda r: [(x + r * math.cos(math.tau * i / 96), y + r * math.sin(math.tau * i / 96)) for i in range(96)]
        slab(around(r), 0.05, at=(0, 0, 0.1), mat=felt('#f7ecd6'), round=0.02)
        cloth.running(around(r - 0.055), brown, z=0.15, long=0.085, gap=0.06, thick=0.014)
        bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
        bpy.context.object.is_shadow_catcher = True
        camera((0, 0, 8), ortho=2.0)
        shoot(raw('frame-tile'))
        return
    begin(96, (640, 640))
    sewn.by_day()
    hoop(wound=name == 'marked')
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
    camera((0, 0, 8), ortho=2 * HOOP)
    shoot(raw(f'frame-{name}'))
    a = settled(finish.load(raw(f'frame-{name}')))
    finish.save(finish.faded(a, 0.03), out(f'hoop-{name}'), 400, 90)


frames.names = ['tile', 'plain', 'marked']


# The middle of the figure on a tile, which is two units wide.
FIGURE = (0.536, -0.484)


def _rounded(w, h, r, steps=10):
    line = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(steps + 1):
            a = math.radians(a0 + i * 90 / steps)
            line.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return line


# The hoop is one unit from its middle to the outside of the wood. The picture
# of it goes on this far, for its screw and its shadow.
HOOP = 1.16

# Where the screw is, counted from the right.
SCREW = 48


def hoop(wound=False):
    """What cloth is held in to be embroidered: two rings of wood, one in the
    other, with a screw. That is at the upper right, where a disc leaves room
    in the square round it."""
    wood = paint('#d9ab6c', rough=0.45, coat=0.35, bump=(7, 0.04))
    pale = paint('#e9c48e', rough=0.45, coat=0.35, bump=(7, 0.04))
    around = lambda r: [(r * math.cos(math.tau * i / 128), r * math.sin(math.tau * i / 128)) for i in range(128)]
    slab(around(1.0), 0.12, mat=wood, round=0.03, holes=[around(0.945)[::-1]])
    slab(around(0.94), 0.15, mat=pale, round=0.022, holes=[around(0.885)[::-1]])
    brass = metal('#d8a640', 0.25)
    screw = [box((0.045, 0.1, 0.14), at=(side * 0.045, 1.03, 0.09), mat=brass, round=0.012) for side in (-1, 1)]
    screw.append(rod(0.022, 0.26, at=(0.02, 1.045, 0.1), mat=brass, turn=(0, 90, 0)))
    screw.append(ball(0.045, at=(0.155, 1.045, 0.1), mat=brass, scale=(0.7, 1, 1)))
    group(screw, turn=(0, 0, SCREW - 90))
    if not wound:
        return
    # The one whose turn it is has wool wound round theirs.
    for i in range(76):
        a = math.tau * (i + 0.5) / 76
        if abs(math.degrees(a) - SCREW) < 7:
            continue
        lean = 0.028
        inner, outer = 0.862, 1.022
        line = []
        for r, z, k in ((inner, 0.02, 0), (inner - 0.01, 0.12, 0.15), (0.9, 0.185, 0.35), (0.975, 0.175, 0.65), (outer + 0.012, 0.1, 0.85), (outer, 0.02, 1)):
            q = a + lean * (k - 0.5) * 2
            line.append((r * math.cos(q), r * math.sin(q), z))
        tube(line, 0.034, cloth.yarn(('#ec5f9c', '#f27fb1', '#e2508f')[i % 3]))


@makes
def patrons(number):
    """A visitor, on a square of cotton in its frame. What it asks for goes up
    the left side and what it is worth is at the lower right, so it looks out
    over that."""
    name, size = VISITORS[int(number)], 400
    a = finish.load(raw(f'toy-{name}'))
    across = round(size * 1.02 * models.FRAME / models.ACROSS)
    # Where the middle of its face goes, and where that is in the picture.
    face, there = (0.625, 0.345), (0.5, 0.5 - 0.17 / models.FRAME)
    at = tuple(round(size * f - across * t) for f, t in zip(face, there))
    toy = grounds.placed(a, (size, size), across, at)
    picture = grounds.over(shaded(cotton(name, size, size, apart=0.15, seed=int(number) + 20), toy), toy)
    frame = finish.load(raw('frame-tile'))
    picture = grounds.over(picture, grounds.placed(frame, (size, size), size, (0, 0)))
    # Beyond the frame there is only more of it: the corners are cut off there.
    x, y = (np.maximum(np.abs(v - 0.5) - 0.38, 0) for v in grounds.field(size, size))
    beyond = grounds.smooth(0.113, 0.119, np.hypot(x, y))
    picture = grounds.mix(picture, grounds.hexed('#e9dcc0')[None, None], beyond)
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'patron-{number}'), None, 86)


patrons.names = [str(n) for n in VISITORS]


# ---- the cards

# A card is this much higher than it is wide.
HIGH = 1.39


@makes
def felts(kind):
    """What a card is of, with a thread round its edge."""
    begin(64, (720, round(720 * HIGH)))
    quilt.lit(0.0)
    t = crafts.Shades(kind)
    slab([(-1.3, -1.7), (1.3, -1.7), (1.3, 1.7), (-1.3, 1.7)], 0.05, at=(0, 0, -0.05), mat=felt(t.ground), round=0.01)
    cloth.running(_rounded(1.87, 2 * HIGH - 0.13, 0.15), cloth.thread(t.cotton), z=0.0, long=0.1, gap=0.075, thick=0.0155)
    camera((0, 0, 8), ortho=2 * HIGH)
    shoot(raw(f'felt-{kind}'))


felts.names = KINDS


@makes
def scenes(name):
    """One picture in one colour, as teddy-blue."""
    scene, kind = name.split('-')
    begin(36, (512, 512))
    crafts.stage()
    getattr(crafts, scene)(crafts.Shades(kind))
    shoot(raw(f'scene-{name}'))


scenes.names = [f'{s.__name__}-{kind}' for tier in crafts.TIERS for s in tier for kind in KINDS]


# Where there is room for a picture on a card, as shares of how wide that is:
# mostly beside the cost, under the strip and inside the stitches.
ROOM = (0.28, 0.42, 0.95, 1.33)


def reach(a):
    """How far what is solid in a picture goes, as shares of how wide that is:
    its left, its top, its right and its foot."""
    solid = a[..., 3] > 0.93
    across, down = (np.flatnonzero(solid.sum(axis) > 2) / a.shape[1] for axis in (0, 1))
    return across[0], down[0], across[-1], down[-1]


@makes
def cards(name):
    """A picture on the felt of its card, as large as there is room for all of
    it."""
    kind = name.split('-')[1]
    w, h = 360, round(360 * HIGH)
    felt_ = finish.load(raw(f'felt-{kind}'))
    felt_ = np.dstack([np.asarray(Image.fromarray(felt_[..., i]).resize((w, h), Image.LANCZOS)) for i in range(3)])
    a = settled(finish.load(raw(f'scene-{name}')))
    left, top, right, foot = reach(a)
    size = min(1.0, (ROOM[2] - ROOM[0]) / (right - left), (ROOM[3] - ROOM[1]) / (foot - top))
    at = [round(w * ((near + far) / 2 - size * (a_ + b_) / 2)) for near, far, a_, b_ in ((ROOM[0], ROOM[2], left, right), (ROOM[1], ROOM[3], top, foot))]
    picture = grounds.over(felt_, grounds.placed(finish.faded(a, 0.06), (w, h), round(size * w), at))
    # Held back, so that what the card costs and gives comes first.
    picture = grounds.mix(felt_, picture, 0.88)
    finish.save(np.dstack([picture, np.ones((h, w))]), out(f'card-{name}'), None, 84)


cards.names = scenes.names


@makes
def backs(tier):
    begin(80, (720, round(720 * HIGH)))
    knits.stage()
    knits.back(int(tier))
    shoot(raw(f'back-{tier}'))
    a = finish.load(raw(f'back-{tier}'))
    a[..., 3] = 1
    finish.save(a, out(f'back-{tier}'), (360, round(360 * HIGH)), 86)


backs.names = ['1', '2', '3']


# ---- the name of the game

@makes
def title(name):
    begin(96, (1800, 700))
    word.stage(word.word())
    shoot(raw('title'))
    a = settled(finish.load(raw('title')))
    finish.save(finish.faded(a, 0.06), out('title'), (900, 350), 90)


title.names = ['title']


# ---- what is behind the table

@makes
def land(name):
    if name == 'hills':
        w = 2000
        begin(28, (w, round(w * quilt.HIGH / quilt.WIDE)))
        quilt.country()
        quilt.stage()
        shoot(raw('hills'))
        a = settled(finish.load(raw('hills')))
        h, w = a.shape[:2]
        # The shade on the sky gives out towards the top, where this ends. What
        # is solid goes on.
        solid = grounds.smooth(0.55, 0.95, a[..., 3])
        a = a * (solid + (1 - solid) * grounds.smooth(0.0, 0.14, grounds.field(w, h)[1]))[..., None]
        finish.save(a, out('hills'), None, 88)
        return
    # The clouds are soft, and are taken smaller than what they are in.
    size = 800 if bench.draft else 1600
    begin(20, (1200, 1200))
    quilt.clouds()
    shoot(raw('clouds'))
    a = settled(finish.load(raw('clouds')), 0.01)
    picture = grounds.over(quilt.sky(size), grounds.placed(a, (size, size), size, (0, 0)))
    finish.save(np.dstack([picture, np.ones((size, size))]), out('sky'), None, 86)


land.names = ['hills', 'sky']


@makes
def weaves(name):
    """The threads that a cloth is woven of: only their light and shade, to be
    laid over any colour. Each goes on for ever, the right edge into the left
    and the foot into the top."""
    size, count = {'linen': (384, 48), 'cotton': (128, 32), 'twill': (128, 24)}[name]
    k = 4
    r = np.random.default_rng({'linen': 7, 'cotton': 8, 'twill': 9}[name])
    x, y = np.meshgrid((np.arange(size * k) + 0.5) / (size * k) * count, (np.arange(size * k) + 0.5) / (size * k) * count)
    i, j = np.floor(x).astype(int) % count, np.floor(y).astype(int) % count
    u, v = x - np.floor(x) - 0.5, y - np.floor(y) - 0.5
    # Which of the two threads is on top where they cross.
    over = (i + j) % 2 == 0 if name != 'twill' else (i + j) % 3 != 0
    uneven = {'linen': 0.2, 'cotton': 0.12, 'twill': 0.16}[name]
    down, along = r.normal(0, uneven, count), r.normal(0, uneven, count)
    up_ = np.sqrt(np.clip(1 - (u * 1.9) ** 2, 0, 1)) * (0.72 + 0.28 * np.cos(v * math.pi)) + down[i] * 0.5
    across_ = np.sqrt(np.clip(1 - (v * 1.9) ** 2, 0, 1)) * (0.72 + 0.28 * np.cos(u * math.pi)) + along[j] * 0.5
    high = np.where(over, up_, across_)
    if name == 'twill':
        high = np.where(over, high, high - 0.35)
    shade = high - high.mean()
    white, black = np.clip(shade, 0, 1) * 0.42, np.clip(-shade, 0, 1) * 0.34
    clear = np.maximum(white, black)
    a = np.dstack([white, white, white, clear]).astype(np.float32)
    finish.save(a, out(name), (size, size), 92)


weaves.names = ['linen', 'cotton', 'twill']


if __name__ == '__main__':
    bench.make(bench.told(sys.argv[1:]))
