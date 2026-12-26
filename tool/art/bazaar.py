"""Makes the pictures of Bazaar, from the models in this folder.

    pip install bpy numpy pillow fonttools shapely scipy
    python tool/art/bazaar.py [--draft] <what> [<which> ...]

It works as `make.py` does, which has the pictures of the other looks.
"""
import sys

import baskets
import captains
import caravan
import finish
import flat
import grounds
import hall
import indoors
import lettering
import merchants as traders
import stuff
import vessels
from bench import Bench
from stuff import *

bench = Bench('bazaar', raw='bazaar')
makes, raw, out = bench.makes, bench.raw, bench.out


def begin(samples, size):
    stuff.forget()
    s = bench.begin(samples, size)
    s.render.threads_mode, s.render.threads = 'FIXED', int(os.environ.get('THREADS', '4'))
    random.seed(7)
    return s


# ---- the tokens

@makes
def tokens(name):
    """A part of a token as it is seen on the table: the basket itself, one that
    stands in another, or what is in it."""
    part, kind = name.split('-')
    begin(96, (1000, 1000))
    # Brass has the colour of what it mirrors, and would be green under a blue sky.
    sky = {'sky': ('#ffe2b0', '#6b3a1c')} if kind == 'wild' and part != 'cargo' else {}
    vessels.lit(strength=baskets.SKY, **sky)
    v = baskets.vessel(kind)
    v.stand(part)
    vessels.painted(kind, v.high, raw(name), out(name), 320)


tokens.names = [f'{part}-{kind}' for kind in vessels.KINDS for part in ('vessel', 'nested', 'cargo')]


@makes
def emblems(kind):
    """A basket with what is in it from straight above, to say what a card gives."""
    begin(96, (512, 512))
    vessels.lit(strength=0.75)
    v = baskets.vessel(kind)
    copied(v.made + v.filled, Matrix())
    camera((0, 0, 20), ortho=2 * EMBLEM)
    shoot(raw(f'emblem-{kind}'))
    a = finish.load(raw(f'emblem-{kind}'))
    finish.save(vessels.edged(a, '#c9c3cf', 9) if kind == 'black' else a, out(f'emblem-{kind}'), (128, 128), 90)


# How far round the middle of a basket there is to be seen on a card: a flat shape
# as large as that place would go to its edge.
EMBLEM = 1.24
emblems.names = vessels.KINDS[:-1]


@makes
def lidded(name):
    """Tokens of no kind in particular."""
    begin(96, (680, 400))
    vessels.lit(strength=0.75)
    baskets.lidded()
    camera((0, -7.4, 8.2), (0, -0.02, 0.4), ortho=3.14)
    shoot(raw('lidded'))
    finish.save(finish.load(raw('lidded')), out('pile'), (170, 100), 90)


lidded.names = ['lidded']


# ---- the merchants

@makes
def merchants(name):
    begin(64, (840, 840))
    if bench.draft:
        captains.FINE = 0.02
    captains.lit()
    traders.MERCHANTS[name]()
    captains.seen()
    shoot(raw(f'merchant-{name}'))


merchants.names = list(traders.MERCHANTS)


# The colour that each of them is before. None of them is that of a resource.
BEFORE = {
    'camel': '#3f8784', 'peacock': '#c98a63', 'tiger': '#4f7f8c', 'elephant': '#8a5478', 'fennec': '#4c8a82', 'redpanda': '#6f8a92',
    'owl': '#c08f6c', 'goat': '#b0664e', 'hoopoe': '#7d5078', 'yak': '#8f7a9e', 'pangolin': '#47808a', 'chameleon': '#c27a62',
}


# The smaller heads are seen from nearer.
NEAR = {
    'camel': 1.24, 'peacock': 1.3, 'tiger': 1.24, 'elephant': 1.12, 'fennec': 1.16, 'redpanda': 1.2, 'owl': 1.2, 'goat': 1.1,
    'hoopoe': 1.12, 'yak': 1.1, 'pangolin': 1.22, 'chameleon': 1.1,
}


@makes
def rings(name):
    begin(96, (800, 800))
    indoors.frame(name == 'marked')
    camera((0, 0, 9), ortho=2 * PORT)
    shoot(raw(f'ring-{name}'))
    finish.save(finish.load(raw(f'ring-{name}')), out(f'frame-{name}'), (400, 400), 90)


# How far the picture of a frame goes, from its middle, when a player has a circle of
# 1 for it.
PORT = 1.16
rings.names = ['plain', 'marked']


@makes
def avatars(name):
    size = 320
    a = finish.load(raw(f'merchant-{name}'))
    across = round(size * 1.212 * NEAR[name])
    one = grounds.placed(a, (size, size), across, (round((size - across) / 2), round(size * 0.47 - across * 0.458)))
    picture = grounds.over(shaded(indoors.behind(size, BEFORE[name], len(name)), one), one)
    # The frame throws its shade on it.
    x, y = grounds.field(size, size)
    far = np.hypot(x - 0.5 - 0.02, y - 0.5 - 0.028)
    picture = picture * (1 - 0.5 * grounds.smooth(0.42, 0.5, far))[..., None]
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'avatar-{name}'), None, 88)


avatars.names = merchants.names


