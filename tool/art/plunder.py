"""Makes the pictures of Plunder, from the models in this folder.

    pip install bpy numpy pillow fonttools shapely scipy
    python tool/art/plunder.py [--draft] <what> [<which> ...]

It works as `make.py` does, which has the pictures of the other looks.
The pictures that are there were made with bpy 5.3.1. Another version may make them a
little different.
"""
import sys

from scipy.ndimage import distance_transform_edt, gaussian_filter, grey_dilation, map_coordinates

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
from bench import ROOT, Bench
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
    # What goes over the ring is there once more by itself, and so is what has a line round
    # it. All the rest is only there to hide what is behind it.
    for mark, kind in ((crew.OVER_RING, 'over'), (crew.LINED, 'lined')):
        if any(mark in o for o in bpy.data.objects):
            for o in bpy.data.objects:
                o.is_holdout = o.type in ('MESH', 'CURVE') and mark not in o
            shoot(raw(f'{kind}-{name}'))


captains.names = list(crew.CAPTAINS)

# The colour that each of them is before. None of them is that of a resource, and all
# but one are paler than whoever is before them.
BEFORE = {
    'dog': '#8fc3c0', 'cat': '#e2b374', 'crab': '#a9cfd0', 'parrot': '#ecc9a0', 'octopus': '#a8cdb8', 'penguin': '#c6b8dc',
    'bones': '#8a6259', 'walrus': '#9cc0c8', 'shark': '#efc78a', 'turtle': '#e6b79a', 'rat': '#c4d0a4', 'puffin': '#eab183',
}


@makes
def portholes(name):
    """What the player to move looks out of. The others only have a plain ring, which the
    game draws."""
    begin(96, (800, 800))
    ashore.porthole()
    camera((0, 0, 9), ortho=2 * PORT)
    shoot(raw(f'port-{name}'))
    finish.save(finish.load(raw(f'port-{name}')), out(f'frame-{name}'), (400, 400), 90)


# How far the picture of a porthole goes, from its middle, when a player has a circle
# of 1 for it.
PORT = 1.16
portholes.names = ['marked']


@makes
def avatars(name):
    size = 320
    a = finish.load(raw(f'captain-{name}'))
    if os.path.exists(raw(f'lined-{name}')):
        a = lined(a, finish.load(raw(f'lined-{name}'))[..., 3], LINE.get(name, 9))
    up, down_to = LEANING[name]
    across = round(size * crew.ACROSS * 1.2 / (crew.ACROSS * 0.99) * NEAR[name])

    def there(a, more=0):
        """[a] in its place, on a canvas that goes so much further to every side."""
        return grounds.placed(a, (size + 2 * more,) * 2, across, (round((size - across) / 2) + more, round(size * (0.48 - 0.5 / 0.92 * up) - across * 0.458) + more))
    one = there(a)
    picture = grounds.over(shaded(ashore.behind(size, BEFORE[name]), one), one)
    # The rim of the porthole throws its shade on it.
    x, y = grounds.field(size, size)
    shade = 0.32 * grounds.smooth(0.44, 0.5, np.hypot(x - 0.512, y - 0.518))
    # What goes over the ring, on a canvas that goes further than that.
    more = round(size * (OVER / 0.92 - 1) / 2)
    y = grounds.field(*a.shape[:2])[1]
    over = there(a * grounds.smooth(-0.005, 0.005, down_to - y)[..., None], more)
    # All of that is before the rim, and none of it is in the shade.
    shade = shade * (1 - over[more:-more, more:-more, 3])
    if os.path.exists(raw(f'over-{name}')):
        marked = there(finish.load(raw(f'over-{name}')), more)
        over = marked + over * (1 - marked[..., 3:])
    picture = picture * (1 - shade)[..., None]
    finish.save(np.dstack([picture, np.ones((size, size))]), out(f'avatar-{name}'), None, 88)
    finish.save(over_ring(over), out(f'over-{name}'), None, 90)


avatars.names = captains.names

# How near each of them is seen from. In the porthole there is only so much of a captain to
# be seen, so that is nearer for the smaller heads, and for more to come over the ring.
NEAR = {'penguin': 1.364, 'shark': 1.344, 'puffin': 1.34, 'cat': 1.334, 'rat': 1.28, 'turtle': 1.26, 'octopus': 1.248, 'walrus': 1.196, 'dog': 1.14, 'parrot': 1.14, 'bones': 1.124, 'crab': 1.092}

