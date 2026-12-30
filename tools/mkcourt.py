#!/usr/bin/env python3
"""The court (layout A, tools/mockup.py, without players or score; with the 3-point lines, whose
shape also goes to build/three.inc) as the 8K hi-res page
($2000 layout), LZ packed for src/main.s:  mkcourt.py OUT.lz [OUT.png]"""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mockup import option_a, three_hw, HOOPFX, RIMROW  # noqa: E402
from tkimg import render  # noqa: E402
from lz import compress  # noqa: E402

rows = option_a(players=False, score=False).encode()
page = bytearray(8192)
for y, row in enumerate(rows):
    a = ((y & 7) << 10) + ((y & 0x38) << 4) + (y >> 6) * 40
    page[a:a + 40] = bytes(row)
packed = compress(bytes(page))
open(sys.argv[1], 'wb').write(packed)
if len(sys.argv) > 2:
    render(rows).resize((560, 384)).save(sys.argv[2])
# the 3-point line for src/players.s: the distance from each rim's floor point, per depth
inc = os.path.join(os.path.dirname(sys.argv[1]), 'three.inc')
with open(inc, 'w') as f:
    f.write('; made by tools/mkcourt.py: the 3-point line (the same one drawn on the court)\n')
    f.write(f'HOOPFX0 = {HOOPFX[0]}\nHOOPFX1 = {HOOPFX[1]}\nRIMROW = {RIMROW}\n')
    f.write('ThreeHW:                ; |depth - RIMROW| 0..63: pairs along the court\n')
    for i in range(0, 64, 16):
        f.write('        .byte   ' + ','.join(str(three_hw(d)) for d in range(i, i + 16)) + '\n')
print(f'{sys.argv[1]}: {len(packed)} bytes (8192 unpacked)')
