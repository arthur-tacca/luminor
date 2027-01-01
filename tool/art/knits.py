"""The backs of Homespun's cards: knitted, with a pattern of its own for each
tier in a paler wool, and as many buttons as the tier.

Each lies in the plane, two units wide, seen from straight above.
"""
from buttons import _circle
from cloth import *
from kit import *

HIGH = 2 * 1.39

# The wool, the paler one of the pattern, and the buttons with their thread.
# None of them is the colour of a resource.
WOOLS = {
    1: ('#6f9f9a', '#a9cbc4', '#f3ead6', '#4c7a75'),
    2: ('#b07a55', '#d6ab86', '#f3ead6', '#7f5233'),
    3: ('#7d5c86', '#aa8bb2', '#f3ead6', '#573d60'),
}

# How wide a stitch is, and how high.
WIDE, UP = 0.118, 0.1


def _pattern(tier, col, row):
    """Whether a stitch is of the paler wool. The patterns go in bands across
    the top and the foot, and leave the middle to the buttons."""
    far = abs(row) - 6
    if far < 0:
        return False
    if tier == 1:
        # Waves.
        return far in (0, 9) or (2 <= far <= 7 and (abs((col % 8) - 4) + far - 2) % 4 == 0)
    if tier == 2:
        # Diamonds.
        d = abs((col + 4) % 8 - 4) + abs(far - 5)
        return far in (0, 10) or d in (4, 1, 0)
    # Stars, without the line that the others have: three buttons lie where that would be.
    x, y = abs(col % 8 - 4), abs(far - 5)
    return max(x, y) <= 3 and (x == y or x == 0 or y == 0)


def back(tier):
    main, pale, plain, cotton = WOOLS[tier]
    of_main, of_pale = yarn(main), yarn(pale)
    slab([(-1.3, -1.7), (1.3, -1.7), (1.3, 1.7), (-1.3, 1.7)], 0.05, at=(0, 0, -0.06), mat=felt(main), round=0.01)
    knitted(9, 15, WIDE, UP, lambda x, y: True, lambda col, row: of_pale if _pattern(tier, col, row) else of_main, thick=0.03)
    # The buttons are one above another in the left half, which is what is seen of a back in a
    # draw pile. The patterns are the same on either side of the stitches that they are on.
    for i in range(tier):
        plain_button(-4 * WIDE, (i - (tier - 1) / 2) * 0.5, 0.2, plain, cotton)


def plain_button(x, y, r, colour, cotton, lift=0.03):
    """Round, with four holes, and nothing to do with any resource."""
    spots = [(0.3 * r * a, 0.3 * r * b) for a, b in ((-1, -1), (1, 1), (-1, 1), (1, -1))]
    mat = plastic(colour, rough=0.18)
    parts = [
        slab(_circle(0, 0, r * 0.92, 48), 0.3 * r, mat=mat, round=0.05 * r, holes=[_circle(a, b, 0.12 * r, 14)[::-1] for a, b in spots]),
        slab(_circle(0, 0, r, 64), 0.5 * r, mat=mat, round=0.16 * r, holes=[_circle(0, 0, r * 0.72, 64)[::-1]], segments=6),
        slab(_circle(0, 0, r * 0.8, 32), 0.02 * r, mat=paint('#2a1d14', rough=1, coat=0), round=0.002 * r),
    ]
    for a, b in ((0, 1), (2, 3)):
        (x1, y1), (x2, y2) = spots[a], spots[b]
        parts += twine([(x1, y1, 0.16 * r), (x1 * 0.6, y1 * 0.6, 0.4 * r), (x2 * 0.6, y2 * 0.6, 0.4 * r), (x2, y2, 0.16 * r)], 0.085 * r, thread(cotton))
    return group(parts, at=(x, y, lift), turn=(0, 0, 14))


def stage():
    world('#ffffff', '#d8c4a4', 0.7)
    area((-3.2, 4.2, 5), (0, 0, 0), 2.0, 300, '#fff4e2')
    area((4, -2, 4), (0, 0, 0), 3, 26, '#cfe0ff')
    camera((0, 0, 8), ortho=HIGH)
