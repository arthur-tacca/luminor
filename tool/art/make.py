"""Makes the pictures of Starlight and of Ultraviolet, from the models in this
folder.

    pip install bpy numpy pillow
    python tool/art/make.py [--draft] [--look ultraviolet] <what> [<which> ...]

<what> is one of the functions below that are marked with @makes, and <which>
picks some of what it makes by name. A picture is first taken as it is
(`build/art`, which is not kept), then finished and put into the folder of the
look in `assets/looks`, which is Starlight if none is named. With --draft it is
taken small and fast, and stays in `build/art/draft-out`.

The avatars and the patrons are made out of the robots, and the cards out of
the scenes, so those are to be made first.
"""
import os
import sys

import numpy as np

import backs as panels
import finish
import grounds
import leds
import robots as models
import scenes as pictures
import sign as board
import space as beyond
from bench import ROOT, Bench
from kit import *

bench = Bench('starlight')
makes, raw, out, begin = bench.makes, bench.raw, bench.out, bench.begin


def shown(kind):
    """The colour that a resource has in this look."""
    return 'purple' if bench.look == 'ultraviolet' and kind == 'black' else kind


def take(name, kind):
    """Takes a picture, and another of where the light in it is. If it is a
    black one, that has its frame as well."""
    shoot(raw(name))
    if kind == 'black':
        shoot_only(raw(f'{name}-dark'), {DARK: '#ff0000', FRAME: '#00ff00'})
    else:
        shoot_only(raw(f'{name}-lamp'), {LAMP: '#ffffff'})


# The light that each of them throws on what is round it: what is seen of it
# close by, further out and a long way off.
CAST = {
    'white': ('#ffffff', '#c3d0ff', '#f4f6ff'), 'blue': ('#5aa6ff', '#1250ff', '#2f7cff'), 'green': ('#3cf07a', '#02a83c', '#18e040'),
    'red': ('#ff4c3e', '#f0101f', '#ff3414'), 'purple': ('#b66aff', '#7a20ff', '#9440ff'), 'wild': ('#ffc04a', '#ff8a00', '#ffa000'),
}

# The faces of the lamps are not bright enough beside it as they were taken.
FACES = {'white': 1.4, 'blue': 1.15, 'green': 2.0, 'red': 1.3, 'purple': 1.55, 'wild': 1.15}


# How much of that is seen on the cards, where what they cost comes first: from
# 0, which is only the light of the pictures as they were taken, to 1. On the
# tokens there is all of it, or as little as on the cards when their lights are
# only halfway up (_calm in lib/ui/looks/starlight.dart).
ON_CARDS = 0.3


def where(name):
    """Where the light is in the picture that was taken."""
    return finish.load(raw(f'{name}-lamp'))[..., 0].astype(np.float64)


def shine(a, lamp, kind, *amounts, part=1, back=1, **how):
    """The picture [a] with the light of its [lamp] on it: how much of it there
    is close by, further out and, if any is to go so far, a long way off. There
    can be only a [part] of what it throws about, and its own face is then
    nearly as it was taken."""
    return finish.shine(a, lamp, [grounds.hexed(c) for c in CAST[kind]], [much * part for much in amounts],
                        gain=1 + (FACES[kind] - 1) * part, back=back * part, **how)


def glare(a, lamp, kind):
    """The same with the light at its brightest, when it burns white. The white
    one is that before, so it has to be seen from what is beside it."""
    return finish.glare(a, lamp, grounds.hexed(CAST[kind][0]), veil=1.6 if kind == 'white' else 1)


def gloom(name, within=False, **darkness):
    """The picture that was taken of a black light, with the dark that it
    throws about."""
    seen = finish.load(raw(f'{name}-dark'))
    return finish.gloom(finish.load(raw(name)), seen[..., 0], seen[..., 1], within=within, **darkness)


# How a black light is at its brightest, which is its darkest.
DARKEST = dict(amount=7.0, deep=0.9)


# ---- the tokens

