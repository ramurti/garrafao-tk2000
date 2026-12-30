#!/usr/bin/env python3
"""The court (layout A, tools/mockup.py, without players or score) as the 8K hi-res page
($2000 layout), LZ packed for src/main.s:  mkcourt.py OUT.lz [OUT.png]"""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mockup import option_a  # noqa: E402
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
print(f'{sys.argv[1]}: {len(packed)} bytes (8192 unpacked)')
