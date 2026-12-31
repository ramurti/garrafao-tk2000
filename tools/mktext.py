#!/usr/bin/env python3
"""The menu screen and the end-of-game banners, with our own letters (tools/font.py), as ca65
data for src/main.s:  mktext.py OUT.inc [PREVIEW.png]
  MenuLz: the whole menu page ($2000 layout), LZ packed (src/main.s Unlz)
  Ban0Lz, Ban1Lz, Ban2Lz: you won, the computer won, a draw: BANW bytes x BANH lines each
The menu's marks (which option is chosen, which row is active) are drawn by the program at the
places given by the constants written here."""
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402
from tkimg import Pairs, render  # noqa: E402
from font import text, width  # noqa: E402
from lz import compress  # noqa: E402

ROWS = (70, 94, 118)        # the menu's rows: the teams, the time, the level
OPTX = ((42, 91), (42, 91), (42, 70, 98))   # the options' first pairs (multiples of 7 / 2:
BARW = (12, 12, 8)          # whole bytes, columns 12 26 / 12 20 28); the bars' widths, bytes
LABELX = 7
TITLE = 'GARRAFÃO'
OPTS = (('1 CONTRA 1', '2 CONTRA 2'), ('2 MINUTOS', '4 MINUTOS'), ('FÁCIL', 'MÉDIO', 'DIFÍCIL'))
LABELS = ('TIMES', 'TEMPO', 'NÍVEL')
BANCOL, BANW, BANROW, BANH = 8, 24, 22, 27
RESULTS = ('VOCÊ VENCEU!', 'O COMPUTADOR VENCEU', 'EMPATE!')


def page_bytes(rows):
    page = bytearray(8192)
    for y, row in enumerate(rows):
        a = ((y & 7) << 10) + ((y & 0x38) << 4) + (y >> 6) * 40
        page[a:a + 40] = bytes(row)
    return bytes(page)


def menu():
    p = Pairs('K')
    tw = width(TITLE, 2)
    text(p, (140 - tw) // 2, 30, TITLE, 'W', 2)
    p.rect((140 - tw) // 2, 50, (140 + tw) // 2, 51, 'R')
    for r, y in enumerate(ROWS):
        text(p, LABELX, y, LABELS[r])
        for o, x in enumerate(OPTX[r]):
            text(p, x, y, OPTS[r][o])
    for y, s in ((150, 'SETAS: ESCOLHER'), (166, 'ESPAÇO: JOGAR')):
        text(p, (140 - width(s)) // 2, y, s)
    return p


def banner(s):
    p = Pairs('K')
    x0 = BANCOL * 7 // 2
    w = BANW * 7 // 2
    p.rect(x0, 0, x0 + w, 1, 'W')
    p.rect(x0, BANH - 1, x0 + w, BANH, 'W')
    p.rect(x0, 0, x0 + 1, BANH, 'W')
    p.rect(x0 + w - 1, 0, x0 + w, BANH, 'W')
    text(p, x0 + (w - width(s)) // 2, 5, s)
    t = 'ESPAÇO: NOVO JOGO'
    text(p, x0 + (w - width(t)) // 2, 16, t)
    rows = p.encode()[:BANH]
    return rows, bytes(b for row in rows for b in row[BANCOL:BANCOL + BANW])


def emit(name, data):
    out = [f'{name}:']
    for i in range(0, len(data), 16):
        out.append('        .byte   ' + ','.join(f'${b:02X}' for b in data[i:i + 16]))
    return out


def main():
    m = menu()
    mrows = m.encode()
    mlz = compress(page_bytes(mrows))
    for r in range(len(ROWS)):
        assert all(x * 2 % 7 == 0 for x in OPTX[r])
    lines = ['; made by tools/mktext.py: the menu screen and the end-of-game banners',
             f'MENUROWS = {len(ROWS)}',
             'MenuRowY:   .byte ' + ','.join(map(str, ROWS)),
             'MenuNOpt:   .byte ' + ','.join(str(len(o)) for o in OPTX),
             'MenuBarW:   .byte ' + ','.join(map(str, BARW)),
             '; the options\' byte columns, 3 per row',
             'MenuOptCol: .byte ' + ','.join(str(x * 2 // 7) for o in OPTX
                                              for x in (list(o) + [0] * 3)[:3]),
             f'BANCOL = {BANCOL}', f'BANW = {BANW}', f'BANROW = {BANROW}', f'BANH = {BANH}']
    lines += emit('MenuLz', mlz)
    sizes = [len(mlz)]
    brows = []
    for i, s in enumerate(RESULTS):
        rows, raw = banner(s)
        brows.append(rows)
        z = compress(raw)
        sizes.append(len(z))
        lines += emit(f'Ban{i}Lz', z)
    open(sys.argv[1], 'w').write('\n'.join(lines) + '\n')
    if len(sys.argv) > 2:
        W, H = 560, 384
        sheet = Image.new('RGB', (W, H + 3 * (BANH * 2 + 8)), 'white')
        sheet.paste(render(mrows).resize((W, H), Image.NEAREST), (0, 0))
        for i, rows in enumerate(brows):
            sheet.paste(render(rows).resize((W, BANH * 2), Image.NEAREST), (0, H + 8 + i * (BANH * 2 + 8)))
        sheet.save(sys.argv[2])
    print(f'{sys.argv[1]}: menu {sizes[0]} bytes, banners {sizes[1:]} bytes (LZ)')


if __name__ == '__main__':
    main()
