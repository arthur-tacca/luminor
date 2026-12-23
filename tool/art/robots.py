"""The robots: twelve of them, head and shoulders, looking out of the picture.

A robot faces -y, with x to the right as it is seen and z up. Its eyes are
about at z = 0.75. Whatever matters is within a circle of [ACROSS] units, as
that is how an avatar is shown.
"""
import math
from kit import *

# How much of a robot an avatar shows, and how much of it there is a picture of.
ACROSS = 2.64
FRAME = 3.3


def lamp(colour, hot=0.15):
    """Lit, but not so bright that its colour is lost. What light spills from
    it is added when the picture is finished."""
    return glow(colour, 1 + hot)


def eye(at, r=0.2, colour='#7fe9ff', ringed='#2a3046', look=(0, 0)):
    """A round lens with a light in it."""
    x, y, z = at
    parts = [
        rod(r * 1.28, 0.14, at=(x, y, z), mat=metal(ringed, 0.3), turn=(90, 0, 0), round=0.03),
        ball(r * 1.05, at=(x, y - 0.02, z), mat=paint('#05070d', rough=0.05, coat=1.0), scale=(1, 0.62, 1)),
        ball(r * 0.7, at=(x + look[0], y - 0.02 - r * 0.2, z + look[1]), mat=lamp(colour), scale=(1, 0.82, 1)),
        ball(r * 0.17, at=(x + look[0] - r * 0.28, y - r * 0.8, z + look[1] + r * 0.32), mat=glow('#ffffff', 6)),
    ]
    return parts


def bar(at, size, colour, hot=0.15):
    return box(size, at=at, mat=lamp(colour, hot), round=0.05)


def neck(z=-0.12, r=0.26, colour='#2b2f42'):
    return [ring(r, 0.075, at=(0, 0, z - i * 0.12), mat=paint(colour, rough=0.55, coat=0.1)) for i in range(4)] + [
        rod(r, 0.6, at=(0, 0, z - 0.15), mat=paint('#0d0f18', rough=0.6, coat=0))]


def shoulders(colour, trim, width=1.0, z=-0.78, joint='#3a415a', chest=None):
    p = paint(colour, rough=0.3)
    parts = [ball(0.86, at=(0, 0.05, z - 0.25), mat=p, scale=(width, 0.7, 0.85))]
    for s in (-1, 1):
        parts.append(ball(0.36, at=(s * 1.0 * width, 0.05, z - 0.12), mat=paint(trim, rough=0.3)))
        parts.append(ring(0.3, 0.05, at=(s * 0.82 * width, 0.03, z - 0.1), mat=metal(joint), turn=(0, 90, 0)))
    if chest:
        parts.append(rod(0.2, 0.12, at=(0, -0.58, z - 0.12), mat=metal(joint), turn=(82, 0, 0), round=0.03))
        parts.append(ball(0.15, at=(0, -0.62, z - 0.12), mat=lamp(chest), scale=(1, 0.5, 1)))
    return parts


def bolt(at, r=0.12, colour='#8d96a8', turn=(0, 90, 0), depth=0.16):
    return rod(r, depth, at=at, mat=metal(colour), turn=turn, round=0.03, sides=6)


# ---- the twelve

def pip():
    """A ball with one great eye."""
    c = paint('#f07a2a', rough=0.25)
    ball(0.86, at=(0, 0, 0.72), mat=c, scale=(1, 0.95, 0.95))
    ring(0.845, 0.03, at=(0, 0, 0.72), mat=paint('#7a3410', rough=0.5, coat=0.1), turn=(0, 0, 0))
    rod(0.52, 0.2, at=(0, -0.72, 0.78), mat=paint('#fff0dc', rough=0.3), turn=(90, 0, 0), round=0.06)
    eye((0, -0.84, 0.78), 0.33, '#8af1ff', look=(0.03, 0.03))
    for s in (-1, 1):
        rod(0.24, 0.16, at=(s * 0.86, 0, 0.72), mat=paint('#fff0dc', rough=0.3), turn=(0, 90, 0), round=0.05)
        rod(0.12, 0.24, at=(s * 0.88, 0, 0.72), mat=metal('#5a6380'), turn=(0, 90, 0), round=0.03)
    tube([(0.12, 0, 1.46), (0.13, 0, 1.58), (0.22, 0, 1.68)], 0.028, metal('#aab2c6'))
    ball(0.09, at=(0.23, 0, 1.7), mat=lamp('#ffd36a'))
    neck()
    shoulders('#f07a2a', '#fff0dc', chest='#8af1ff')


