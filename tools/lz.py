#!/usr/bin/env python3
"""A small LZ format for the overlays kept in the TK2000's RAM under the ROM (src/tk.s, Unlz).

A flag byte announces the next 8 items (bit 0 first): 0 = a literal byte, 1 = a match of two
bytes: offset low 8 bits, then (offset high 4 bits) << 4 | (length - 3). Offset 1..4095 back
from the output, length 3..18. A match with offset 0 ends the data.
"""

MAXOFF, MINLEN, MAXLEN = 4095, 3, 18


def compress(data):
    out = bytearray()
    items = []
    i, n = 0, len(data)
    heads = {}
    while i < n:
        best_len, best_off = 0, 0
        key = bytes(data[i:i + MINLEN])
        if len(key) == MINLEN:
            for j in reversed(heads.get(key, [])):
                if i - j > MAXOFF:
                    break
                ln = 0
                while ln < MAXLEN and i + ln < n and data[j + ln] == data[i + ln]:
                    ln += 1
                if ln > best_len:
                    best_len, best_off = ln, i - j
                    if ln == MAXLEN:
                        break
        step = best_len if best_len >= MINLEN else 1
        if best_len >= MINLEN:
            items.append((best_off, best_len))
        else:
            items.append(data[i])
        for k in range(i, i + step):
            heads.setdefault(bytes(data[k:k + MINLEN]), []).append(k)
        i += step
    items.append((0, MINLEN))                   # the end
    for g in range(0, len(items), 8):
        group = items[g:g + 8]
        flags = 0
        body = bytearray()
        for b, it in enumerate(group):
            if isinstance(it, tuple):
                flags |= 1 << b
                off, ln = it
                body += bytes([off & 0xFF, (off >> 8) << 4 | (ln - MINLEN)])
            else:
                body.append(it)
        out.append(flags)
        out += body
    return bytes(out)


def decompress(comp):
    out = bytearray()
    i = 0
    while True:
        flags = comp[i]
        i += 1
        for b in range(8):
            if flags >> b & 1:
                lo, hi = comp[i], comp[i + 1]
                i += 2
                off = lo | (hi >> 4) << 8
                if off == 0:
                    return bytes(out)
                for _ in range((hi & 15) + MINLEN):
                    out.append(out[-off])
            else:
                out.append(comp[i])
                i += 1


if __name__ == '__main__':
    import sys
    for f in sys.argv[1:]:
        d = open(f, 'rb').read()
        c = compress(d)
        assert decompress(c) == d
        print('%-40s %6d -> %6d' % (f, len(d), len(c)))