RIM = {'white': '#ffffff', 'blue': '#1c4fd0', 'green': '#128a3a', 'red': '#c8202a', 'black': '#14161e', 'purple': '#661cb8', 'wild': '#f7b733'}
SHINE = {'white': '#7f8cb4', 'blue': '#9fd2ff', 'green': '#a6ffb0', 'red': '#ffb0a0', 'black': '#aeb8d8', 'purple': '#dcb4ff', 'wild': '#fff0b0'}


def over_plate():
    world('#6677aa', '#10131f', 0.55)
    area((-3, 4, 6), (0, 0, 0), 3, 260)
    area((4, -2, 4), (0, 0, 0), 3, 40, '#8fa0ff')
    area((-1.5, 2.5, 3.0), (0, 0, 0), 0.8, 25)


# How wide the picture of what a light throws about is, beside the token that
# the light is in (_glowWidth in lib/ui/looks/starlight.dart).
GLOW = 2.2

# How much of it there is, close by, further out and a long way off. How fast that
# last part of it falls off beyond the rim, and how much of it is on the token.
THROWN = {'': (2.7, 1.3, 6), 'white': (1.7, 0.7, 11), 'purple': (3.4, 2.2, 5), 'wild': (1.9, 1.3, 5.5)}
FALL, ON_TOKEN = 1.7, 0.5

# How much of any other light there is on the rim, for it to be seen there.
RIMS = {'': 0.62, 'white': 0.95}


@makes
def tokens(kind):
    begin(160, (576, 576))
    over_plate()
    own = shown(kind)
    leds.plate(own, RIM[own], SHINE[own])
    if kind == 'wild':
        g = leds.bulb()
        g.scale, g.location = (0.82,) * 3, (0, 0, 0.03)
    else:
        g = leds.led(own)
        g.scale, g.location = (0.64,) * 3, (0, 0, 0.06)
    # The token fills the picture from edge to edge.
    camera((0, 0, 5), ortho=2.0)
    name = f'token-{own}'
    take(name, own)
    if own == 'black':
        a = gloom(name, within=True, **DARKEST)
        calm = gloom(name, within=True, amount=5.0 * ON_CARDS)
    else:
        a = finish.bloom(finish.load(raw(name)), {'white': 0.32, 'wild': 0.6}.get(own, 0.7), 0.62, within=True)
        lamp = where(name)
        if own == 'wild':
            # The rest of it is bright enough to be seen in that picture too.
            lamp = np.where(lamp > 0.5, lamp, 0)
        # It falls on the plate that the light is set in, on the rim and on what
        # is beyond, less and less from the light on. So the picture of it by
        # itself is wider than the token.
        beyond = round(a.shape[0] * (GLOW - 1) / 2)
        a, lamp = np.pad(a, ((beyond, beyond), (beyond, beyond), (0, 0))), np.pad(lamp, beyond)
        x, y = grounds.field(*lamp.shape[::-1])
        away = np.hypot(x - 0.5, y - 0.5) * GLOW
        plate = grounds.smooth(0.395, 0.37, away)
        left = RIMS.get(own, RIMS['']) * (1 - plate) + {'wild': 0.5}.get(own, 0.24) * plate
        near, far, off = THROWN.get(own, THROWN[''])
        glow = shine(np.zeros_like(a), lamp, own, near, far, off)
        # From the rim on it falls off at once, and then ever more slowly, to
        # nothing where its picture ends.
        glow = glow * (np.clip((GLOW / 2 - away) / (GLOW / 2 - 0.5), 0, 1) ** FALL)[..., None]
        finish.save(glow, out(f'glow-{kind}'), 320, 90)
        calm, a = (
            shine(a, lamp, own, near, far, ON_TOKEN, left=left, part=part, within=True) for part in (ON_CARDS, 1))
        calm, a = (one[beyond:-beyond, beyond:-beyond] for one in (calm, glare(a, lamp, own)))
    finish.save(a, out(f'token-{kind}'), 288, 90)
    # The same with its light as it is on the cards: that is lit, but does not
    # burn, and throws little about.
    finish.save(calm, out(f'calm-{kind}'), 288, 90)


tokens.names = [*leds.KINDS, 'wild']

# How much of the picture of a light the light itself takes up.
LIT = 0.74