# All of them lean out of the porthole: how far up they are for it, as a share of what it is
# from the middle to the outside of the ring, and down to where in their own picture they
# are before that, which is all the way for the crab. (The arms of the octopus, the plumes of
# the penguin and the tusks of the walrus are before it all the way as well. Those are
# marked in the models, as `crew.OVER_RING`.)
LEANING = {'bones': (0.1, 0.5), 'cat': (0.2, 0.6), 'crab': (0, 1.1), 'dog': (0.2, 0.52), 'octopus': (0.1, 0.36), 'parrot': (0.2, 0.45), 'penguin': (0.06, 0.61), 'puffin': (0.08, 0.6), 'rat': (0.1, 0.58), 'shark': (0.07, 0.4), 'turtle': (0.1, 0.42), 'walrus': (0.04, 0.5)}

# How far the picture of what goes over the ring of an avatar reaches, from its middle,
# when a player has a circle of 1 for it.
OVER = 1.38

# How thick the dark line round a plume is, in points of a captain's own picture. For all
# who are not here it is 9.
LINE = {'penguin': 4.5}


def lined(a, what, thick):
    """[a] with a thin dark line round [what] there is in it. The line is behind all of [a]."""
    line = 1 - grounds.smooth(thick - 1, thick + 1, distance_transform_edt(what < 0.5))[..., None]
    return np.dstack([grounds.hexed('#140d08') * line, line]) * (1 - a[..., 3:]) + a


def over_ring(a):
    """What there is of [a] from the ring on. It throws a soft shadow on that, but none
    beyond it, as there is nothing near behind it there."""
    size = a.shape[0]
    x, y = grounds.field(size, size)
    far = 2 * OVER * np.hypot(x - 0.5, y - 0.5)
    begins = grounds.smooth(0.8, 0.85, far)
    wider = grey_dilation(a[..., 3], footprint=np.hypot(*np.mgrid[-4:5, -4:5]) <= 3.5)
    lower = np.pad(a[..., 3], ((7, 0), (5, 0)))[:size, :size]
    shade = np.maximum(grounds.blurred(wider, 2) * 0.5, grounds.blurred(lower, 5) * 0.4)
    shade = (shade * (1 - a[..., 3]) * begins * (1 - grounds.smooth(0.99, 1.13, far)))[..., None]
    top = a * begins[..., None]
    return np.dstack([grounds.hexed('#241204') * shade, shade]) * (1 - top[..., 3:]) + top


def shaded(ground, a):
    """The shadow that [a] throws on what is behind it."""
    size = ground.shape[1]
    down, right = round(size * 0.03), round(size * 0.02)
    by = np.pad(a[..., 3], ((down, 0), (right, 0)))[:size, :size]
    return ground * (1 - 0.3 * grounds.blurred(by, size * 0.03))[..., None]


# ---- the harbours

