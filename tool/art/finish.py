"""What is done to a picture after it is taken: light spills out of whatever
is brightest and falls on what is round it, and it is made the size it is used
at."""
import math

import numpy as np
from PIL import Image, ImageFilter


def load(path):
    """As light, from 0 to 1, with the colours already dimmed by how clear it is."""
    a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255
    a = a.copy()
    a[..., :3] *= a[..., 3:]
    return a


def blur(layer, radius):
    bands = [np.asarray(Image.fromarray(np.clip(layer[..., i] * 255, 0, 255).astype(np.uint8), 'L')
                        .filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255 for i in range(layer.shape[2])]
    return np.stack(bands, axis=2)


def bloom(a, amount=0.6, least=0.55, spread=(0.012, 0.035, 0.08), within=False):
    """Light spills from what is bright and strongly coloured, or white."""
    size = max(a.shape[:2])
    rgb = a[..., :3]
    peak = rgb.max(axis=2, keepdims=True)
    bright = np.clip((peak - least) / (1 - least), 0, 1) ** 1.4
    source = rgb * bright
    spill = sum(blur(source, size * s) * k for s, k in zip(spread, (0.55, 0.65, 0.75)))
    spill *= amount
    out = a.copy()
    if within:
        spill = spill * a[..., 3:]
    # Light laid over light: it never goes past white.
    out[..., :3] = 1 - (1 - np.clip(rgb, 0, 1)) * (1 - np.clip(spill, 0, 1))
    out[..., 3:] = np.maximum(a[..., 3:], np.clip(spill.max(axis=2, keepdims=True), 0, 1))
    return out


def even(c):
    """Colours as amounts of light, which can be added up."""
    return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)


def seen(c):
    """Amounts of light as the colours of a screen."""
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def fallen(lamp, height):
    """How much of the light of a flat [lamp] falls on what lies [height] under
    it: all of it under the middle of a large one, half of it under its edge,
    and less and less from there on."""
    h, w = lamp.shape
    # As much room again, or what goes off at one side comes in at the other.
    y, x = np.mgrid[0:2 * h, 0:2 * w]
    y, x = np.minimum(y, 2 * h - y), np.minimum(x, 2 * w - x)
    k = (1 + (x * x + y * y) / (height * height)) ** -2.0
    f = np.fft.irfft2(np.fft.rfft2(lamp, k.shape) * np.fft.rfft2(k / k.sum()), k.shape)
    return np.clip(f[:h, :w], 0, 1)


def shine(a, lamp, colours, amounts=(0.6, 0.9), left=1.0, gain=1.0, back=1.0, tint=0.65, within=False):
    """The light of a [lamp], which is where [lamp] is 1, on all that is round
    it. A light is only seen to shine where there is less of any other: so the
    picture is made darker, down to what is [left] of it, and the lamp then
    lights it up again, the more the nearer.

    The first of the [colours] is what is seen of the light close by, and the
    second further out, with an amount for each. There can be a third of both,
    for what goes a long way. [gain] is for a lamp whose own face is not bright
    enough beside that, [back] how brightly it lights what is there, and [tint]
    how much of its colour that takes on."""
    size = math.sqrt(lamp.sum() / math.pi)
    near, far, wide = (fallen(lamp, size * h) for h in (0.2, 0.7, 2.4))
    colours = [even(np.asarray(c)) for c in colours]
    tone = colours[0] / colours[0].max()
    room = 1 - lamp

    # What is there, by what is left of the light and by that of the lamp.
    alpha = np.clip(a[..., 3:], 0, 1)
    own = even(np.where(alpha > 1e-4, a[..., :3] / np.maximum(alpha, 1e-4), 0))
    left = np.broadcast_to(left, lamp.shape)
    reach = 1 - np.exp(-(1.8 * far + 4.5 * wide))
    by = (left[..., None] * (1 + 1.5 * tint * (1 - left[..., None]) * (tone - 1))
          + ((1 - left) * back * reach)[..., None] * (1 + tint * (tone - 1)))
    own = own * (by * room[..., None] + gain * lamp[..., None])

    # And the light itself. The frame of the lamp takes a little of it away,
    # for its shape to be seen, and on its own face there is hardly any more.
    edge = fallen(lamp, size * 0.07)
    frame = np.clip(4 * edge * (1 - edge), 0, 1) * room
    seen_by = (1 - 0.9 * lamp) * (1 - 0.35 * frame)
    light = sum((much * part * seen_by)[..., None] * c for much, part, c in zip(amounts, (near, far, wide), colours))
    out = np.empty_like(a)
    # The more there is already, the less there is to be added.
    out[..., :3] = seen(1 - (1 - np.clip(own, 0, 1)) * np.exp(-light)) * alpha
    out[..., 3:] = alpha
    if not within:
        # Where there is nothing it is seen by itself, over whatever is behind.
        free = seen(1 - np.exp(-light))
        out[..., :3] += free * (1 - alpha)
        out[..., 3:] += free.max(axis=2, keepdims=True) * (1 - alpha)
    return out