# How much light it throws on the strip that it is on, close by and further out.
ON_STRIP = {'': (2.1, 1.8), 'white': (1.6, 1.3), 'purple': (2.7, 2.7)}


@makes
def lights(kind):
    """A light by itself, as a card shows what it gives."""
    begin(160, (576, 576))
    over_plate()
    own = shown(kind)
    g = leds.led(own)
    g.scale = (LIT,) * 3
    camera((0, 0, 5), ortho=2.0)
    name = f'light-{own}'
    take(name, own)
    if own == 'black':
        a, bright = (gloom(name, spread=(0.02, 0.04, 0.075), **how) for how in ({}, DARKEST))
    else:
        a = finish.bloom(finish.load(raw(name)), 0.5 if own == 'white' else 0.8, 0.6, spread=(0.02, 0.04, 0.075))
        # Its frame is in its light as well. What that is on the card round it is
        # in the picture of the card.
        lit = shine(a, where(name), own, *ON_STRIP.get(own, ON_STRIP['']), within=True)
        a, bright = grounds.mix(a, lit, ON_CARDS), glare(lit, where(name), own)
    finish.save(a, out(f'light-{kind}'), 224, 90)
    # The same at its brightest, for where the lights on the cards go up and down.
    finish.save(bright, out(f'bright-{kind}'), 224, 90)


lights.names = leds.KINDS


# How wide the picture is of what the light on a card throws about, beside the
# light (_gleamWidth in lib/ui/looks/starlight.dart), how much of it there is, and
# how far below the strip the last of it is, as a share of the width of the card.
GLEAM = 3.68
GLEAMS = {'': (1.1, 0.9, 5.5), 'white': (0.65, 0.55, 4.1), 'purple': (1.3, 1.1, 6.9)}
GONE = 0.12


@makes
def gleams(kind):
    """What the light on a card throws about where it goes up and down with those
    in the tokens: on its strip, and beyond the card at the top and the side. What
    is under the strip is to stay as it is, so there is hardly any of it there."""
    own = shown(kind)
    name = f'light-{own}'
    lamp = finish.load(raw(f'{name}-dark'))[..., 0] if own == 'black' else where(name)
    n = 640
    size = round(n / LIT / GLEAM)
    lamp = grounds.placed(np.repeat(lamp[..., None], 4, axis=2).astype(np.float32), (n, n), size, (round((n - size) / 2),) * 2)[..., 3]
    # The dark of the black one spreads as the light of any other does.
    colours = CAST.get(own, CAST['white'])
    a = finish.shine(np.zeros((n, n, 4)), np.clip(lamp, 0, 1).astype(np.float64), [grounds.hexed(c) for c in colours], GLEAMS.get(own, GLEAMS['']))
    x, y = grounds.field(n, n)
    a = a * (np.clip(1 - 2 * np.hypot(x - 0.5, y - 0.5), 0, 1) ** 1.25)[..., None]
    foot = 0.5 + (STRIP - SYMBOL[1]) / SYMBOL[2] / GLEAM
    a = a * grounds.smooth(foot + GONE / SYMBOL[2] / GLEAM, foot, y)[..., None]
    if own == 'black':
        a[..., :3] = 0
    finish.save(a, out(f'gleam-{kind}'), 288, 90)


gleams.names = leds.KINDS


# ---- the robots

@makes
def robots(name):
    begin(96, (800, 800))
    models.stage()
    getattr(models, name)()
    shoot(raw(f'robot-{name}'))


robots.names = [r.__name__ for r in models.ROBOTS]


@makes
def avatars(name):
    """A robot on its ground, as a player has it. It is shown in a circle."""
    a = finish.bloom(finish.load(raw(f'robot-{name}')), 0.75, 0.6)
    edge = round(a.shape[0] * (1 - models.ACROSS / models.FRAME) / 2)
    a = a[edge:-edge, edge:-edge]
    ground = grounds.behind(name, a.shape[0], seed=robots.names.index(name))
    x, y = grounds.field(*a.shape[1::-1])
    picture = grounds.over(ground, a)
    # Darker towards the edge, which rounds it off.
    d = np.hypot(x - 0.5, y - 0.5)
    picture = picture * (1 - 0.45 * grounds.smooth(0.36, 0.51, d))[..., None]
    finish.save(np.dstack([picture, np.ones_like(d)]), out(f'avatar-{name}'), 320, 88)