# Who is before which harbour, by the number of the patron: it means nothing.
VISITORS = {1: ('parrot', 'dusk'), 2: ('dog', 'noon'), 3: ('octopus', 'mist'), 4: ('cat', 'gold'), 5: ('walrus', 'dawn'), 6: ('penguin', 'mist'), 7: ('turtle', 'dusk'),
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

# What the table is of, and what whatever comes up over the game is on.
FLATS = {'table': (flat.planks, 82), 'sheet': (flat.chart, 78)}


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


# ---- the icon

@makes
def icons(name):
    """The icon of the game, which goes with what a first visit gets: a doubloon in a ring
    of rope, over clear water. For the tab of a browser it is the doubloon alone. They go
    into `web/icons`, but for the one of the Android app."""
    size = 768 if name == 'tab' else 1024
    begin(96, (size, size))
    if name == 'tab':
        vessels.lit(barrels.WARM, strength=0.8, sun=2.1, soft=9)
        barrels.set_down(large_coin(1.0, *small_skull()), (0, 0, 0))
    else:
        vessels.lit(barrels.WARM, strength=0.8, sun=2.3, soft=9)
        # For it to gleam with.
        area((-3.2, 3.4, 3.0), (0, 0, 0), 1.6, 120, '#fff4dc')
        barrels.set_down(large_coin(0.695, *large_skull()), (0, 0, 0.16), (9, -6, -8))
        # Right against the coin, which can be the larger for it: the rope has to end within
        # the middle 80% of the picture (`BEYOND`).
        turn = np.linspace(0, TAU, 1200, endpoint=False)
        out_ = np.column_stack([np.cos(turn), np.sin(turn)])
        ashore.rope(0.745 * out_, out_, 19, 0.0235, 0.055)
    camera((0, 0, 8), ortho=2.0 * (BEYOND if name == 'app' else 1))
    shoot(raw(f'icon-{name}'))
    a = finish.load(raw(f'icon-{name}'))
    folder = ('android', 'app', 'src', 'main', 'res', 'mipmap-xxxhdpi') if name == 'app' else ('web', 'icons')
    folder = os.path.join(bench.folder, bench.look, 'icons') if bench.draft else os.path.join(ROOT, *folder)
    os.makedirs(folder, exist_ok=True)
    if name == 'tab':
        for_tab(a, os.path.join(folder, 'Icon-tab-lined-'))
    elif name == 'app':
        for_app(afloat(a, 1 / BEYOND), os.path.join(folder, 'ic_launcher'))
    else:
        for_phone(afloat(a), os.path.join(folder, 'Icon-'))


# Of a picture that it cuts to shape, a browser is sure to show the middle 80%, and Android
# only 66 parts in 108. So the picture for the app goes on for longer.
BEYOND = 0.8 / (66 / 108)


def large_coin(far, bone, holes):
    """The doubloon on the icons, which is seen by itself, and small. On it is a skull: its
    [bone] and the [holes] in that, in units of [far].

    With only the fine line round it that it has in the game, two eyes and some teeth were all
    that was seen of it at that size, as the rest is gold on gold. So it has a wide dark line
    round it, the gold beside that is darker, and the skull is paler than all the rest."""
    n = 260 if bench.draft else 600
    line = np.linspace(-far, far, n)
    d = np.hypot(*np.meshgrid(line, line)) / far
    whole, wide = unary_union([bone, holes]), 0.055

    def seen(area_):
        return gaussian_filter(mask(area_, n, 1), n / 260)

    def inside(area_):
        """From 0 at the edge of it to 1 well inside, as if it were blown up."""
        t = np.clip(distance_transform_edt(mask(area_, n, 1) > 0.5) * 2 / n / 0.22, 0, 1)
        return gaussian_filter(np.sqrt(1 - (1 - t) ** 2), n / 104)

    skull, hollow, groove = seen(whole), seen(holes), seen(whole.buffer(wide).difference(whole))
    rim = np.clip((d - 0.86) / 0.03, 0, 1)
    # The skull swells, for the light to fall on it as it does on what is struck.
    swell = seen(bone) * (0.4 + 0.42 * inside(whole) + 0.18 * inside(bone))
    z = 0.06 + far * (0.13 * swell + 0.075 * rim - 0.03 * np.clip((d - 0.955) / 0.04, 0, 1) - 0.05 * hollow - 0.035 * groove)

    beside = np.maximum(distance_transform_edt(mask(whole, n, 1) < 0.5) * 2 / n - wide, 0)
    tone, dark = np.broadcast_to(lin('#ffb800'), (n, n, 3)).copy(), '#8a3a00'
    # Each of them over the ones before it.
    for colour, much in (
        (dark, 0.4 * np.exp(-(beside / 0.14) ** 2)),
        ('#ffe31c', rim),
        (dark, 3.2 * rim * (1 - rim)),
        (dark, 1.5 * groove),
        (dark, 4 * skull * (1 - skull)),
        ('#ffee5a', 1.6 * skull - 0.45),
        ('#3a1804', 1.15 * hollow),
    ):
        tone += (lin(colour) - tone) * np.clip(much, 0, 1)[..., None]
    return barrels.struck(z, tone, far, 0.12, '#ffc80a', {**barrels.MIRROR, 'Emission_Strength': 0.03})


def large_skull():
    """The one that is on the coin of the loading screen, in the measure of that
    (`web/index.html`). It has what is left of a skull when that is small: a jaw that is well
    narrower than the head, eyes that are apart, and two wide gaps between its teeth."""
    top = moved(affinity.scale(circle(9), 1, 8 / 9, origin=(0, 0)), 0, 1.8)
    cheek = [(9, 1.8), (8.87, 0.3), (8.1, -1.4), (5.58, -3.3)]
    jaw = rect(-5.58, -8.6, 5.58, 0).buffer(-0.45).buffer(0.45)
    head = unary_union([top, Polygon(cheek + [(-x, y) for x, y in reversed(cheek)]), jaw]).buffer(0.27).buffer(-0.27)
    nose = Polygon([(0, -1.4), (1.7, -4.4), (-1.7, -4.4)]).buffer(-0.18).buffer(0.18)
    holes = unary_union([circle(2.7, s * 4.3, 1.6) for s in (-1, 1)] + [nose] + [rect(x - 0.68, -9, x + 0.68, -5.8) for x in (-2.1, 2.1)])
    return [affinity.scale(moved(a, 0, 0.27), 0.071, 0.071, origin=(0, 0)) for a in (head.difference(holes), holes.intersection(head))]


def small_skull():
    """The same for a picture that is only 16 points across. All of it that is upright or
    level is where one point ends and the next begins, so it is sharp there, and at 32 and
    48 as well."""
    def box(left, top, right, foot, r=0.0):
        """With its corners rounded, and its sides where they are said to be."""
        return rect(left / 8 - 1, 1 - foot / 8, right / 8 - 1, 1 - top / 8).buffer(-r / 8).buffer(r / 8, 12)

    head = unary_union([box(3, 2, 13, 11, 3.8), box(5, 9, 11, 14, 0.8)]).buffer(0.08).buffer(-0.08)
    nose = Polygon([(x / 8 - 1, 1 - y / 8) for x, y in ((7.4, 9), (8.6, 9), (9, 10), (7, 10))])
    holes = unary_union([box(x, 5, x + 3, 8, 1.1) for x in (4, 9)] + [nose] + [box(x, 12, x + 1, 15) for x in (6, 9)])
    return head.difference(holes), holes.intersection(head)


def afloat(a, near=1.0):
    """Lays it on water, which has its light from the upper left. [near] is how large
    everything is seen."""
    size, clear = a.shape[0], a[..., 3:]
    x, y = grounds.field(size, size)
    x, y = 0.5 + (x - 0.5) / near, 0.5 + (y - 0.5) / near
    sea = flat.water(1024)
    # A part of it that has few of the lines in it that the sun draws, and those are faint.
    i, j = np.clip(((y * 0.3 + 0.12) * 1024), 0, 1023), np.clip(((x * 0.3 + 0.44) * 1024), 0, 1023)
    sea = np.dstack([map_coordinates(gaussian_filter(sea[..., c], 1.2) * 0.5 + gaussian_filter(sea[..., c], 40) * 0.5, [i, j], order=1) for c in range(3)])
    sea = (sea * 1.4 + 0.02) * (1.15 - 0.6 * grounds.smooth(0.1, 0.95, np.hypot(x - 0.4, y - 0.34)))[..., None]
    wide = round(size * near * 0.026)
    shade = gaussian_filter(np.pad(a[..., 3], 2 * wide), wide)
    shade = np.roll(shade, (wide, round(wide * 0.7)), (0, 1))[2 * wide:-2 * wide, 2 * wide:-2 * wide]
    ground = np.clip(sea, 0, 1) * (1 - 0.62 * shade)[..., None]
    return np.dstack([a[..., :3] + ground * (1 - clear), np.ones((size, size))]).astype(np.float32)


def rounded(a):
    """With its corners rounded already, for wherever nothing is cut."""
    size, r = a.shape[0], 0.2
    x, y = grounds.field(size, size)
    cx, cy = np.maximum(np.abs(x - 0.5) - (0.5 - r), 0), np.maximum(np.abs(y - 0.5) - (0.5 - r), 0)
    return a * grounds.smooth(r, r - 2 / size, np.hypot(cx, cy))[..., None]


def for_phone(a, path):
    """For the screen of a phone, which cuts it to a shape of its own: the rope keeps clear
    of the edges, and the water goes on to them."""
    for s in (192, 512):
        finish.save(a, f'{path}maskable-{s}.png', s)
        finish.save(rounded(a), f'{path}{s}.png', s)


def for_app(a, path):
    """For the Android app: the same, and for phones from before Android 8, which cut nothing,
    the middle of it."""
    size = a.shape[0]
    edge = round(size * (1 - 1 / BEYOND) / 2)
    finish.save(a, f'{path}_foreground.webp', 432, 90)
    finish.save(rounded(a[edge:size - edge, edge:size - edge]), f'{path}.webp', 192, 90)


def for_tab(a, path):
    """For the tab of a browser, where it is hardly larger than a letter.

    A browser goes on showing the picture that it has under a name, so they get another name
    whenever they change, here and in `web/index.html`."""
    size = a.shape[0]
    x, y = grounds.field(size, size)
    # A darker edge, to tell it from a tab that is light.
    a = a * (1 - np.array([0.28, 0.5, 0.72, 0]) * grounds.smooth(0.43, 0.445, np.hypot(x - 0.5, y - 0.5))[..., None])
    for s in (16, 32, 48):
        k = size // s
        finish.save(a.reshape(s, k, s, k, 4).mean(axis=(1, 3)), f'{path}{s}.png')


icons.names = ['phone', 'app', 'tab']


if __name__ == '__main__':
    bench.make(bench.told(sys.argv[1:]))