def tin():
    """A tin box with a grille for a mouth."""
    c = paint('#3fb8a5', rough=0.28)
    box((1.5, 1.2, 1.25), at=(0, 0, 0.72), mat=c, round=0.2)
    box((1.24, 0.1, 0.52), at=(0, -0.6, 0.92), mat=paint('#0c1420', rough=0.12, coat=1), round=0.12)
    for s in (-1, 1):
        eye((s * 0.3, -0.63, 0.92), 0.17, '#ffd76a', ringed='#1b2233')
        rod(0.21, 0.14, at=(s * 0.8, 0, 0.75), mat=paint('#e9f4ee', rough=0.3), turn=(0, 90, 0), round=0.04)
        bolt((s * 0.9, 0, 0.75), 0.11)
    for i in range(5):
        box((0.075, 0.08, 0.22), at=((i - 2) * 0.15, -0.6, 0.36), mat=paint('#0c1420', rough=0.4), round=0.03)
    rod(0.16, 0.08, at=(0, 0, 1.38), mat=metal('#8d96a8'), round=0.02)
    rod(0.028, 0.24, at=(0, 0, 1.5), mat=metal('#8d96a8'))
    ball(0.1, at=(0, 0, 1.65), mat=lamp('#ff7f6a'))
    neck()
    shoulders('#3fb8a5', '#e9f4ee', chest='#ffd76a')


def telly():
    """A television with its aerials out."""
    c = paint('#e8c48a', rough=0.35)
    box((1.72, 1.1, 1.32), at=(0, 0.05, 0.72), mat=c, round=0.24)
    box((1.36, 0.12, 0.98), at=(-0.06, -0.5, 0.75), mat=paint('#5b3a24', rough=0.4), round=0.16)
    box((1.18, 0.12, 0.8), at=(-0.06, -0.54, 0.75), mat=paint('#04140f', rough=0.06, coat=1, glow='#0a3a30', power=0.5), round=0.16)
    g = lamp('#7dffcf')
    px = 0.085
    for (x, z) in [(-3, 2), (-3, 1), (-2, 2), (-2, 1), (2, 2), (2, 1), (1, 2), (1, 1),
                   (-3, -1), (-2, -2), (-1, -2), (0, -2), (1, -2), (2, -1)]:
        box((px * 0.94, 0.04, px * 0.94), at=(-0.02 + x * px, -0.62, 0.77 + z * px), mat=g, round=0.012)
    for k in range(2):
        rod(0.055, 0.1, at=(0.72, -0.5, 0.95 - k * 0.2), mat=metal('#8d96a8'), turn=(90, 0, 0), round=0.02)
    for s in (-1, 1):
        rod(0.024, 0.5, at=(s * 0.24, 0.05, 1.5), mat=metal('#c4cadb'), turn=(0, s * 35, 0))
        ball(0.06, at=(s * 0.385, 0.05, 1.71), mat=metal('#e4e8f4'))
    ball(0.17, at=(0, 0.05, 1.38), mat=paint('#5b3a24', rough=0.4))
    neck()
    shoulders('#e8c48a', '#5b3a24', chest='#7dffcf')