avatars.names = robots.names

# Who comes to visit, by the number the patron has in assets/data.
VISITORS = {1: 'regina', 2: 'cosmo', 3: 'hoot', 4: 'octo', 5: 'telly', 6: 'kit', 7: 'buzz', 8: 'tin', 9: 'pup', 10: 'pip'}


@makes
def patrons(number):
    """A visitor, on a square tile. What it asks for goes up the left side and
    what it is worth is at the lower right, so it stands between them."""
    name, size = VISITORS[int(number)], 400
    a = finish.bloom(finish.load(raw(f'robot-{name}')), 0.75, 0.6)
    across = round(size * 1.12 * models.FRAME / models.ACROSS)
    # Where the middle of its face goes, and where that is in the picture.
    face, there = (0.64, 0.40), (0.5, 0.5 - 0.17 / models.FRAME)
    ground = grounds.behind(name, size, middle=face, seed=int(number) + 20)
    at = tuple(round(size * f - across * t) for f, t in zip(face, there))
    picture = grounds.over(ground, grounds.placed(a, (size, size), across, at))
    x, y = grounds.field(size, size)
    dark = grounds.oklch(0.16, 0.03, grounds.GROUNDS[name][0])
    picture = grounds.mix(picture, dark[None, None], 0.62 * grounds.smooth(0.42, 0.2, x))
    picture = grounds.mix(picture, dark[None, None], 0.5 * grounds.smooth(0.42, 0.1, np.hypot((x - 0.85), (y - 0.86))))
    # A frame of metal, following the corners of the tile.
    inside = np.maximum(np.maximum(-x, x - 1), np.maximum(-y, y - 1))
    r = 0.12
    cx, cy = np.maximum(np.abs(x - 0.5) - (0.5 - r), 0), np.maximum(np.abs(y - 0.5) - (0.5 - r), 0)
    corner = np.where((cx > 0) & (cy > 0), np.hypot(cx, cy) - r, inside)
    shine = grounds.mix(grounds.hexed('#eef0ff')[None, None], grounds.hexed('#7e86b4')[None, None], grounds.smooth(0.1, 1.8, x + y))
    picture = grounds.mix(picture, shine, grounds.smooth(-0.034, -0.029, corner))
    picture = grounds.mix(picture, dark[None, None], 0.7 * grounds.smooth(-0.045, -0.034, corner) * (corner < -0.031))
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'patron-{number}'), None, 86)


patrons.names = [str(n) for n in VISITORS]


# ---- the cards

@makes
def scenes(name):
    """One picture in one colour, as rocket-blue."""
    scene, kind = name.split('-')
    own = shown(kind)
    begin(80, (576, 576))
    tones = pictures.Tones(own)
    pictures.stage(scene, tones)
    getattr(pictures, scene)(tones)
    take(f'scene-{scene}-{own}', own)


# A card is this much higher than it is wide.
HIGH = 1.39

# The symbol of what it gives, as shares of its width: where the middle of that
# is, and how large it is (CardFace in lib/ui/pieces.dart). How far down the
# strip goes that it is on, and what is laid over the picture there, and how
# much of that (cardFace in lib/ui/looks/starlight.dart).
SYMBOL, STRIP, VEIL = (0.766, 0.189, 0.299), 0.3625, ('#050712', 0.463)


