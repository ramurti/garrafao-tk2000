#!/usr/bin/env python3
"""Garrafão's sound effects (our own) as tables for the tone player of src/main.s:
    mksounds.py OUT.inc
Each effect is a list of chunks of about 1.3 ms (the frame's wait is made of such chunks). In a
chunk the speaker makes N periods of a pulse: on for W loops, off for R loops (5 cycles a loop;
20 cycles of overhead a period). A narrower pulse sounds quieter, so the width falls to make the
sound die away. The tables are indexed by the chunks left (the last chunk first).

Effects:
  rim: metallic clang, two tones alternating (1.9 and 2.75 kHz), 10 chunks (owner's choice)
  net (the basket), variants to choose from (ca65 -D NETV=n picks one, default 0):
    0: long swish, a hiss of random high tones (2.5-6.5 kHz) swelling then dying, 36 chunks
    1: short swish, the same hiss higher (3-7 kHz), 18 chunks
    2: "plim", two notes going up (1.3 then 2 kHz), dying, 20 chunks
  (the owner chose 0)
  whistle (the shot clock): not in chunks but played at once by Blow (the game waits); a list
  of segments (half-period loops L, bit 7 = silent; periods), a period being 10L+32 cycles.
  Variants (ca65 -D WHV=n, default 0):
    0: a referee's trill, 3.0 and 2.6 kHz alternating every 12 ms, 400 ms
    1: two short trilled blasts (3.2/2.8 kHz), 150 ms each, 80 ms apart
    2: one steady blast, 2.8 kHz, 350 ms
  (the owner chose 0)
  buzzer (the end of the game): played at once by Buzz over the result; segments (W on, R off
  loops of 20 cycles; N periods, bit 7 = silent), a period being 20(W+R)+32 cycles.
  Variants (ca65 -D BZV=n, default 0):
    0: a long low buzz, 220 Hz, narrow pulse (harsh), 1.2 s
    1: a two-tone horn, 247 and 330 Hz alternating every 25 ms (rough), 1 s
    2: three short beeps and a long one (440 Hz x 3, then 880 Hz), 1.3 s
  (the owner chose 0)
  title tune (our own, in G major): played by Music on the title screen until SPACE. Song =
  (note index, 1/16ths); the notes' pulses PitW/PitR (20-cycle loops, half on) and PitN
  periods in a 1/16th (UNIT s); MUSGAP silent periods between notes.
  (no crowd: the owner tried 3 and preferred none, 30/12/2026)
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


RIM = tone((1900, 2750), 10)


def hiss(n, f0, f1, peak=0.3, rise=4, seed=0x5A):
    """n chunks of random tones between f0 and f1 Hz: the duty swells over rise chunks to peak,
    then dies away (a fixed pseudo-random sequence, so the build is reproducible)"""
    out, r = [], seed
    for k in range(n):
        r = (r * 141 + 3) & 0xFF
        f = f0 + (f1 - f0) * r / 255
        if k < rise:
            d = peak * (k + 1) / rise
        else:
            d = peak * (1 - (k - rise) / (n - rise)) + 0.03
        out += tone((f,), 1, d, d)
    return out


NET = [hiss(36, 2500, 6500), hiss(18, 3000, 7000, rise=2),
       tone((1300,), 8, 0.5, 0.35) + tone((2000,), 12, 0.5, 0.06)]


def blow(parts):
    """parts: (freq Hz or 0 for silence, ms) -> segments (L, periods), at most 255 periods each"""
    out = []
    for f, ms in parts:
        ff = f or 2000
        L = max(1, min(127, round((CPU / ff - 32) / 10)))
        n = round(ms / 1000 * CPU / (10 * L + 32))
        while n > 0:
            k = min(255, n)
            out.append((L | (0 if f else 0x80), k))
            n -= k
    return out


def trill(f0, f1, ms, step=12):
    return [((f0, f1)[i % 2], step) for i in range(round(ms / step))]


WHISTLE = [blow(trill(3000, 2600, 400)),
           blow(trill(3200, 2800, 150) + [(0, 80)] + trill(3200, 2800, 150)),
           blow([(2800, 350)])]


def buzz(parts):
    """parts: (freq Hz or 0 for silence, ms, duty) -> segments (W, R, N), N at most 127"""
    out = []
    for f, ms, d in parts:
        ff = f or 250
        t = round((CPU / ff - 32) / 20)          # loops in a period
        w = max(1, min(255, round(t * d)))
        r = max(1, min(255, t - w))
        n = round(ms / 1000 * CPU / (20 * (w + r) + 32))
        while n > 0:
            k = min(127, n)
            out.append((w, r, k | (0 if f else 0x80)))
            n -= k
    return out


BUZZER = [buzz([(220, 1200, 0.15)]),
          buzz([((247, 330)[i % 2], 25, 0.25) for i in range(40)]),
          buzz([(440, 150, 0.5), (0, 100, 0.5)] * 3 + [(880, 700, 0.5)])]


UNIT = 0.105                        # a 1/16th, in seconds
NOTE = {'D4': 293.66, 'G4': 392.0, 'A4': 440.0, 'B4': 493.88, 'D5': 587.33, 'E5': 659.25,
        'F#5': 739.99, 'G5': 783.99}
SONG = ('D4 2 G4 2 B4 2 D5 3 B4 1 D5 4 R 2 '
        'E5 3 D5 1 B4 2 G4 2 A4 3 B4 1 A4 4 '
        'D4 2 G4 2 B4 2 D5 3 B4 1 D5 2 E5 2 R 2 '
        'G5 3 F#5 1 E5 2 D5 2 B4 2 A4 2 G4 4 '
        'R 8')


def song():
    toks = SONG.split()
    pairs = [(toks[i], int(toks[i + 1])) for i in range(0, len(toks), 2)]
    names = ['R'] + sorted({n for n, _ in pairs if n != 'R'}, key=lambda n: NOTE[n])
    w, r, n = [], [], []
    for name in names:
        f = NOTE.get(name, 500.0)
        t = round((CPU / f - 32) / 20)
        w.append(t // 2)
        r.append(t - t // 2)
        n.append(round(UNIT * CPU / (20 * t + 32)))
    assert len(pairs) * 2 < 256 and all(x <= 255 for x in w + r + n)
    data = [b for nm, d in pairs for b in (names.index(nm), d)] + [0, 0]
    return names, w, r, n, data


def emit(name, chunks):
    rev = chunks[::-1]
    return [f'{name}LEN = {len(chunks)}',
            f'{name}W: .byte ' + ','.join(str(c[0]) for c in rev),
            f'{name}R: .byte ' + ','.join(str(c[1]) for c in rev),
            f'{name}N: .byte ' + ','.join(str(c[2]) for c in rev)]


def main():
    out = ['; made by tools/mksounds.py: the sound effects (chunks: pulse on W, off R loops, N times)']
    out += emit('Rim', RIM)
    out += ['.ifndef NETV', 'NETV = 0', '.endif']
    for v, ch in enumerate(NET):
        out.append(f'.if NETV = {v}')
        out += emit('Net', ch)
        out.append('.endif')
    out += ['.ifndef WHV', 'WHV = 0', '.endif']
    for v, sg in enumerate(WHISTLE):
        out.append(f'.if WHV = {v}')
        out.append('Whistle: .byte ' + ','.join(f'{a},{b}' for a, b in sg) + ',0')
        out.append('.endif')
    out += ['.ifndef BZV', 'BZV = 0', '.endif']
    for v, sg in enumerate(BUZZER):
        out.append(f'.if BZV = {v}')
        out.append('Buzzer: .byte ' + ','.join(f'{a},{b},{c}' for a, b, c in sg) + ',0')
        out.append('.endif')
    names, w, r, n, data = song()
    out += ['; the title tune: ' + ' '.join(names),
            'MUSGAP = 6',
            'PitW: .byte ' + ','.join(map(str, w)),
            'PitR: .byte ' + ','.join(map(str, r)),
            'PitN: .byte ' + ','.join(map(str, n)),
            'Song: .byte ' + ','.join(map(str, data))]
    open(sys.argv[1], 'w').write('\n'.join(out) + '\n')
    print(sys.argv[1])


if __name__ == '__main__':
    main()