def kit():
    """A cat, with lights in its ears."""
    c = paint('#4a4f68', rough=0.25)
    ball(0.84, at=(0, 0, 0.7), mat=c, scale=(1.05, 0.9, 0.88))
    ball(0.7, at=(0, -0.26, 0.7), mat=paint('#0a0b14', rough=0.05, coat=1), scale=(1.08, 0.86, 0.74))
    for s in (-1, 1):
        rod(0.36, 0.58, at=(s * 0.51, 0.02, 1.36), mat=c, turn=(0, s * 17, 0), top=0.03, sides=4, round=0.05)
        rod(0.2, 0.34, at=(s * 0.5, -0.17, 1.29), mat=lamp('#ff8ad8'), turn=(6, s * 17, 0), top=0.02, sides=4, round=0.02)
        ball(0.17, at=(s * 0.31, -0.81, 0.8), mat=lamp('#ff9be0'), scale=(0.85, 0.3, 1.18), turn=(0, s * -10, 0))
        ball(0.05, at=(s * 0.31, -0.87, 0.8), mat=paint('#0a0b14', rough=0.1), scale=(0.8, 0.5, 2.6))
        for k in range(3):
            box((0.3, 0.02, 0.022), at=(s * 0.62, -0.72, 0.52 - k * 0.07 + 0.05), mat=lamp('#ffd0f0'), turn=(0, s * (8 - k * 9), s * 28), round=0.01)
    ball(0.055, at=(0, -0.86, 0.6), mat=lamp('#ffd0f0'), scale=(1.3, 0.6, 0.8))
    tube([(-0.12, -0.84, 0.49), (-0.06, -0.86, 0.45), (0, -0.86, 0.5), (0.06, -0.86, 0.45), (0.12, -0.84, 0.49)], 0.014, lamp('#ffd0f0'))
    neck()
    shoulders('#4a4f68', '#e58ac8', chest='#ff9be0')


def cosmo():
    """An astronaut with nobody inside."""
    c = paint('#eef1fa', rough=0.3)
    ball(0.92, at=(0, 0, 0.72), mat=c, scale=(1, 0.95, 0.96))
    ball(0.76, at=(0, -0.27, 0.72), mat=paint('#0a1030', rough=0.04, coat=1), scale=(1.02, 0.88, 0.82))
    ring(0.7, 0.07, at=(0, -0.43, 0.72), mat=paint('#ff9a4a', rough=0.3), turn=(90, 0, 0))
    for s in (-1, 1):
        tube([(s * 0.3 - 0.13, -0.87, 0.76), (s * 0.3 - 0.07, -0.91, 0.86), (s * 0.3 + 0.07, -0.91, 0.86), (s * 0.3 + 0.13, -0.87, 0.76)], 0.042, lamp('#a9c8ff'))
        rod(0.27, 0.2, at=(s * 0.9, 0.02, 0.72), mat=paint('#ff9a4a', rough=0.3), turn=(0, 90, 0), round=0.05)
        rod(0.15, 0.27, at=(s * 0.92, 0.02, 0.72), mat=metal('#8d96a8'), turn=(0, 90, 0), round=0.03)
    tube([(-0.13, -0.93, 0.56), (-0.06, -0.94, 0.51), (0.06, -0.94, 0.51), (0.13, -0.93, 0.56)], 0.03, lamp('#a9c8ff'))
    rod(0.025, 0.4, at=(0.92, 0.02, 1.15), mat=metal('#c4cadb'))
    ball(0.07, at=(0.92, 0.02, 1.37), mat=lamp('#ff9a4a'))
    ring(0.62, 0.11, at=(0, 0, -0.12), mat=metal('#8d96a8'))
    shoulders('#eef1fa', '#ff9a4a', width=1.05, chest='#a9c8ff')


