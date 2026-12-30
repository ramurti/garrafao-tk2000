#!/usr/bin/env python3
"""Garrafão's sound effects (our own) as tables for the tone player of src/main.s:
    mksounds.py OUT.inc
Each effect is a list of chunks of about 1.3 ms (the frame's wait is made of such chunks). In a
chunk the speaker makes N periods of a pulse: on for W loops, off for R loops (5 cycles a loop;
20 cycles of overhead a period). A narrower pulse sounds quieter, so the width falls to make the
sound die away. The tables are indexed by the chunks left (the last chunk first).

Variants (to choose from; ca65 -D RIMV=n picks one, default 0):
  rim 0: metallic clang, two tones alternating (1.9 and 2.75 kHz), 10 chunks
  rim 1: dry tink, one high tone (3.3 kHz), 6 chunks
  rim 2: low clong, two tones alternating (1.15 and 1.6 kHz), 10 chunks
"""
import sys

CPU = 1023000
CHUNK = 1300                        # cycles


def tone(freqs, n, d0=0.5, d1=0.08):
    """n chunks; the frequency cycles through freqs chunk by chunk; the duty falls d0 -> d1"""
    out = []
    for k in range(n):
        f = freqs[k % len(freqs)]
        t = CPU / f
        loops = max(2, round((t - 20) / 5))
        duty = d0 + (d1 - d0) * k / max(1, n - 1)
        w = max(1, min(loops - 1, round(loops * duty)))
        periods = max(1, round(CHUNK / (20 + 5 * loops)))
        out.append((w, loops - w, periods))
    return out


RIM = [tone((1900, 2750), 10), tone((3300,), 6), tone((1150, 1600), 10)]


def emit(name, chunks):
    rev = chunks[::-1]
    return [f'{name}LEN = {len(chunks)}',
            f'{name}W: .byte ' + ','.join(str(c[0]) for c in rev),
            f'{name}R: .byte ' + ','.join(str(c[1]) for c in rev),
            f'{name}N: .byte ' + ','.join(str(c[2]) for c in rev)]


def main():
    out = ['; made by tools/mksounds.py: the sound effects (chunks: pulse on W, off R loops, N times)',
           '.ifndef RIMV', 'RIMV = 0', '.endif']
    for v, ch in enumerate(RIM):
        out.append(f'.if RIMV = {v}')
        out += emit('Rim', ch)
        out.append('.endif')
    open(sys.argv[1], 'w').write('\n'.join(out) + '\n')
    print(sys.argv[1])


if __name__ == '__main__':
    main()
