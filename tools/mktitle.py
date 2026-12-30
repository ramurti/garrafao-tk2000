#!/usr/bin/env python3
"""Garrafão's title screen (our own art): the name in big letters, a player of the cyan team
jumping to shoot over a red defender, the ball's arc to the hoop, and on the floor the old
bottle-shaped lane that gives the game its name. As ca65 data for src/main.s:
    mktitle.py OUT.inc [PREVIEW.png]
  TitleLz: the whole page ($2000 layout), LZ packed (src/main.s Unlz)"""
import math
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402
from tkimg import Pairs, render  # noqa: E402
from font import text, width  # noqa: E402
from lz import compress  # noqa: E402
from mksprites import JUMP, BALL  # noqa: E402
from mktext import page_bytes, emit  # noqa: E402

FLOOR = 138                 # the far side of the floor


def big(p, x, y, rows, pal, k):
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != '.':
                p.rect(x + k * i, y + k * j, x + k * (i + 1), y + k * (j + 1), pal.get(ch, ch))


def title():
    p = Pairs('K')
    name = 'GARRAFÃO'
    tw = width(name, 3)
    x0 = (140 - tw) // 2
    text(p, x0, 12, name, 'W', 3)
    p.rect(x0, 36, x0 + tw, 38, 'R')
    sub = 'BASQUETE NO TK2000'
    text(p, (140 - width(sub)) // 2, 43, sub, 'W')

    # the floor: its far line, and the bottle-shaped lane under the hoop, painted red, wide at
    # the baseline and narrow at the free-throw line; the circle beyond it, dotted
    p.line(0, FLOOR, 139, FLOOR, 'W')
    bx, fx = 130, 88                    # the baseline, the free-throw line
    top0, bot0, top1, bot1 = FLOOR + 3, FLOOR + 37, FLOOR + 12, FLOOR + 28
    for x in range(fx, bx + 1):
        t = (x - fx) / (bx - fx)
        y0 = round(top1 + (top0 - top1) * t)
        y1 = round(bot1 + (bot0 - bot1) * t)
        for y in range(y0, y1 + 1):
            edge = x in (fx, bx) or y in (y0, y1)
            p.set(x, y, 'W' if edge else 'R')
    cx, cy = fx - 1, (top1 + bot1) // 2
    for t in range(90, 271, 12):
        x = round(cx + 14 * math.cos(math.radians(t)))
        y = round(cy + 8 * math.sin(math.radians(t)))
        p.set(x, y, 'W')

    # the hoop: pole, arm, board, rim and net
    p.rect(134, 70, 136, FLOOR + 1, 'W')
    p.rect(126, 72, 134, 73, 'W')
    p.rect(124, 64, 126, 92, 'W')
    p.rect(108, 86, 124, 88, 'R')
    for i in range(8):
        p.set(109 + 2 * i, 89 + i % 2, 'W')
    for i in range(6):
        p.set(111 + 2 * i, 92 + i % 2, 'W')
    for i in range(4):
        p.set(113 + 2 * i, 95 + i % 2, 'W')
    p.line(109, 89, 113, 97, 'W')
    p.line(123, 89, 119, 97, 'W')

    # the players: the shooter high in the air, the defender jumping a moment late
    big(p, 26, 58, JUMP, {'T': 'C'}, 3)
    big(p, 68, 86, JUMP, {'T': 'R'}, 2)
    # the ball's arc from the shooter's hands to the rim, and the ball on its way
    hx, hy, rx, ry = 41, 56, 116, 82
    h = 44
    pts = []
    for i in range(0, 41):
        t = i / 40
        pts.append((hx + (rx - hx) * t, hy + (ry - hy) * t - h * t * (1 - t)))
    for i, (x, y) in enumerate(pts):
        if i % 3 == 0 and 4 < i < 38 and not 19 <= i <= 25:
            p.set(round(x), round(y), 'R')
    bxp, byp = pts[22]
    big(p, round(bxp) - 3, round(byp) - 5, BALL, {}, 2)

    s = 'ESPAÇO: CONTINUAR'
    text(p, (140 - width(s)) // 2, 181, s, 'W')
    return p


def main():
    p = title()
    rows = p.encode()
    lz = compress(page_bytes(rows))
    lines = ['; made by tools/mktitle.py: the title screen'] + emit('TitleLz', lz)
    open(sys.argv[1], 'w').write('\n'.join(lines) + '\n')
    print(sys.argv[1], len(lz), 'bytes')
    if len(sys.argv) > 2:
        render(rows).resize((560, 384), Image.NEAREST).save(sys.argv[2])


if __name__ == '__main__':
    main()