def brick():
    """A great heavy one with a slit to see through."""
    c = paint('#a2503a', rough=0.42, coat=0.3)
    d = paint('#5c2a20', rough=0.5, coat=0.2)
    box((1.55, 1.2, 0.95), at=(0, 0, 0.88), mat=c, round=0.14)
    box((1.78, 1.32, 0.52), at=(0, -0.02, 0.32), mat=d, round=0.14)
    box((1.36, 0.16, 0.3), at=(0, -0.58, 0.92), mat=paint('#0a0b10', rough=0.1, coat=1), round=0.09)
    bar((-0.12, -0.68, 0.92), (0.62, 0.06, 0.11), '#ffb03a')
    bar((0.42, -0.68, 0.92), (0.16, 0.06, 0.11), '#ffb03a', -0.4)
    for i in range(4):
        box((0.2, 0.1, 0.24), at=((i - 1.5) * 0.3, -0.68, 0.3), mat=metal('#8d8a94', 0.35), round=0.04)
    box((0.3, 1.0, 0.16), at=(0, 0, 1.42), mat=d, round=0.05)
    for s in (-1, 1):
        rod(0.085, 0.38, at=(s * 0.52, 0.25, 1.44), mat=metal('#6d6a74', 0.35), round=0.02)
        rod(0.06, 0.02, at=(s * 0.52, 0.25, 1.64), mat=lamp('#ff8a3a'))
        bolt((s * 0.84, -0.1, 0.92), 0.13, '#8d8a94')
        bolt((s * 0.62, -0.62, 1.22), 0.05, '#c0bcc8', turn=(90, 0, 0), depth=0.06)
    neck(r=0.36)
    shoulders('#a2503a', '#5c2a20', width=1.2)


def lumi():
    """A glass dome with a small sun in it."""
    base = paint('#46608a', rough=0.28)
    lathe([(0.0, 0.12), (0.62, 0.12), (0.8, 0.2), (0.84, 0.34), (0.8, 0.46), (0.7, 0.5), (0.0, 0.5)], mat=base)
    ring(0.76, 0.05, at=(0, 0, 0.5), mat=metal('#c4cadb'))
    dome = [(math.cos(a) * 0.74, 0.62 + math.sin(a) * 0.92) for a in [i * math.pi / 2 / 24 for i in range(25)]]
    shell = lathe([(0.74, 0.5)] + dome, mat=glass('#dff2ff', 0.0, 1.12))
    ball(0.27, at=(0, 0, 0.98), mat=lamp('#fff3c4'))
    ring(0.42, 0.02, at=(0, 0, 0.98), mat=lamp('#ffd98a'), turn=(68, 12, 0))
    ring(0.5, 0.014, at=(0, 0, 0.98), mat=lamp('#ffc46a'), turn=(110, -20, 0))
    rod(0.05, 0.36, at=(0, 0, 0.66), mat=metal('#aab2c6'))
    for s in (-1, 1):
        eye((s * 0.3, -0.74, 0.32), 0.13, '#fff0b8')
    neck(z=-0.02)
    shoulders('#46608a', '#c4cadb', chest='#ffe9a0')


def buzz():
    """A bee, or near enough."""
    c = paint('#c7d23c', rough=0.3)
    d = paint('#23262e', rough=0.3)
    ball(0.78, at=(0, 0, 0.68), mat=c, scale=(1.0, 0.9, 0.92))
    ball(0.795, at=(0, 0.05, 0.68), mat=d, scale=(0.36, 0.9, 0.925))
    for s in (-1, 1):
        ball(0.36, at=(s * 0.46, -0.45, 0.8), mat=paint('#1a0f2a', rough=0.04, coat=1), scale=(0.82, 0.62, 1.12), turn=(0, s * 14, s * 24))
        for (dx, dz) in [(0, 0), (0.13, 0.1), (-0.13, 0.1), (0, 0.21), (0.13, -0.1), (-0.13, -0.1), (0, -0.21)]:
            ball(0.05, at=(s * 0.47 + dx * 0.9, -0.655 + abs(dx) * 0.16 + abs(dz) * 0.1, 0.8 + dz), mat=lamp('#c98aff'), scale=(1, 0.6, 1))
        tube([(s * 0.18, -0.2, 1.3), (s * 0.24, -0.36, 1.52), (s * 0.42, -0.5, 1.64)], 0.03, d)
        ball(0.09, at=(s * 0.44, -0.51, 1.66), mat=lamp('#e9ff7a'))
        o = ball(0.62, at=(s * 1.06, 0.55, 0.62), mat=paint('#cfe6ff', rough=0.1, coat=1, clear=0.75), scale=(1.0, 0.05, 0.42), turn=(0, s * -38, 0))
    tube([(-0.16, -0.72, 0.38), (-0.08, -0.75, 0.32), (0.08, -0.75, 0.32), (0.16, -0.72, 0.38)], 0.025, lamp('#e9ff7a'))
    neck()
    shoulders('#23262e', '#c7d23c', width=0.92, chest='#c98aff')


