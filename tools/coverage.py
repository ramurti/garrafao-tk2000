#!/usr/bin/env python3
"""Instructions the original runs (build/coverage.json) in random play: for tools/dis2600.py."""
import json, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from vcs import VCS  # noqa: E402
seen = set()
for seed in range(3):
    v = VCS()
    r = random.Random(seed)
    ostep = v.step
    def step():
        seen.add(v.mpu.pc)
        ostep()
    v.step = step
    joy, left = 0xFF, 0
    for f in range(2500):
        if left <= 0:
            joy, left = r.choice((0xFF, 0x7F, 0xBF, 0xDF, 0xEF, 0x5F, 0x9F, 0x6F, 0xAF)), r.choice((10, 40, 120))
        left -= 1
        v.swcha = joy
        v.fire = r.random() < 0.08
        v.swchb = 0x0A if f in (30, 31, 32, 33) else (0x09 if f in range(5, 9) and seed == 2 else 0x0B)
        v.frame(max_cycles=3000000 if f == 0 else 200000)
json.dump(sorted(seen), open(os.path.join(HERE, '..', 'build', 'coverage.json'), 'w'))
print(len(seen))