def glare(a, lamp, colour, veil=1.0):
    """The picture [a] with its [lamp] too bright to look at. No part of a screen
    can be brighter than white, so that is what it goes, where it is brightest
    already and in its middle, and keeps its [colour] towards its edge. Some of
    its light lies like a [veil] over what is right beside it."""
    size = math.sqrt(lamp.sum() / math.pi)
    alpha = np.clip(a[..., 3:], 0, 1)
    own = even(np.where(alpha > 1e-4, a[..., :3] / np.maximum(alpha, 1e-4), 0))
    # The brightest parts of its face are the whitest: the small lights, the
    # tubes, the filament. That spills over to what is between them.
    white = own.min(axis=2)
    least, most = np.quantile(white[lamp > 0.5], (0.35, 0.97))
    hot = np.clip((white - least) / max(most - least, 1e-3), 0, 1) * lamp
    spilt = sum(blur(hot[..., None], size * s)[..., 0] * k for s, k in ((0.1, 0.86), (0.3, 1.15)))
    middle = np.clip(2 * fallen(lamp, size * 0.45) - 0.9, 0, 1) ** 1.3
    heat = (3.5 * hot + spilt + 1.6 * middle) * lamp
    beside = 2.4 * veil * fallen(lamp, size * 0.28) * (1 - lamp)
    colour = even(np.asarray(colour))
    light = heat[..., None] * (0.55 + 0.45 * colour) + beside[..., None] * colour
    out = a.copy()
    out[..., :3] = seen(1 - (1 - np.clip(own, 0, 1)) * np.exp(-light)) * alpha
    return out


def gloom(a, lamp, frame, amount=5.0, spread=(0.03, 0.07, 0.13), within=False, deep=0.0):
    """The dark that a black light gives off: it spreads from where the [lamp]
    is seen, as light does from any other, and takes the light from what is
    there. Where nothing is, it lies as a shade over whatever comes behind.
    The [frame] of the lamp is mostly spared, or its shape could not be seen.
    When it is [deep], little is left of that, and nothing of what there is to
    be seen in the lamp itself."""
    size = max(a.shape[:2])
    spill = sum(blur(lamp[..., None], size * s) * k for s, k in zip(spread, (0.55, 0.65, 0.75)))[..., 0]
    # The lamp itself stays the darkest.
    dark = (1 - np.exp(-spill * amount)) * 0.96 * (1 - np.clip(lamp + 0.8 * frame, 0, 1))
    dark = np.maximum(dark, deep * np.clip(lamp + 0.6 * frame, 0, 1))
    out = a.copy()
    out[..., :3] *= (1 - dark)[..., None]
    if not within:
        out[..., 3] = a[..., 3] + (1 - a[..., 3]) * dark
    return out


def faded(a, width):
    """With nothing left of it at its edges, for light that goes on further
    than the picture does. It fades over a [width] that is a share of the
    height."""
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    near = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) / (h * width)
    k = np.clip(near, 0, 1)
    return a * (k * k * (3 - 2 * k))[..., None]


def save(a, path, size=None, quality=86):
    alpha = np.clip(a[..., 3:], 0, 1)
    rgb = np.where(alpha > 1e-4, a[..., :3] / np.maximum(alpha, 1e-4), 0)
    im = Image.fromarray((np.clip(np.concatenate([rgb, alpha], axis=2), 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    if size:
        # Made smaller with the colours dimmed, so that no dark line is left round it.
        im = im.convert('RGBa').resize(size if isinstance(size, tuple) else (size, size), Image.LANCZOS).convert('RGBA')
    if alpha.min() >= 0.999:
        im = im.convert('RGB')
    if path.endswith('.webp'):
        im.save(path, quality=quality, method=6)
    else:
        im.save(path)
    return im
