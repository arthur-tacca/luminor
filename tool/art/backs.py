"""The backs of the cards: a panel of cells for each tier, with as many of them
lit as the tier.

Each lies in the plane, two units wide, seen from straight above.
"""
import math
from kit import *

HIGH = 2 * 1.39

# The plate, what is let into it, and its metal. None of them is the colour of
# a resource.
PLATES = {
    1: ('#1d5f63', '#0c2c33', '#7fc4c0'),
    2: ('#8a4c33', '#371a14', '#dca07e'),
    3: ('#4d3a86', '#1c1440', '#a996e0'),
}

# What there is in the place of any where one of the resources is purple.
NOT_PURPLE = {3: ('#716a60', '#211e1b', '#e0d8c8')}


def _hexagon(r, x=0.0, y=0.0):
    return [(x + r * math.cos(math.radians(30 + i * 60)), y + r * math.sin(math.radians(30 + i * 60))) for i in range(6)]


def _rounded(w, h, r, steps=8):
    line = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(steps + 1):
            a = math.radians(a0 + i * 90 / steps)
            line.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return line


# How large a cell is, from its middle to a corner, and how far they are apart
# across and down.
CELL = 0.15
ACROSS, DOWN = CELL * 1.86, CELL * 1.62


def back(tier):
    plate, deep, bare = PLATES[tier]
    body = paint(plate, rough=0.34, metal=0.35, coat=0.5)
    dark = paint(deep, rough=0.45, metal=0.2, coat=0.3)
    steel = metal(bare, 0.3)

    # The plate reaches the edge of the card, with a well in the middle of it.
    slab(_rounded(2.3, HIGH + 0.3, 0.2), 0.12, at=(0, 0, -0.12), mat=dark, round=0.01)
    slab(_rounded(2.3, HIGH + 0.3, 0.2), 0.12, mat=body, round=0.03, holes=[_rounded(1.66, HIGH - 0.34, 0.16)[::-1]])
    slab(_rounded(1.76, HIGH - 0.24, 0.2), 0.07, at=(0, 0, 0.09), mat=steel, round=0.025, holes=[_rounded(1.64, HIGH - 0.36, 0.15)[::-1]])

    # Cells fill the well, sinking towards its edge. As many as the tier are
    # lit, side by side in the middle.
    for row in range(-6, 7):
        for col in range(-4, 5):
            x, y = (col + (row % 2) / 2) * ACROSS, row * DOWN
            if tier % 2 == 0:
                x += ACROSS / 2
            if abs(x) > 0.9 or abs(y) > HIGH / 2 - 0.1:
                continue
            high = 0.05 + 0.08 * max(0, 1 - math.hypot(x, y * 0.72) / 0.95)
            if row == 0 and abs(x) < tier * ACROSS / 2:
                slab(_hexagon(CELL * 0.94, x, y), high + 0.02, mat=dark, round=0.014, segments=2)
                ball(CELL * 0.72, at=(x, y, high + 0.02), mat=paint('#ffffff', rough=0.1, coat=1, glow='#ffffff', power=0.8), scale=(1, 1, 0.45))
            else:
                slab(_hexagon(CELL * 0.94, x, y), high, mat=body, round=0.018, segments=2)


def lit_cell(r):
    """One cell of the board from close to, [r] from its middle to a corner,
    with the light of Ultraviolet round it, and some of the dark ones that it
    is among."""
    body = paint('#4634a0', rough=0.34, metal=0.35, coat=0.5)
    dark = paint('#160e38', rough=0.45, metal=0.2, coat=0.3)
    slab(_rounded(3.0, 3.0, 0.1), 0.1, at=(0, 0, -0.1), mat=dark, round=0.01)
    for row in range(-2, 3):
        for col in range(-2, 3):
            if (row, col) != (0, 0):
                x, y = (col + (row % 2) / 2) * r * 1.86, row * r * 1.62
                slab(_hexagon(r * 0.94, x, y), 0.14, mat=body, round=0.06, segments=5)
    slab(_hexagon(r), 0.12, mat=glow('#2fe0d2', 1.5), round=0.02, holes=[_hexagon(r * 0.88)[::-1]])
    slab(_hexagon(r * 0.955), 0.15, mat=glow('#dcfffb', 1.6), round=0.01, holes=[_hexagon(r * 0.925)[::-1]])


def stage():
    world('#7f8cc0', '#1a1e30', 0.5)
    # Low from the upper left, for every edge to be seen.
    area((-4.5, 5.0, 3.6), (0, 0, 0), 2.2, 520, '#fff6ec')
    area((4.5, -3.5, 3.0), (0, 0, 0), 3.0, 60, '#9fb0ff')
    camera((0, 0, 8), ortho=HIGH)