@makes
def cards(name):
    """A picture on the ground of its card. The left side is where the cost
    goes, and the top is under the strip, so it keeps to the rest."""
    scene, kind = name.split('-')
    own = shown(kind)
    tones = pictures.Tones(own)
    w, h = 360, round(360 * HIGH)
    x, y = grounds.field(w, h)
    top, foot, lamp = (grounds.hexed(c) for c in (tones.ground, tones.foot, tones.lamp))
    ground = grounds.mix(top[None, None], foot[None, None], grounds.smooth(0.1, HIGH * 1.02, y))
    ground = grounds.lighten(ground, grounds.traces(w, h, CARDS.index(name))[..., None] * lamp * (0.1 if own == 'white' else 0.16))
    middle, across = (0.65, 0.85), 1.01
    size, at = round(across * w), tuple(round(m * w - across * w / 2) for m in middle)
    taken = f'scene-{scene}-{own}'
    if own == 'black':
        a = gloom(taken, amount=4.0, spread=(0.015, 0.04, 0.08))
    else:
        a = finish.bloom(finish.load(raw(taken)), 0.7, 0.62)
    laid = grounds.placed(a, (w, h), size, at)
    glow = np.exp(-((x - middle[0]) ** 2 + (y - middle[1]) ** 2) / 0.09)
    behind = grounds.lighten(ground, glow[..., None] * lamp * (0.3 if own == 'black' else 0.24))
    # Held back, so that what the card costs and gives comes first.
    picture = grounds.mix(behind, grounds.over(behind, laid), 0.8)
    if own != 'black':
        # The same in the light of its own lamp, and little else.
        there = grounds.placed(np.repeat(where(taken)[..., None], 4, axis=2).astype(np.float32), (w, h), size, at)[..., 3]
        near, far = {'white': (2.0, 1.3), 'blue': (2.7, 2.2), 'purple': (2.7, 2.3)}.get(own, (2.4, 1.6))
        left, back, tint = {'white': (0.48, 1.1, 0), 'purple': (0.48, 1.7, 0.62)}.get(own, (0.4, 1.6, 0.62))
        lit = np.dstack([grounds.mix(ground, grounds.over(ground, laid), 0.88), np.ones((h, w))])
        lit = shine(lit, np.clip(there, 0, 1).astype(np.float64), own, near, far, left=left, back=back, tint=tint, within=True)
        # The light on the strip falls on the card as well, and goes no further
        # than its edge. How it looks there is worked out on the strip as it is
        # seen, which is darker than the picture and is to be darker still.
        strip = (y < STRIP)[..., None] * 1.0
        veil, veiled = grounds.hexed(VEIL[0]), VEIL[1] * strip
        lit = grounds.mix(lit[..., :3], veil, 0.38 * strip[..., 0])
        size = round(SYMBOL[2] / LIT * w)
        at = tuple(round(m * w - size / 2) for m in SYMBOL[:2])
        there = grounds.placed(np.repeat(where(f'light-{own}')[..., None], 4, axis=2).astype(np.float32), (w, h), size, at)[..., 3]
        lit = np.dstack([lit * (1 - veiled) + veil * veiled, np.ones((h, w))])
        lit = shine(lit, np.clip(there, 0, 1).astype(np.float64), own, *ON_STRIP.get(own, ON_STRIP['']), within=True)[..., :3]
        lit = (lit - veil * veiled) / (1 - veiled)
        picture = grounds.mix(picture, lit, ON_CARDS)
    picture = grounds.mix(picture, foot[None, None], 0.55 * grounds.smooth(0.36, 0.0, x) * grounds.smooth(0.3, 0.5, y))
    finish.save(np.dstack([picture, np.ones((h, w))]), out(f'card-{name}'), None, 84)


scenes.names = [f'{s.__name__}-{kind}' for tier in pictures.TIERS for s in tier for kind in leds.KINDS]
cards.names = scenes.names
CARDS = scenes.names


@makes
def backs(tier):
    begin(128, (720, round(720 * HIGH)))
    panels.stage()
    panels.back(int(tier))
    shoot(raw(f'back-{tier}'))
    a = finish.bloom(finish.load(raw(f'back-{tier}')), 0.6, 0.66)
    h, w = a.shape[:2]
    x, y = grounds.field(w, h)
    # Darker in the corners.
    a[..., :3] *= (1 - 0.4 * grounds.smooth(0.45, 0.95, np.hypot(x - 0.5, (y - HIGH / 2) * 0.8)))[..., None]
    a[..., 3] = 1
    finish.save(a, out(f'back-{tier}'), (360, round(360 * HIGH)), 88)


backs.names = ['1', '2', '3']


# ---- the name of the game

