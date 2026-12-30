#!/usr/bin/env python3
"""Checks the 6502 ball (src/ball.s, in build/garrafao.bin) against tools/ballmodel.py: random
shots (position, jump timing, random seed), then 150 frames of BallStep, every variable compared
after every frame. Also counts how the shots end (in, rim, miss).    testball.py [N]"""
import os
import random
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from py65.devices.mpu6502 import MPU  # noqa: E402
import ballmodel as M  # noqa: E402

ROOT = os.path.join(HERE, '..')
lbl = {}
for line in open(os.path.join(ROOT, 'build/garrafao.lbl')):
    _, a, n = line.split()
    lbl[n.lstrip('.')] = int(a, 16)
mem = bytearray(0x10000)
code = open(os.path.join(ROOT, 'build/garrafao.bin'), 'rb').read()
mem[0x4000:0x4000 + len(code)] = code
cpu = MPU(memory=mem)


def call(name):
    cpu.sp = 0xFF
    mem[0x1FF], mem[0x1FE] = 0x02, 0xFF          # rts -> $0300
    cpu.sp = 0xFD
    cpu.pc = lbl[name]
    n = 0
    while cpu.pc != 0x0300:
        cpu.step()
        n += 1
        assert n < 200000, name
    return n


def put16(lo, v):
    mem[lbl[lo]] = v & 0xFF
    mem[lbl[lo] + 1] = (v >> 8) & 0xFF


def get16(lo):
    return mem[lbl[lo]] | mem[lbl[lo] + 1] << 8


def compare(st, f):
    asm = {'x': get16('bxl'), 'd': get16('bdl'), 'z': M.s16(get16('bzl')), 'vx': M.s16(get16('vxl')),
           'vd': M.s16(get16('vdl')), 'vz': M.s16(get16('vzl')), 'bstate': mem[lbl['bstate']],
           'flight': mem[lbl['flight']], 'scored': mem[lbl['scored']], 'rnd': get16('rnd'),
           'hoop': mem[lbl['hoop']], 'goal': mem[lbl['goal']]}
    mod = {k: st[k] for k in asm}
    mod['x'] &= 0xFFFF
    mod['d'] &= 0xFFFF
    if asm != mod:
        print('frame', f, 'differs:', {k: (asm[k], mod[k]) for k in asm if asm[k] != mod[k]})
        return False
    return True


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    R = random.Random(1)
    ends = {'in': 0, 'rim+in': 0, 'miss': 0}
    hoops = [0, 0]
    bad = 0
    maxcyc = 0
    for case in range(n):
        bx = R.randrange(0, 130)
        bd = R.randrange(68, 187)
        pz = R.randrange(0, 15)
        pjump = R.randrange(1, 21)
        seed = R.randrange(1, 65536)
        hoop = case & 1
        pts = R.choice((2, 3))
        st = {'x': bx << 8, 'd': bd << 8, 'z': (pz + 25) << 8, 'bx': bx, 'bd': bd, 'bz': pz + 25,
              'rnd': seed, 'points': [0, 0], 'thump': 0, 'hoop': hoop, 'goal': 0,
              'shotpts': pts}
        for k, v in (('bxl', 0), ('bx', bx), ('bdl', 0), ('bd', bd), ('bzl', 0), ('bz', pz + 25),
                     ('rnd', seed & 0xFF), ('rnd+1', seed >> 8), ('frames', 0), ('pjump', pjump), ('scoreH', 0), ('scoreV', 0),
                     ('hoop', hoop), ('goal', 0), ('shotpts', pts)):
            mem[lbl[k.split('+')[0]] + (1 if '+' in k else 0)] = v
        call('Shoot')
        M.shoot(st, pjump)
        if not compare(st, 'shoot'):
            bad += 1
            continue
        rimhit = False
        for f in range(150):
            pre = st['bstate']
            maxcyc = max(maxcyc, call('BallStep'))
            M.ball_step(st)
            if pre == M.BFLY and st['bstate'] == M.BFREE and not st['scored'] and st['vz'] > 0 and st['flight'] == 0:
                rimhit = rimhit or (abs(M.s16(st['vx'])) == 0x60 or abs(st['vd']) == 0x40)
            if not compare(st, f):
                bad += 1
                break
        if [mem[lbl['scoreH']], mem[lbl['scoreV']]] != st['points']:
            print('score differs', mem[lbl['scoreH']], mem[lbl['scoreV']], st['points'])
            bad += 1
        hoops[hoop] += 1 if st['scored'] else 0
        if st['scored']:
            ends['rim+in' if rimhit else 'in'] += 1
        else:
            ends['miss'] += 1
    print(f'{n} shots (both hoops), {bad} differences; ends: {ends}; in per hoop: {hoops}; BallStep at most {maxcyc} instructions')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
