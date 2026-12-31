#!/usr/bin/env python3
"""Garrafão's own player figures (standing, running, jumping, facing right; the left ones are
mirrored) and the ball, pre-shifted for the TK2000 and written as ca65 data.

One character = one pixel pair (2 pixels wide, 1 line): W white, T the team colour (cyan for
home, red for the visitors), K opaque black, '.' transparent. 7 pairs wide, 24 lines; the feet
are on the last line.

For each figure and each of the 7 shifts (the first pair's pixel inside its byte, 2x mod 7) the
data is 24 x 3 mask bytes, then 24 x 3 picture bytes: screen = (screen AND mask) OR picture. Every
byte the figure touches gets palette 1 (cyan/red); the court is black and white, so this never
changes its colours.

    mksprites.py OUT.inc [SHEET.png]"""
import sys
from PIL import Image, ImageDraw

W, H = 7, 24

HEAD = [
    '..WWW..',
    '.WWWWW.',
    '.WWWWW.',
    '..WWW..',
    '...W...',
]
# the arms: (rows 5-12) both down, or swinging
TORSO_DOWN = [
    '.TTTTT.',
    'TTTTTTT',
    'WTTTTTW',
    'WTTTTTW',
    'WTTTTTW',
    'W.TTT.W',
    'W.TTT.W',
    '..TTT..',
]
TORSO_SWING_A = [            # front arm forward (right), back arm back
    '.TTTTT.',
    'TTTTTTT',
    'TTTTTTW',
    'WTTTT.W',
    'WTTTT..W',
    'W.TTT...',
    '..TTT...',
    '..TTT..',
]
TORSO_SWING_B = [            # front arm back, back arm forward
    '.TTTTT.',
    'TTTTTTT',
    'WTTTTTT',
    'W.TTTTW',
    'W.TTTTW',
    '..TTT.W',
    '..TTT..',
    '..TTT..',
]
WAIST = ['.KTTTK.']
LEGS_STAND = [
    '.TTTTT.',
    '.TT.TT.',
    '.TT.TT.',
    '.W..W..',
    '.W..W..',
    '.W..W..',
    '.W..W..',
    '.W..W..',
    '.W..W..',
    '.WW.WW.',
]
LEGS_STRIDE = [              # legs apart: the front foot ahead (right), the back one behind
    '.TTTTT.',
    '.TT.TT.',
    '.TT..TT',
    '.W...W.',
    'W....W.',
    'W.....W',
    'W.....W',
    'W.....W',
    'W.....W',
    'WW....WW',
]
LEGS_PASS = [                # the back leg under the body, the front knee up
    '.TTTTT.',
    '.TTTTTT',
    '..TT.TT',
    '..W..W.',
    '..W...W',
    '..W..W.',
    '..W.W..',
    '..W....',
    '..W....',
    '..WW...',
]


def fig(torso, legs):
    rows = HEAD + torso + WAIST + legs
    assert len(rows) == H, len(rows)
    return [r[:W].ljust(W, '.') for r in rows]


# the jump (a shot or a rebound): arms up, the ball goes above the head
JUMP = [
    'W.WWW.W',
    'W.WWW.W',
    'W.WWW.W',
    'W..W..W',
    'WTTTTTW',
    '.TTTTT.',
    '.TTTTT.',
    '.TTTTT.',
    '..TTT..',
    '..TTT..',
    '..TTT..',
    '..TTT..',
    '..TTT..',
    '.KTTTK.',
    '.TTTTT.',
    '.TT.TT.',
    '.TT.TT.',
    '.W...W.',
    '.W..W..',
    '..W.W..',
    '..W.W..',
    '..W.W..',
    '..W.W..',
    '.WW.WW.',
]

# our ball: 3 pairs x 5 lines, red
BALL = ['.R.', 'RRR', 'RRR', 'RRR', '.R.']
MARK = ['.WWWWW.', '..WWW..', '...W...']     # over the head of the player you control

# facing right: 0 standing, 1-4 the running cycle, 5 the jump
RIGHT = [
    fig(TORSO_DOWN, LEGS_STAND),
    fig(TORSO_SWING_A, LEGS_STRIDE),
    fig(TORSO_DOWN, LEGS_PASS),
    fig(TORSO_SWING_B, LEGS_STRIDE),
    fig(TORSO_DOWN, LEGS_PASS),
    JUMP,
]
LEFT = [[r[::-1] for r in f] for f in RIGHT]
FIGURES = RIGHT + LEFT          # figure id = facing * 6 + pose

BITS = {'W': (1, 1), 'T': (1, 0), 'K': (0, 0), 'R': (0, 1)}    # T = cyan, R = red (palette 1)


