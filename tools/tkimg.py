#!/usr/bin/env python3
"""TK2000 picture helpers for mock-ups: draw in 'pair' resolution (140 x 192, one cell = one pixel
pair) with the colours K W G B C R, then encode to the 40 x 192 bytes the TK2000 shows (the
palette bit per byte by majority: a pair whose colour needs the other palette shows its partner,
the real colour clash) and render those bytes as the emulator does (Video.cpp)."""
from PIL import Image

RGB = {'K': (0, 0, 0), 'W': (255, 255, 255), 'G': (32, 192, 0), 'B': (0, 128, 255),
       'C': (32, 176, 176), 'R': (250, 16, 0)}
BITS = {'K': (0, 0), 'W': (1, 1), 'G': (1, 0), 'C': (1, 0), 'B': (0, 1), 'R': (0, 1)}
PAL = {'G': 0, 'B': 0, 'C': 1, 'R': 1}


class Pairs:
    def __init__(self, fill='K'):
        self.c = [[fill] * 140 for _ in range(192)]

    def set(self, x, y, col):
        if 0 <= x < 140 and 0 <= y < 192 and col:
            self.c[y][x] = col

    def rect(self, x0, y0, x1, y1, col):
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.set(x, y, col)

    def line(self, x0, y0, x1, y1, col):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            self.set(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), col)

    def sprite(self, x, y, rows, pal):
        """rows: strings, one char per pair; '.' = transparent; pal maps chars to colours"""
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch != '.':
                    self.set(x + i, y + j, pal.get(ch, ch))

    def encode(self):
        out = []
        for row in self.c:
            bits = []
            for col in row:
                bits += BITS[col]
            bytes_ = []
            for b in range(40):
                votes = [PAL[row[p]] for p in range(140) if (2 * p) // 7 == b and row[p] in PAL]
                pal = 1 if votes and sum(votes) * 2 > len(votes) else 0
                v = 0
                for i in range(7):
                    v |= bits[7 * b + i] << i
                bytes_.append(v | (pal << 7))
            out.append(bytes_)
        return out


def render(rows):
    img = Image.new('RGB', (280, len(rows)))
    px = img.load()
    for y, row in enumerate(rows):
        bits = []
        for v in row:
            bits += [(v >> i) & 1 for i in range(7)]
        for p in range(140):
            pal = row[(2 * p) // 7] >> 7
            c = {(0, 0): 'K', (1, 1): 'W', (1, 0): 'C' if pal else 'G', (0, 1): 'R' if pal else 'B'}[
                (bits[2 * p], bits[2 * p + 1])]
            px[2 * p, y] = px[2 * p + 1, y] = RGB[c]
    return img


# a 3x5 font of our own (digits, a few letters), one cell = one pair
FONT = {
    '0': ['WWW', 'W.W', 'W.W', 'W.W', 'WWW'], '1': ['.W.', 'WW.', '.W.', '.W.', 'WWW'],
    '2': ['WWW', '..W', 'WWW', 'W..', 'WWW'], '3': ['WWW', '..W', '.WW', '..W', 'WWW'],
    '4': ['W.W', 'W.W', 'WWW', '..W', '..W'], '5': ['WWW', 'W..', 'WWW', '..W', 'WWW'],
    '6': ['WWW', 'W..', 'WWW', 'W.W', 'WWW'], '7': ['WWW', '..W', '.W.', '.W.', '.W.'],
    '8': ['WWW', 'W.W', 'WWW', 'W.W', 'WWW'], '9': ['WWW', 'W.W', 'WWW', '..W', 'WWW'],
    ':': ['...', '.W.', '...', '.W.', '...'], ' ': ['...'] * 5,
}


def text(p, x, y, s, col='W', scale=1):
    for ch in s:
        g = FONT.get(ch, FONT[' '])
        for j, r in enumerate(g):
            for i, c in enumerate(r):
                if c == 'W':
                    p.rect(x + i * scale, y + j * scale, x + (i + 1) * scale, y + (j + 1) * scale, col)
        x += 4 * scale