def hoot():
    """An owl, all eyes."""
    c = paint('#b87a4a', rough=0.3, metal=0.55)
    d = paint('#5a3a2a', rough=0.4, metal=0.4)
    ball(0.88, at=(0, 0, 0.7), mat=c, scale=(1.02, 0.86, 0.94))
    for s in (-1, 1):
        rod(0.42, 0.18, at=(s * 0.4, -0.62, 0.86), mat=metal('#e0b48a', 0.25), turn=(90, 0, s * 8), round=0.05)
        eye((s * 0.4, -0.72, 0.86), 0.27, '#8dffb8', ringed='#4a2f22', look=(s * -0.02, 0))
        rod(0.2, 0.46, at=(s * 0.57, 0, 1.43), mat=d, turn=(0, s * 24, 0), top=0.02, sides=4, round=0.03)
        for k in range(3):
            box((0.3, 0.06, 0.15), at=(s * (0.62 - k * 0.05), -0.62 + k * 0.02, 0.3 - k * 0.12), mat=d, round=0.05, turn=(0, s * 24, s * 30))
    rod(0.13, 0.3, at=(0, -0.86, 0.6), mat=metal('#ffb84a', 0.2), turn=(155, 0, 0), top=0.01, sides=4, round=0.02)
    neck()
    shoulders('#b87a4a', '#5a3a2a')


def pup():
    """A dog. A good one."""
    c = paint('#d7dbe6', rough=0.28)
    d = paint('#4f7a8c', rough=0.3)
    box((1.3, 1.1, 1.05), at=(0, 0, 0.8), mat=c, round=0.3)
    box((0.7, 0.6, 0.46), at=(0, -0.72, 0.52), mat=d, round=0.18)
    ball(0.14, at=(0, -1.03, 0.66), mat=paint('#0b0c12', rough=0.08, coat=1), scale=(1.3, 0.8, 0.9))
    box((0.24, 0.3, 0.08), at=(0, -0.9, 0.27), mat=paint('#ff7aa0', rough=0.3), round=0.04, turn=(24, 0, 0))
    eye((-0.32, -0.55, 0.98), 0.17, '#7fe9ff')
    rod(0.27, 0.05, at=(0.32, -0.54, 0.98), mat=d, turn=(90, 0, 0), round=0.02)
    eye((0.32, -0.57, 0.98), 0.17, '#7fe9ff')
    for s in (-1, 1):
        box((0.2, 0.5, 0.86), at=(s * 0.78, 0.05, 0.8), mat=d, round=0.1, turn=(0, s * -16, 0))
        bolt((s * 0.7, 0.05, 1.18), 0.12)
    rod(0.03, 0.2, at=(0, 0, 1.4), mat=metal('#8d96a8'))
    ball(0.07, at=(0, 0, 1.53), mat=lamp('#ff7aa0'))
    neck()
    ring(0.42, 0.09, at=(0, 0, -0.3), mat=paint('#ff7aa0', rough=0.3))
    shoulders('#d7dbe6', '#4f7a8c', chest='#7fe9ff')


