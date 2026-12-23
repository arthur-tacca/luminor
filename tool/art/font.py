"""Makes the letters of the Starlight look out of Exo 2, which is free to use
under the licence that lies beside them.

    pip install fonttools
    python tool/art/font.py <Exo2[wght].ttf>

The original is https://github.com/google/fonts/tree/main/ofl/exo2. Only its
extra bold weight is kept, and only the letters that names in the Latin
alphabet are written with. Its line is moved as well, so that figures and
capitals stand in the middle of it: they are written on small round things,
where anything else is seen at once.
"""
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'looks', 'starlight', 'exo2-extrabold.ttf')

font = instancer.instantiateVariableFont(TTFont(sys.argv[1]), {'wght': 800})

options = subset.Options()
options.layout_features = ['kern', 'mark', 'mkmk', 'ccmp', 'locl']
options.name_IDs = ['*']
options.hinting = False
letters = subset.Subsetter(options)
letters.populate(unicodes=[*range(0x20, 0x7F), *range(0xA0, 0x180), 0x218, 0x219, 0x21A, 0x21B, 0x1E9E,
                           *range(0x2010, 0x2027), 0x2039, 0x203A, 0x20AC, 0x2212])
letters.subset(font)

em = font['head'].unitsPerEm
line = font['hhea']
high = line.ascent - line.descent
middle = font['OS/2'].sCapHeight / 2
line.ascent, line.descent = round(middle + high / 2), round(middle - high / 2)
font['OS/2'].sTypoAscender, font['OS/2'].sTypoDescender = line.ascent, line.descent
font['OS/2'].usWeightClass = 800
font.save(OUT)
print(f'{len(font.getBestCmap())} letters, {os.path.getsize(OUT)} bytes, the line from {line.descent / em} to {line.ascent / em}')
