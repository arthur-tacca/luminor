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
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, 'build', 'art')
OUT = os.path.join(ROOT, 'assets', 'looks')

import numpy as np  # noqa: E402

import backs as panels  # noqa: E402
import finish  # noqa: E402
import grounds  # noqa: E402
import leds  # noqa: E402
import robots as models  # noqa: E402
import scenes as pictures  # noqa: E402
import sign as board  # noqa: E402
import space as beyond  # noqa: E402
from kit import *  # noqa: E402,F403

DRAFT = False
LOOK = 'starlight'
MADE = {}


def makes(f):
    MADE[f.__name__] = f
    return f


def raw(name):
    os.makedirs(RAW, exist_ok=True)
    return os.path.join(RAW, name + '.png')


def out(name):
    os.makedirs(os.path.join(OUT, LOOK), exist_ok=True)
    return os.path.join(OUT, LOOK, name + '.webp')


def shown(kind):
    """The colour that a resource has in this look."""
    return 'purple' if LOOK == 'ultraviolet' and kind == 'black' else kind


def take(name, kind):
    """Takes a picture, and if it is a black one, another of where the light
    and its frame are."""
    shoot(raw(name))
    if kind == 'black':
        shoot_only(raw(f'{name}-dark'), {DARK: '#ff0000', FRAME: '#00ff00'})


def lit(name, kind, much, least, within=False, **darkness):
    """The picture that was taken, with what its light throws about: light, or
    the dark if it is a black one."""
    a = finish.load(raw(name))
    if kind != 'black':
        return finish.bloom(a, much, least, within=within)
    seen = finish.load(raw(f'{name}-dark'))
    return finish.gloom(a, seen[..., 0], seen[..., 1], within=within, **darkness)


