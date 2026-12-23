"""What is done to a picture after it is taken: light spills out of whatever
is brightest, and it is made the size it is used at."""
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


def gloom(a, lamp, frame, amount=5.0, spread=(0.03, 0.07, 0.13), within=False):
    """The dark that a black light gives off: it spreads from where the [lamp]
    is seen, as light does from any other, and takes the light from what is
    there. Where nothing is, it lies as a shade over whatever comes behind.
    The [frame] of the lamp is mostly spared, or its shape could not be seen."""
    size = max(a.shape[:2])
    spill = sum(blur(lamp[..., None], size * s) * k for s, k in zip(spread, (0.55, 0.65, 0.75)))[..., 0]
    # The lamp itself stays the darkest.
    dark = (1 - np.exp(-spill * amount)) * 0.96 * (1 - np.clip(lamp + 0.8 * frame, 0, 1))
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