def shaded(ground, a, much=0.4):
    """The shadow that [a] throws on what is behind it."""
    size = ground.shape[1]
    by = np.roll(a[..., 3], (round(size * 0.035), round(size * 0.025)), (0, 1))
    return ground * (1 - much * grounds.blurred(by, size * 0.035))[..., None]


# ---- the kitchens

# Who is in which kitchen, by the number of the patron: it means nothing.
VISITORS = {1: 'peacock', 2: 'yak', 3: 'fennec', 4: 'owl', 5: 'elephant', 6: 'chameleon', 7: 'goat', 8: 'tiger', 9: 'pangolin', 10: 'camel'}


@makes
def kitchens(number):
    begin(48, (640, 640))
    indoors.kitchen(int(number))
    shoot(raw(f'kitchen-{number}'))


kitchens.names = [str(n) for n in VISITORS]


@makes
def frames(name):
    begin(96, (800, 800))
    indoors.tile_frame()
    camera((0, 0, 9), ortho=2.0)
    shoot(raw('frame-tile'))


frames.names = ['tile']


@makes
def patrons(number):
    """What it asks for goes up the left side and what it is worth is at the lower
    right, so whoever is there looks out over that."""
    name, size = VISITORS[int(number)], 400
    behind = finish.load(raw(f'kitchen-{number}'))
    behind = np.dstack([np.asarray(Image.fromarray(behind[..., i]).resize((size, size), Image.LANCZOS)) for i in range(3)])
    behind = finish.blur(np.clip(behind, 0, 1), size / 260)
    a = finish.load(raw(f'merchant-{name}'))
    across = round(size * 0.94 * 1.2)
    face, there = (0.62, 0.40), (0.5, 0.5)
    one = grounds.placed(a, (size, size), across, tuple(round(size * f - across * t) for f, t in zip(face, there)))
    picture = grounds.over(shaded(behind, one, 0.3), one)
    picture = grounds.over(picture, grounds.placed(finish.load(raw('frame-tile')), (size, size), size, (0, 0)))
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'patron-{number}'), None, 86)


patrons.names = kitchens.names


# ---- the cards

@makes
def scenes(name):
    """A card in the light of a resource, as camel-blue."""
    scene, kind = name.split('-')
    begin(48, (600, round(600 * caravan.HIGH)))
    if bench.draft:
        caravan.FINE = 0.022
    getattr(caravan, scene)(caravan.Tone(kind))
    shoot(raw(f'scene-{name}'))


scenes.names = [f'{s.__name__}-{kind}' for tier in caravan.TIERS for s in tier for kind in caravan.KINDS]


@makes
def cards(name):
    """A scene held back a little, so that what the card costs and gives comes first. That
    goes up the left side, where the scene is quieter still."""
    kind = name.split('-')[1]
    a = finish.load(raw(f'scene-{name}'))
    w, h = 360, round(360 * caravan.HIGH)
    a = np.dstack([np.asarray(Image.fromarray(a[..., i]).resize((w, h), Image.LANCZOS)) for i in range(3)])
    x, y = grounds.field(w, h)
    tone = grounds.hexed(caravan.Tone(kind).cloth)
    much = 0.06 + 0.2 * grounds.smooth(0.42, 0.0, x) * grounds.smooth(0.3, 0.5, y)
    a = grounds.mix(np.clip(a, 0, 1), tone[None, None], much)
    finish.save(np.dstack([a, np.ones((h, w))]), out(f'card-{name}'), None, 82)


cards.names = scenes.names


@makes
def backs(tier):
    begin(80, (720, round(720 * caravan.HIGH)))
    indoors.back(int(tier))
    shoot(raw(f'back-{tier}'))
    finish.save(finish.load(raw(f'back-{tier}')), out(f'back-{tier}'), (360, round(360 * caravan.HIGH)), 86)


backs.names = ['1', '2', '3']


@makes
def title(name):
    begin(96, (1800, 700))
    back, letters = lettering.bazaar()
    place, k = lettering.seen(back)
    shoot(raw('title'))
    a = finish.load(raw('title'))
    # Its shadow, for it to stand off from whatever is behind it.
    solid = a[..., 3]
    shade = grounds.blurred(np.roll(solid, (16, 10), (0, 1)), 13) * 0.55
    a[..., 3] = solid + (1 - solid) * shade
    finish.save(a, out('title'), (900, 350), 90)
    x0, y0, x1, y1 = letters.bounds
    print('letters', [round(v / 2) for v in (*place(x0, y1), *place(x1, y0))], 'size', round(k / 2, 1))


title.names = ['title']


# ---- what goes on for ever, and what is far away

FLATS = {'table': (flat.cloth, 82), 'near': (flat.flags, 74), 'board': (flat.lacquer, 84), 'sheet': (flat.damask, 78)}


@makes
def flats(name):
    make, quality = FLATS[name]
    flat.as_picture(make()).save(out(name), quality=quality, method=6)


flats.names = list(FLATS)


@makes
def halls(name):
    size = (1800, 1000) if name == 'wide' else (1000, 1800)
    begin(40, size)
    hall.hall(name == 'tall')
    shoot(raw(f'hall-{name}'))
    finish.save(finish.load(raw(f'hall-{name}')), out(f'far-{name}'), None, 84)


halls.names = ['wide', 'tall']


if __name__ == '__main__':
    bench.make(bench.told(sys.argv[1:]))