def shifted(rows, s, nb=3):
    """the nb mask bytes and nb picture bytes of each row, the first pair at pixel s of byte 0"""
    out_m, out_p = [], []
    for r in rows:
        mask = [0] * 21
        pic = [0] * 21
        for i, ch in enumerate(r):
            if ch == '.':
                continue
            for k in range(2):
                x = s + 2 * i + k
                mask[x] = 1
                pic[x] = BITS[ch][k]
        m3, p3 = [], []
        for b in range(nb):
            mb = sum(mask[7 * b + i] << i for i in range(7))
            pb = sum(pic[7 * b + i] << i for i in range(7))
            if mb:
                m3.append(~mb & 0x7F)       # palette bit cleared: the picture sets it
                p3.append(pb | 0x80)
            else:
                m3.append(0xFF)
                p3.append(0x00)
        out_m.append(m3)
        out_p.append(p3)
    return out_m, out_p


def solid(r):
    """a row with its inner gaps (between its first and last pair) black: the mask then hides a
    figure behind it completely inside its outline (no mosaic of the two when they overlap)"""
    k = [i for i, ch in enumerate(r) if ch != '.']
    if not k:
        return r
    return r[:k[0]] + r[k[0]:k[-1] + 1].replace('.', 'K') + r[k[-1] + 1:]


def compact(rows):
    """per row: mask, white and team bits (16 bits each, bit i = pixel i of the figure); the
    row's inner gaps are black (solid)"""
    out = []
    for r in map(solid, rows):
        m = w = t = 0
        for i, ch in enumerate(r):
            if ch == '.':
                continue
            m |= 3 << (2 * i)
            if ch == 'W':
                w |= 3 << (2 * i)
            elif ch == 'T':
                t |= 3 << (2 * i)
        out.append((m, w, t))
    return out


def main():
    """FigData: the 12 figures, 24 rows x (mask, white, team) little-endian words; the 6502
    (src/shift.s) makes the 7 shifts of each figure for each team at the start. The ball is
    pre-shifted here."""
    out = ['; made by tools/mksprites.py: 12 figures x 24 rows x (mask, white, team), 16 bits each',
           'FigData:']
    for f, rows in enumerate(FIGURES):
        for m, w, t in compact(rows):
            out.append('        .word ' + ','.join(f'${v:04X}' for v in (m, w, t)))
    out.append('; the ball: 7 shifts, each 5x2 mask + 5x2 picture')
    for s in range(7):
        m, p = shifted(BALL, s, 2)
        out.append(f'Ball_{s}:')
        for blk in (m, p):
            for r in blk:
                out.append('        .byte ' + ','.join(f'${v:02X}' for v in r))
    out.append('BallLo: .byte ' + ','.join(f'<Ball_{s}' for s in range(7)))
    out.append('BallHi: .byte ' + ','.join(f'>Ball_{s}' for s in range(7)))
    out.append('; the mark over the player you control (2 against 2): 7 shifts, 3x3 mask + 3x3 picture')
    for s in range(7):
        m, p = shifted(MARK, s, 3)
        out.append(f'Mark_{s}:')
        for blk in (m, p):
            for r in blk:
                out.append('        .byte ' + ','.join(f'${v:02X}' for v in r))
    out.append('MarkLo: .byte ' + ','.join(f'<Mark_{s}' for s in range(7)))
    out.append('MarkHi: .byte ' + ','.join(f'>Mark_{s}' for s in range(7)))
    open(sys.argv[1], 'w').write('\n'.join(out) + '\n')
    if len(sys.argv) > 2:
        sheet(sys.argv[2])
    print(sys.argv[1], len(FIGURES) * 144 + 140, 'bytes')


def team_rows(rows, team):
    """the figure in a team's colour: T stays T (cyan) for team 0, becomes R (red) for team 1"""
    return [r.replace('T', 'R') for r in rows] if team else rows


def sheet(path):
    """the 10 figures, 4x enlarged, on black and on the court's white line"""
    from tkimg import Pairs, render
    p = Pairs('K')
    p.rect(0, 50, 140, 51, 'W')
    p.rect(0, 16, 140, 17, 'W')
    pal = {'W': 'W', 'T': 'C', 'K': 'K', 'R': 'R'}
    for f, rows in enumerate(FIGURES):
        p.sprite(2 + f * 9, 2, rows, pal)
        p.sprite(2 + f * 9, 36, team_rows(rows, 1), pal)
    p.sprite(112, 64, BALL, pal)
    img = render(p.encode()).crop((0, 0, 280, 70))
    img.resize((280 * 4, 70 * 4), Image.NEAREST).save(path)


if __name__ == '__main__':
    sys.path.insert(0, __import__('os').path.dirname(__file__))
    main()
