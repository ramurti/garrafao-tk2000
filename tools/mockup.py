#!/usr/bin/env python3
"""Layout and colour mock-ups for Garrafão (an original TK2000 basketball game). Each option is
drawn in pair resolution and passed through the TK2000's real colour rules (tools/tkimg.py), so
the colour clashes shown are the ones the machine would show.
    mockup.py OUT.png"""
import sys
from PIL import Image, ImageDraw
from tkimg import Pairs, render, text

# our own figures, one char = one pixel pair (about 2 x 1 on screen): head, jersey, shorts, legs
RUN = ['..hh..', '..hh..', '.jjjj.', 'jjjjjj', 'j.jj.j', 'h.jj.h', '..ss..', '.ssss.',
       '.l..l.', '.l..l.', 'l....l', 'l....l']
SHOOT = ['h....h', 'h.hh.h', 'j.hh.j', '.jjjj.', '..jj..', '..jj..', '..ss..', '.ssss.',
         '.l..l.', '.l..l.', '.l..l.', '.ll.ll']
BALL = ['.oo.', 'oooo', '.oo.']


def scoreboard(p, a, b, clock, col_a, col_b):
    p.rect(0, 0, 140, 11, 'K')
    text(p, 6, 3, a, col_a)
    text(p, 58, 3, clock, 'W')
    text(p, 120, 3, b, col_b)


# the 3-point line (step 5): around the floor point under each rim, a half ellipse of THREERX
# pairs (along the court) by THREERY lines (in depth); src/players.s uses the same numbers
THREERX, THREERY = 30, 64
HOOPFX = (119, 20)      # the rims' centre pair: hoop 0 (right), hoop 1 (left)
RIMROW = 127


def three_hw(dy):
    """the line's distance (pairs) from the rim's floor point along the court, |dy| lines away"""
    import math
    dy = abs(dy)
    if dy >= THREERY:
        return 0
    return round(THREERX * math.sqrt(1 - (dy / THREERY) ** 2))


def option_a(players=True, score=True, three=True):
    """A: full court seen from the side, night street court: black floor, white lines; teams
    cyan and red (one palette: no clash anywhere, the floor is black)"""
    p = Pairs('K')
    if score:
        scoreboard(p, '12', '08', '2:47', 'C', 'R')
    for x in range(0, 140, 3):                          # the lights / crowd behind
        p.set(x, 16 + (x * 7) % 5, 'W' if x % 2 else 'C')
    top, bot = 70, 182
    p.line(18, top, 122, top, 'W')
    p.line(18, top, 2, bot, 'W')
    p.line(122, top, 138, bot, 'W')
    p.line(2, bot, 138, bot, 'W')
    p.line(70, top, 70, bot, 'W')                       # the half-court line
    for t in range(0, 360, 6):                          # the centre circle
        import math
        p.set(70 + round(14 * math.cos(math.radians(t))), 126 + round(9 * math.sin(math.radians(t))), 'W')
    if three:
        for y in range(top + 1, bot):
            if y % 3 == 2:
                continue
            hw = three_hw(y - RIMROW)
            p.set(HOOPFX[0] - hw, y, 'W')
            p.set(HOOPFX[1] + hw, y, 'W')
    for side, x, d in ((0, 12, 1), (1, 127, -1)):       # the hoops: post, board, red rim, net
        p.rect(x, 40, x + 1, 128, 'W')
        p.rect(x + d * 1 if d > 0 else x - 1, 40, x + d * 1 + 1 if d > 0 else x, 41, 'W')
        bx = x + 3 * d
        p.rect(min(bx, bx + d), 32, max(bx, bx + d) + 1, 52, 'W')
        for i in range(6):
            p.set(bx + d * (2 + i), 50, 'R')
        for i in range(4):
            p.set(bx + d * (3 + i), 51 + i % 2 + i, 'W')
    if players:
        p.sprite(40, 110, RUN, {'h': 'W', 'j': 'C', 's': 'C', 'l': 'W'})
        p.sprite(88, 96, SHOOT, {'h': 'W', 'j': 'R', 's': 'R', 'l': 'W'})
        p.sprite(89, 90, BALL, {'o': 'R'})
    return p


