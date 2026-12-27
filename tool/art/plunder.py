"""Makes the pictures of Plunder, from the models in this folder.

    pip install bpy numpy pillow fonttools shapely scipy
    python tool/art/plunder.py [--draft] <what> [<which> ...]

It works as `make.py` does, which has the pictures of the other looks.
"""
import sys

import ashore
import barrels
import captains as crew
import finish
import flat
import grounds
import lettering
import stuff
import vessels
import voyage
from bench import Bench
from stuff import *

bench = Bench('plunder', raw='plunder')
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
    """A barrel with what is in it, as it is seen on the table. A dark line round it
    tells it from those beside it."""
    kind, view, lid = vessels.named(name)
    seen = barrels.SEEN[kind][view]
    begin(96, (1200, 1200))
    vessels.lit(strength=barrels.SKY)
    v = barrels.vessel(kind, barrels.Sight(*seen), bench.draft, barrels.LIDS[lid])
    v.stand()
    barrels.shine()
    vessels.painted(seen, v.high, raw(f'token-{name}'), out(f'token-{name}'), 340, '#160b05')


tokens.names = vessels.tokens_of(barrels.SEEN, len(barrels.LIDS))


@makes
def emblems(kind):
    """A barrel with what is in it from straight above, to say what a card gives."""
    begin(96, (512, 512))
    vessels.lit(strength=0.75)
    barrels.vessel(kind, barrels.ABOVE, bench.draft).stand()
    barrels.shine()
    camera((0, 0, 20), ortho=2 * EMBLEM)
    shoot(raw(f'emblem-{kind}'))
    a = finish.load(raw(f'emblem-{kind}'))
    finish.save(vessels.edged(a, '#c3c7d2', 9) if kind == 'black' else a, out(f'emblem-{kind}'), (128, 128), 90)


# How far round the middle of a barrel there is to be seen on a card: a flat shape
# as large as that place would go to its edge.
EMBLEM = 1.24
emblems.names = vessels.KINDS[:-1]


# ---- the captains

@makes
def captains(name):
    begin(64, (840, 840))
    if bench.draft:
        crew.FINE = 0.02
    crew.lit()
    crew.CAPTAINS[name]()
    crew.seen()
    shoot(raw(f'captain-{name}'))


captains.names = list(crew.CAPTAINS)

# The colour that each of them is before. None of them is that of a resource, and all
# but one are paler than whoever is before them.
BEFORE = {
    'dog': '#8fc3c0', 'cat': '#e2b374', 'crab': '#a9cfd0', 'parrot': '#ecc9a0', 'octopus': '#a8cdb8', 'monkey': '#e9d9b4',
    'bones': '#8a6259', 'walrus': '#9cc0c8', 'shark': '#efc78a', 'turtle': '#e6b79a', 'rat': '#c4d0a4', 'puffin': '#eab183',
}


@makes
def portholes(name):
    begin(96, (800, 800))
    ashore.porthole(name == 'marked')
    camera((0, 0, 9), ortho=2 * PORT)
    shoot(raw(f'port-{name}'))
    finish.save(finish.load(raw(f'port-{name}')), out(f'frame-{name}'), (400, 400), 90)


# How far the picture of a porthole goes, from its middle, when a player has a circle
# of 1 for it.
PORT = 1.16
portholes.names = ['plain', 'marked']


@makes
def avatars(name):
    size = 320
    a = finish.load(raw(f'captain-{name}'))
    # In the porthole there is only so much of it to be seen. The smaller heads are
    # seen from nearer.
    near = {'monkey': 1.3, 'rat': 1.17, 'cat': 1.16, 'puffin': 1.12, 'shark': 1.12, 'bones': 1.07}.get(name, 1.04)
    across = round(size * crew.ACROSS * 1.2 / (crew.ACROSS * 0.99) * near)
    face = 0.478 if name == 'monkey' else 0.458
    one = grounds.placed(a, (size, size), across, (round((size - across) / 2), round(size * 0.48 - across * face)))
    picture = grounds.over(shaded(ashore.behind(size, BEFORE[name]), one), one)
    # The rim of the porthole throws its shade on it.
    x, y = grounds.field(size, size)
    picture = picture * (1 - 0.32 * grounds.smooth(0.44, 0.5, np.hypot(x - 0.512, y - 0.518)))[..., None]
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'avatar-{name}'), None, 88)


avatars.names = captains.names


def shaded(ground, a):
    """The shadow that [a] throws on what is behind it."""
    size = ground.shape[1]
    down, right = round(size * 0.03), round(size * 0.02)
    by = np.pad(a[..., 3], ((down, 0), (right, 0)))[:size, :size]
    return ground * (1 - 0.3 * grounds.blurred(by, size * 0.03))[..., None]


# ---- the harbours

# Who is before which harbour, by the number of the patron: it means nothing.
VISITORS = {1: ('parrot', 'dusk'), 2: ('dog', 'noon'), 3: ('octopus', 'mist'), 4: ('cat', 'gold'), 5: ('walrus', 'dawn'), 6: ('monkey', 'mist'), 7: ('turtle', 'dusk'),
            8: ('bones', 'night'), 9: ('shark', 'gold'), 10: ('crab', 'noon')}