def begin(samples, size):
    """A new scene. [size] and [samples] are what a finished picture has."""
    if DRAFT:
        samples, size = max(12, samples // 5), tuple(s // 2 for s in size)
    return fresh(samples, size)


# ---- the tokens

RIM = {'white': '#ffffff', 'blue': '#1c4fd0', 'green': '#128a3a', 'red': '#c8202a', 'black': '#14161e', 'purple': '#661cb8', 'wild': '#f7b733'}
SHINE = {'white': '#7f8cb4', 'blue': '#9fd2ff', 'green': '#a6ffb0', 'red': '#ffb0a0', 'black': '#aeb8d8', 'purple': '#dcb4ff', 'wild': '#fff0b0'}


def over_plate():
    world('#6677aa', '#10131f', 0.55)
    area((-3, 4, 6), (0, 0, 0), 3, 260)
    area((4, -2, 4), (0, 0, 0), 3, 40, '#8fa0ff')
    area((-1.5, 2.5, 3.0), (0, 0, 0), 0.8, 25)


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
    take(f'token-{own}', own)
    a = lit(f'token-{own}', own, {'white': 0.32, 'wild': 0.6}.get(own, 0.7), 0.62, within=True)
    finish.save(a, out(f'token-{kind}'), 288, 90)


tokens.names = [*leds.KINDS, 'wild']

# How much of the picture of a light the light itself takes up. What is round
# it is left to its glow.
LIT = 0.74


@makes
def lights(kind):
    """A light by itself, as a card shows what it gives."""
    begin(160, (576, 576))
    over_plate()
    own = shown(kind)
    g = leds.led(own)
    g.scale = (LIT,) * 3
    camera((0, 0, 5), ortho=2.0)
    take(f'light-{own}', own)
    a = lit(f'light-{own}', own, 0.5 if own == 'white' else 0.8, 0.6, spread=(0.02, 0.04, 0.075))
    finish.save(a, out(f'light-{kind}'), 224, 90)


lights.names = leds.KINDS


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
    glow = np.exp(-((x - middle[0]) ** 2 + (y - middle[1]) ** 2) / 0.09)
    ground = grounds.lighten(ground, glow[..., None] * lamp * (0.3 if own == 'black' else 0.24))
    a = lit(f'scene-{scene}-{own}', own, 0.7, 0.62, amount=4.0, spread=(0.015, 0.04, 0.08))
    size = round(across * w)
    picture = grounds.over(ground, grounds.placed(a, (w, h), size, (round(middle[0] * w - size / 2), round(middle[1] * w - size / 2))))
    # Held back, so that what the card costs and gives comes first.
    picture = grounds.mix(ground, picture, 0.8)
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
    """The icon of the game, which goes into `web/icons`: the bulb in a cell of
    the board that is lit."""
    begin(160, (1536, 1536) if name == 'tab' else (1024, 1024))
    over_plate()
    # Its foot is lighter than on the token, or it would be lost when small.
    g = leds.bulb(foot=paint('#e0ab52', rough=0.3, coat=1.0))
    if name == 'phone':
        panels.lit_cell(0.76)
    large = {'phone': 0.62, 'tab': 0.87}[name]
    g.scale, g.location = (large,) * 3, (-0.086 * large, 0, 0.1)
    camera((0, 0, 5), ortho=2.0)
    shoot(raw(f'icon-{name}'))
    a = finish.bloom(finish.load(raw(f'icon-{name}')), 0.8, 0.6)
    folder = os.path.join(OUT, LOOK, 'icons') if DRAFT else os.path.join(ROOT, 'web', 'icons')
    os.makedirs(folder, exist_ok=True)
    {'phone': for_phone, 'tab': for_tab}[name](a, os.path.join(folder, 'Icon-'))


def for_phone(a, path):
    """For the screen of a phone, which cuts it to a shape of its own: the cell
    keeps clear of the edges, and dark ones go on to them. One has its corners
    rounded already, for wherever nothing is cut."""
    size, r = a.shape[0], 0.2
    x, y = grounds.field(size, size)
    cx, cy = np.maximum(np.abs(x - 0.5) - (0.5 - r), 0), np.maximum(np.abs(y - 0.5) - (0.5 - r), 0)
    clear = grounds.smooth(r, r - 2 / size, np.hypot(cx, cy))[..., None]
    for s in (192, 512):
        finish.save(a, f'{path}maskable-{s}.png', s)
        finish.save(a * clear, f'{path}{s}.png', s)


def for_tab(a, path):
    """For the tab of a browser, where it is hardly larger than a letter: the
    cell is by itself. Its upright sides are where one point ends and the next
    begins, at 16 points across and so at 32 and 48, for them to be sharp."""
    size = a.shape[0]
    x, y = grounds.field(size, size)

    def cell(half):
        far = half / math.cos(math.radians(30))
        turns = [math.radians(60 * i) for i in range(6)]
        corners = [(0.5 + far * math.sin(t), 0.5 + far * math.cos(t)) for t in turns]
        return grounds.drawn(size, size, lambda pen, k: pen.polygon([(u * size * k, v * size * k) for u, v in corners], fill=255), 2)[..., None]

    whole, within = cell(7 / 16), cell(6 / 16)
    middle = np.hypot(x - 0.52, y - 0.4)
    ground = grounds.mix(grounds.hexed('#7a4be0')[None, None], grounds.hexed('#1c0f45')[None, None], grounds.smooth(0.0, 0.5, middle))
    ground = grounds.lighten(ground, np.exp(-(middle / 0.26) ** 2)[..., None] * grounds.hexed('#ff9a2a') * 0.35)
    line = grounds.mix(grounds.hexed('#b88fff')[None, None], grounds.hexed('#8f5bf5')[None, None], y)
    picture = np.dstack([grounds.over(grounds.mix(line, ground, within), a) * whole, whole])
    for s in (16, 32, 48):
        k = size // s
        finish.save(picture.reshape(s, k, s, k, 4).mean(axis=(1, 3)), f'{path}tab-{s}.png')


icons.names = ['phone', 'tab']


# ---- what is behind the table

@makes
def space(name):
    if name == 'sky':
        a = beyond.sky(800 if DRAFT else 1600)
        finish.save(np.dstack([a, np.ones(a.shape[:2])]), out('sky'), None, 90)
    else:
        w = 900 if DRAFT else 2000
        own = (beyond.PURPLE, beyond.AQUA) if LOOK == 'ultraviolet' else ()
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
    'scenes': [name for name in scenes.names if name.endswith('-black')],
    'cards': [name for name in cards.names if name.endswith('-black')],
    'backs': [str(tier) for tier in panels.NOT_PURPLE],
    'avatars': list(grounds.NOT_PURPLE),
    'patrons': [str(number) for number, name in VISITORS.items() if name in grounds.NOT_PURPLE],
    'space': ['planet'],
}


if __name__ == '__main__':
    args = sys.argv[1:]
    if '--draft' in args:
        args.remove('--draft')
        DRAFT = True
        RAW, OUT = os.path.join(RAW, 'draft'), os.path.join(RAW, 'draft-out')
    if '--look' in args:
        at = args.index('--look')
        LOOK = ''.join(args[at + 1:at + 2])
        del args[at:at + 2]
    if LOOK not in ('starlight', 'ultraviolet'):
        sys.exit('The looks with pictures are starlight and ultraviolet')
    names = {what: make.names for what, make in MADE.items()}
    if LOOK == 'ultraviolet':
        names = ULTRAVIOLET
        panels.PLATES.update(panels.NOT_PURPLE)
        grounds.GROUNDS.update(grounds.NOT_PURPLE)
    if not args or args[0] not in names:
        sys.exit(f'What to make: {", ".join(names)}')
    make = MADE[args[0]]
    for name in args[1:] or names[args[0]]:
        started = time.time()
        make(name)
        print(args[0], name, round(time.time() - started, 1), 's', flush=True)
