#!/usr/bin/env python3
"""Screenshots of the original in the simulator (study only): a contact sheet of a scripted run.
Usage: shots.py OUT.png"""
import os
import sys
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from vcs import VCS  # noqa: E402

v = VCS()
script = [('-', 60), ('R', 4), ('-', 60), ('F', 120), ('r', 90), ('F+', 30), ('-', 120), ('l', 90), ('u', 60), ('F+', 30), ('-', 200), ('d', 90), ('F+', 30), ('-', 300)]
JOY = {'-': 0xFF, 'r': 0x7F, 'l': 0xBF, 'd': 0xDF, 'u': 0xEF}
shots = []
f = 0
for what, n in script:
    for i in range(n):
        v.swchb = 0x0A if what == 'R' else 0x0B
        v.swcha = JOY.get(what[0], 0xFF)
        v.fire = what.startswith('F')
        v.frame(max_cycles=3000000 if f == 0 else 200000)
        f += 1
        if f % 40 == 0:
            shots.append(v.image())
w, h = shots[0].size
cols = 6
S = Image.new('RGB', (cols * (w + 4), ((len(shots) + cols - 1) // cols) * (h + 4)), 'white')
for i, im in enumerate(shots):
    S.paste(im, ((i % cols) * (w + 4), (i // cols) * (h + 4)))
S.save(sys.argv[1])
print(len(shots), w, h)