def option_b():
    """B: half court seen from behind the three-point line, the hoop at the top centre; green
    floor (palette 0) with white lines; teams white/blue and white/black (no clash on green)"""
    p = Pairs('K')
    scoreboard(p, '21', '19', '0:58', 'B', 'W')
    p.rect(0, 11, 140, 60, 'K')
    for x in range(0, 140, 2):                          # the crowd: white and blue dots
        for y in range(14, 58, 4):
            if (x * 3 + y) % 7 < 3:
                p.set(x, y + (x // 2) % 2, 'W' if (x + y) % 3 else 'B')
    # the floor: a trapezoid, wider near us
    for y in range(60, 192):
        w = 44 + (y - 60) * 26 // 132
        p.rect(70 - w, y, 70 + w, y + 1, 'G')
    import math
    for t in range(0, 181, 2):                          # the three-point arc
        x = 70 + round(52 * math.cos(math.radians(t)))
        y = 64 + round(70 * math.sin(math.radians(t)))
        p.set(x, y, 'W')
    p.rect(56, 64, 57, 124, 'W')                        # the key (garrafão)
    p.rect(84, 64, 85, 124, 'W')
    p.line(56, 124, 84, 124, 'W')
    for t in range(0, 181, 6):
        p.set(70 + round(14 * math.cos(math.radians(t))), 124 + round(8 * math.sin(math.radians(t))), 'W')
    p.rect(58, 20, 82, 21, 'W')                         # the board
    p.rect(58, 20, 59, 38, 'W')
    p.rect(81, 20, 82, 38, 'W')
    p.rect(58, 37, 82, 38, 'W')
    p.rect(66, 28, 74, 29, 'W')
    p.rect(65, 38, 75, 39, 'W')                         # the rim and the net
    for i in range(5):
        p.set(66 + i * 2, 40 + i % 2, 'W')
        p.set(67 + i * 2, 42, 'W')
    p.rect(69, 39, 71, 64, 'W')                         # the post
    p.sprite(48, 120, RUN, {'h': 'W', 'j': 'B', 's': 'B', 'l': 'W'})
    p.sprite(80, 104, SHOOT, {'h': 'W', 'j': 'K', 's': 'K', 'l': 'W'})
    p.sprite(54, 126, BALL, {'o': 'W'})
    return p


def option_c():
    """C: full court from the side with bigger players, the picture follows the ball (the court
    is two screens wide); blue floor, white lines; teams white and black (never a clash)"""
    p = Pairs('K')
    scoreboard(p, '04', '06', '3:12', 'W', 'B')
    for y in range(80, 182):
        p.rect(0, y, 140, y + 1, 'B')
    p.line(0, 80, 140, 80, 'W')
    p.line(0, 181, 140, 181, 'W')
    p.line(100, 80, 100, 181, 'W')                      # the half-court line, the rest scrolls
    import math
    for t in range(90, 271, 4):
        p.set(140 + round(60 * math.cos(math.radians(t))) - 40, 130 + round(40 * math.sin(math.radians(t))), 'W')
    p.rect(8, 30, 9, 140, 'W')
    p.rect(9, 40, 13, 41, 'W')
    p.rect(13, 26, 15, 60, 'W')
    p.rect(15, 56, 26, 57, 'R')
    for i in range(5):
        p.set(16 + i * 2, 58 + i % 2, 'W')
        p.set(17 + i * 2, 61, 'W')
    big = [r.replace('.', '.') for r in RUN]
    def big_sprite(x, y, rows, pal):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch != '.':
                    p.rect(x + 2 * i, y + 2 * j, x + 2 * i + 2, y + 2 * j + 2, pal[ch])
    big_sprite(40, 120, RUN, {'h': 'W', 'j': 'W', 's': 'W', 'l': 'K'})
    big_sprite(78, 100, SHOOT, {'h': 'W', 'j': 'K', 's': 'K', 'l': 'W'})
    big_sprite(80, 88, BALL, {'o': 'R'})
    return p


def main():
    opts = [('A', option_a()), ('B', option_b()), ('C', option_c())]
    W, H = 560, 384
    S = Image.new('RGB', (len(opts) * (W + 10), H + 30), 'white')
    d = ImageDraw.Draw(S)
    for i, (name, p) in enumerate(opts):
        S.paste(render(p.encode()).resize((W, H), Image.NEAREST), (i * (W + 10), 30))
        d.text((i * (W + 10) + 4, 8), 'Opcao ' + name, fill='black')
    S.save(sys.argv[1])
    print(sys.argv[1])


if __name__ == '__main__':
    main()