def regina():
    """A queen: a mask, and a crown of lights."""
    c = paint('#e6a0b4', rough=0.22, metal=0.5)
    d = paint('#6a2f52', rough=0.3, metal=0.3)
    ball(0.7, at=(0, 0, 0.7), mat=d, scale=(1.02, 0.95, 1.16))
    ball(0.62, at=(0, -0.2, 0.66), mat=c, scale=(1.0, 0.92, 1.24))
    for s in (-1, 1):
        ball(0.14, at=(s * 0.25, -0.72, 0.8), mat=paint('#12060e', rough=0.05, coat=1), scale=(1.35, 0.4, 0.72), turn=(0, s * -14, s * 14))
        ball(0.085, at=(s * 0.25, -0.765, 0.8), mat=lamp('#ffe0a0'), scale=(1.5, 0.4, 0.62), turn=(0, s * -14, s * 14))
        ball(0.1, at=(s * 0.74, -0.02, 0.52), mat=lamp('#ff9ad0'))
        rod(0.02, 0.2, at=(s * 0.74, -0.02, 0.66), mat=metal('#f0c8a0'))
    ball(0.075, at=(0, -0.79, 0.4), mat=lamp('#ff7ab0'), scale=(1.5, 0.5, 0.55))
    box((0.03, 0.05, 0.34), at=(0, -0.79, 0.68), mat=metal('#f3c9d6', 0.2), round=0.012)
    ring(0.6, 0.06, at=(0, 0, 1.17), mat=metal('#f0c8a0', 0.18), turn=(-10, 0, 0))
    for i in range(7):
        a = math.radians(-90 + (i - 3) * 27)
        h = 0.31 if i == 3 else 0.28 if i % 2 else 0.2
        x, y = 0.6 * math.cos(a), 0.6 * math.sin(a)
        rod(0.06, h, at=(x, y, 1.27 + h / 2 - y * 0.15), mat=metal('#f0c8a0', 0.18), top=0.02)
        ball(0.065 if i != 3 else 0.09, at=(x, y, 1.29 + h - y * 0.15), mat=lamp('#ffe0a0'))
    for i in range(5):
        ring(0.24 + i * 0.012, 0.045, at=(0, 0, -0.1 - i * 0.1), mat=metal('#f0c8a0', 0.18))
    shoulders('#6a2f52', '#e6a0b4', width=0.94, chest='#ff9ad0')


def octo():
    """Something from the deep, or from very far up."""
    c = paint('#8a5fd0', rough=0.22)
    d = paint('#4a2f86', rough=0.3)
    ball(0.88, at=(0, 0, 0.92), mat=c, scale=(1.0, 0.92, 0.9))
    lathe([(0.0, 0.3), (0.86, 0.36), (0.94, 0.46), (0.9, 0.58), (0.84, 0.62)], mat=d)
    eye((0, -0.76, 1.12), 0.2, '#ffe27a')
    for s in (-1, 1):
        eye((s * 0.46, -0.66, 0.92), 0.15, '#ffe27a')
        ball(0.07, at=(s * 0.5, -0.2, 1.62), mat=lamp('#7affea'))
    for i in range(9):
        a = math.radians(180 + i * 180 / 8)
        x, y = math.cos(a), math.sin(a)
        w = 0.13 * (1 if i % 2 else -1)
        tube([(0.6 * x, 0.6 * y, 0.4), (0.78 * x + w, 0.8 * y, 0.05), (0.7 * x - w, 0.86 * y, -0.35), (0.98 * x + w, 0.9 * y, -0.75), (0.9 * x, 0.9 * y, -1.3)],
             0.105, c if i % 2 else d)
        ball(0.05, at=(0.80 * x + w * 0.6, 0.80 * y - 0.1, 0.02), mat=lamp('#7affea'))


ROBOTS = [pip, tin, telly, kit, cosmo, brick, lumi, buzz, hoot, pup, regina, octo]


def stage():
    world('#59658f', '#0c0e1a', 0.6)
    area((-3.4, -4.2, 4.6), (0, 0, 0.5), 2.6, 420, '#fff4e6')
    area((4.2, -3.0, 1.6), (0, 0, 0.5), 3.0, 110, '#9fb6ff')
    # From behind, on both sides, to lift the robot off its ground.
    area((3.2, 3.0, 2.6), (0, 0, 0.6), 2.0, 420, '#a07bff')
    area((-3.4, 3.0, 1.8), (0, 0, 0.6), 2.0, 260, '#62d8ff')
    camera((0, -9.5, 1.25), (0, 0, 0.53), lens=36 * 9.53 / FRAME)