@makes
def harbours(number):
    begin(40, (640, 640))
    ashore.harbour(VISITORS[int(number)][1], int(number))
    shoot(raw(f'harbour-{number}'))


harbours.names = [str(n) for n in VISITORS]


@makes
def frames(name):
    begin(96, (800, 800))
    ashore.tile_frame()
    camera((0, 0, 9), ortho=2.0)
    shoot(raw('frame-tile'))


frames.names = ['tile']


@makes
def patrons(number):
    """What it asks for goes up the left side and what it is worth is at the lower
    right, so whoever is there looks out over that."""
    name, size = VISITORS[int(number)][0], 400
    behind = finish.load(raw(f'harbour-{number}'))
    behind = np.dstack([np.asarray(Image.fromarray(behind[..., i]).resize((size, size), Image.LANCZOS)) for i in range(3)])
    # It is out of focus and a little paler, so that it is not in the way.
    behind = finish.blur(np.clip(behind, 0, 1), size / 68)
    behind += (behind.mean((0, 1)) - behind) * 0.25
    a = finish.load(raw(f'captain-{name}'))
    across = round(size * 0.94 * crew.ACROSS * 1.2 / crew.ACROSS)
    face, there = (0.62, 0.40), (0.5, 0.5)
    one = grounds.placed(a, (size, size), across, tuple(round(size * f - across * t) for f, t in zip(face, there)))
    picture = grounds.over(shaded(behind, one), one)
    picture = grounds.over(picture, grounds.placed(finish.load(raw('frame-tile')), (size, size), size, (0, 0)))
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'patron-{number}'), None, 86)


patrons.names = harbours.names


# ---- the cards

@makes
def scenes(name):
    """A card in the light of a resource, as galleon-blue."""
    scene, kind = name.split('-')
    begin(48, (600, round(600 * voyage.HIGH)))
    if bench.draft:
        voyage.FINE = 0.022
    getattr(voyage, scene)(voyage.Tone(kind))
    shoot(raw(f'scene-{name}'))


scenes.names = [f'{s.__name__}-{kind}' for tier in voyage.TIERS for s in tier for kind in voyage.KINDS]


@makes
def cards(name):
    """A scene held back a little, so that what the card costs and gives comes first. That
    goes up the left side, where the scene is quieter still."""
    kind = name.split('-')[1]
    a = finish.load(raw(f'scene-{name}'))
    w, h = 360, round(360 * voyage.HIGH)
    a = np.dstack([np.asarray(Image.fromarray(a[..., i]).resize((w, h), Image.LANCZOS)) for i in range(3)])
    x, y = grounds.field(w, h)
    tone = grounds.hexed(voyage.Tone(kind).chart)
    much = 0.06 + 0.2 * grounds.smooth(0.42, 0.0, x) * grounds.smooth(0.3, 0.5, y)
    a = grounds.mix(np.clip(a, 0, 1), tone[None, None], much)
    finish.save(np.dstack([a, np.ones((h, w))]), out(f'card-{name}'), None, 82)


cards.names = scenes.names


@makes
def backs(tier):
    begin(80, (720, round(720 * voyage.HIGH)))
    ashore.back(int(tier))
    shoot(raw(f'back-{tier}'))
    finish.save(finish.load(raw(f'back-{tier}')), out(f'back-{tier}'), (360, round(360 * voyage.HIGH)), 86)


backs.names = ['1', '2', '3']


# ---- what is under the cards and behind the table

# What the table is of, what is seen beyond that in the game, what the hands and the
# buttons are of, and what whatever comes up over the game is on.
FLATS = {'table': (flat.planks, 82), 'near': (flat.water, 74), 'board': (flat.walnut, 84), 'sheet': (flat.chart, 78)}


@makes
def flats(name):
    make, quality = FLATS[name]
    flat.as_picture(make()).save(out(name), quality=quality, method=6)


flats.names = list(FLATS)


@makes
def casks(name):
    """Tokens of no kind in particular."""
    begin(96, (680, 400))
    vessels.lit(strength=0.75)
    barrels.casks()
    camera((0, -7.4, 8.2), (0, -0.02, 0.4), ortho=3.14)
    shoot(raw('casks'))
    finish.save(finish.load(raw('casks')), out('pile'), (170, 100), 90)


casks.names = ['casks']


@makes
def title(name):
    begin(96, (1800, 700))
    back, letters = lettering.plunder()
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


@makes
def bays(name):
    size = (1800, 1000) if name == 'wide' else (1000, 1800)
    begin(64, size)
    ashore.bay(name == 'tall')
    shoot(raw(f'bay-{name}'))
    finish.save(finish.load(raw(f'bay-{name}')), out(f'far-{name}'), None, 84)


bays.names = ['wide', 'tall']


if __name__ == '__main__':
    bench.make(bench.told(sys.argv[1:]))