@makes
def title(name):
    begin(128, (1800, 560))
    board.stage(board.sign())
    shoot(raw('title'))
    a = finish.bloom(finish.load(raw('title')), 0.7, 0.55, spread=(0.006, 0.018, 0.045))
    finish.save(finish.faded(a, 0.08), out('title'), (900, 280), 90)


title.names = ['title']


@makes
def icons(name):
    """The icon of the game: the bulb in a cell of the board that is lit. The
    light is that of the board in Ultraviolet, which is what a first visit gets.
    It goes into `web/icons`, but for the one of the Android app."""
    begin(160, (1536, 1536) if name == 'tab' else (1024, 1024))
    over_plate()
    # Its foot is lighter than on the token, or it would be lost when small.
    g = leds.bulb(foot=paint('#e0ab52', rough=0.3, coat=1.0))
    if name != 'tab':
        panels.lit_cell(0.76)
    large = {'phone': 0.62, 'app': 0.62, 'tab': 0.87}[name]
    g.scale, g.location = (large,) * 3, (-0.086 * large, 0, 0.1)
    camera((0, 0, 5), ortho=2.0 * (BEYOND if name == 'app' else 1))
    shoot(raw(f'icon-{name}'))
    a = finish.bloom(finish.load(raw(f'icon-{name}')), 0.8, 0.6)
    folder = ('android', 'app', 'src', 'main', 'res', 'mipmap-xxxhdpi') if name == 'app' else ('web', 'icons')
    folder = os.path.join(bench.folder, bench.look, 'icons') if bench.draft else os.path.join(ROOT, *folder)
    os.makedirs(folder, exist_ok=True)
    make, start = {'phone': (for_phone, 'Icon-'), 'app': (for_app, 'ic_launcher'), 'tab': (for_tab, 'Icon-')}[name]
    make(a, os.path.join(folder, start))


# Of a picture that it cuts to shape, a browser is sure to show the middle 80%,
# and Android only 66 parts in 108. So the picture for the app goes on for longer.
BEYOND = 0.8 / (66 / 108)


def rounded(a):
    """With its corners rounded already, for wherever nothing is cut."""
    size, r = a.shape[0], 0.2
    x, y = grounds.field(size, size)
    cx, cy = np.maximum(np.abs(x - 0.5) - (0.5 - r), 0), np.maximum(np.abs(y - 0.5) - (0.5 - r), 0)
    return a * grounds.smooth(r, r - 2 / size, np.hypot(cx, cy))[..., None]


def for_phone(a, path):
    """For the screen of a phone, which cuts it to a shape of its own: the cell
    keeps clear of the edges, and dark ones go on to them."""
    for s in (192, 512):
        finish.save(a, f'{path}maskable-{s}.png', s)
        finish.save(rounded(a), f'{path}{s}.png', s)


def for_app(a, path):
    """For the Android app: the same, and for phones from before Android 8, which
    cut nothing, the middle of it."""
    size = a.shape[0]
    edge = round(size * (1 - 1 / BEYOND) / 2)
    finish.save(a, f'{path}_foreground.webp', 432, 90)
    finish.save(rounded(a[edge:size - edge, edge:size - edge]), f'{path}.webp', 192, 90)


def for_tab(a, path):
    """For the tab of a browser, where it is hardly larger than a letter: the
    cell is by itself. Its upright sides are where one point ends and the next
    begins, at 16 points across and so at 32 and 48, for them to be sharp.

    A browser goes on showing the picture that it has under a name, so they get
    another name whenever they change, here and in `web/index.html`."""
    size = a.shape[0]
    x, y = grounds.field(size, size)

    def cell(half):
        far = half / math.cos(math.radians(30))
        turns = [math.radians(60 * i) for i in range(6)]
        corners = [(0.5 + far * math.sin(t), 0.5 + far * math.cos(t)) for t in turns]
        return grounds.drawn(size, size, lambda pen, k: pen.polygon([(u * size * k, v * size * k) for u, v in corners], fill=255), 2)[..., None]

    whole, within = cell(7 / 16), cell(6 / 16)
    middle = np.hypot(x - 0.52, y - 0.4)
    ground = grounds.mix(grounds.hexed('#3a4fb0')[None, None], grounds.hexed('#0d1238')[None, None], grounds.smooth(0.0, 0.5, middle))
    ground = grounds.lighten(ground, np.exp(-(middle / 0.26) ** 2)[..., None] * grounds.hexed('#ff9a2a') * 0.35)
    line = grounds.mix(grounds.hexed('#55ecdd')[None, None], grounds.hexed('#17aebf')[None, None], y)
    picture = np.dstack([grounds.over(grounds.mix(line, ground, within), a) * whole, whole])
    for s in (16, 32, 48):
        k = size // s
        finish.save(picture.reshape(s, k, s, k, 4).mean(axis=(1, 3)), f'{path}tab-aqua-{s}.png')


