"""Lays pictures side by side on a dark ground, large, and then as small as
they are on a phone. sheet.py <out> <large size> <small sizes, comma> files..."""
import sys
from PIL import Image
out, large, small, files = sys.argv[1], int(sys.argv[2]), [int(s) for s in sys.argv[3].split(',') if s], sys.argv[4:]
ground = (24, 27, 44, 255)
images = [Image.open(f).convert('RGBA') for f in files]
per = max(1, min(len(images), 1500 // (large + 10)))
rows = (len(images) + per - 1) // per
def fit(im, s):
    k = s / max(im.size)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
h = rows * (large + 10) + sum(s + 10 for s in small) + 10
sheet = Image.new('RGBA', (per * (large + 10) + 10, h), ground)
for i, im in enumerate(images):
    t = fit(im, large)
    sheet.alpha_composite(t, (10 + (i % per) * (large + 10), 10 + (i // per) * (large + 10)))
y = rows * (large + 10) + 10
for s in small:
    for i, im in enumerate(images):
        x = 10 + i * (s + 10)
        if x + s < sheet.width: sheet.alpha_composite(fit(im, s), (x, y))
    y += s + 10
sheet.convert('RGB').save(out)
