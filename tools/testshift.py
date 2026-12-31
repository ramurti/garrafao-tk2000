#!/usr/bin/env python3
"""Runs src/shift.s (MakeSprites, in build/garrafao.bin) in py65 and checks each of its 168
blocks (2 teams x 12 figures x 7 shifts) against tools/mksprites.py's shifted()."""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from py65.devices.mpu6502 import MPU  # noqa: E402
import mksprites as S  # noqa: E402

ROOT = os.path.join(HERE, '..')
lbl = {}
for line in open(os.path.join(ROOT, 'build/garrafao.lbl')):
    _, a, n = line.split()
    lbl[n.lstrip('.')] = int(a, 16)
mem = bytearray(0x10000)
code = open(os.path.join(ROOT, 'build/garrafao.bin'), 'rb').read()
mem[0x4000:0x4000 + len(code)] = code
cpu = MPU(memory=mem)
mem[0x1FF], mem[0x1FE] = 0x02, 0xFF
cpu.sp = 0xFD
cpu.pc = lbl['MakeSprites']
n = 0
while cpu.pc != 0x0300:
    cpu.step()
    n += 1
bad = 0
used = set()
for team in range(2):
    for f, rows in enumerate(S.FIGURES):
        for s in range(7):
            k = (team * 12 + f) * 7 + s
            a = mem[lbl['SprLo'] + k] | mem[lbl['SprHi'] + k] << 8
            m, p = S.shifted(S.team_rows([S.solid(r) for r in rows], team), s)
            want = bytes(sum(m, []) + sum(p, []))
            if bytes(mem[a:a + 144]) != want:
                bad += 1
            used.add(a >> 8)
            assert not (0x2000 <= a < 0x4000 or 0xA000 <= a < 0xC100 or 0xD000 <= a < 0xF000 or (0xC100 <= a < 0xD000 and a + 144 > 0xD000) or a + 144 > 0xFFF0), hex(a)
print(f'168 blocks, {bad} wrong; {n} instructions (~{n * 3.5 / 1e6:.1f} s); pages used: '
      f'{min(used):02X}xx..{max(used):02X}xx')
sys.exit(1 if bad else 0)