icons.names = ['phone', 'app', 'tab']


# ---- what is behind the table

@makes
def space(name):
    if name == 'sky':
        a = beyond.sky(800 if bench.draft else 1600)
        finish.save(np.dstack([a, np.ones(a.shape[:2])]), out('sky'), None, 90)
    else:
        w = 900 if bench.draft else 2000
        own = (beyond.PURPLE, beyond.AQUA) if bench.look == 'ultraviolet' else ()
        finish.save(beyond.planet(w, round(w * 0.42), *own), out('planet'), None, 90)


space.names = ['sky', 'planet']


@makes
def table(name):
    """What the table is made of: the cells that are on the backs of the cards
    as well, only their light and shade, to be laid over any colour. It goes
    on for ever, the right edge into the left and the foot into the top."""
    k, cell = 4, 64
    w, h = 4 * cell * k, round(2 * 3 ** 0.5 * cell) * k
    # As shares of the width of a cell, whose sides stand upright.
    x, y = np.meshgrid((np.arange(w) + 0.5) / (cell * k), (np.arange(h) + 0.5) / h * 2 * 3 ** 0.5)
    edge = np.zeros((h, w))
    for row in range(5):
        dx = np.abs((x - row % 2 / 2 + 0.5) % 1 - 0.5)
        dy = np.abs(y - row * 3 ** 0.5 / 2)
        edge = np.maximum(edge, 0.5 - np.maximum(dx, dx / 2 + dy * 3 ** 0.5 / 2))
    high = grounds.smooth(0.02, 0.085, edge)
    slope = lambda axis: (np.roll(high, -k, axis) - np.roll(high, k, axis)) / 2
    lit = (slope(1) * 0.5 + slope(0) * 0.85) * 4
    white, black = np.clip(lit, 0, 1) * 0.5, np.clip(-lit, 0, 1) * 0.8
    black = np.maximum(black, (1 - high) * 0.5)
    clear = np.maximum(white, black)
    a = np.dstack([white, white, white, clear]).astype(np.float32)
    finish.save(a, out('table'), (w // k, h // k), 92)


table.names = ['table']


# ---- Ultraviolet

# It is Starlight with a purple light in the place of the black one, and has
# pictures of its own only where that makes a difference: of what has that
# light in it, and of what else was so near to purple that it could be taken
# for it. Each has the name of the one that it is in the place of.
ULTRAVIOLET = {
    'tokens': ['black'],
    'lights': ['black'],
    'gleams': ['black'],
    'scenes': [name for name in scenes.names if name.endswith('-black')],
    'cards': [name for name in cards.names if name.endswith('-black')],
    'backs': [str(tier) for tier in panels.NOT_PURPLE],
    'avatars': list(grounds.NOT_PURPLE),
    'patrons': [str(number) for number, name in VISITORS.items() if name in grounds.NOT_PURPLE],
    'space': ['planet'],
}


if __name__ == '__main__':
    args = bench.told(sys.argv[1:])
    if '--look' in args:
        at = args.index('--look')
        bench.look = ''.join(args[at + 1:at + 2])
        del args[at:at + 2]
    if bench.look not in ('starlight', 'ultraviolet'):
        sys.exit('The looks that are made here are starlight and ultraviolet')
    if bench.look == 'ultraviolet':
        panels.PLATES.update(panels.NOT_PURPLE)
        grounds.GROUNDS.update(grounds.NOT_PURPLE)
    bench.make(args, ULTRAVIOLET if bench.look == 'ultraviolet' else None)
