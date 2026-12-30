#!/usr/bin/env python3
"""Disassembles the 2K cartridge (reference/basketball.a26, at $F000) into dasm source.

Code = what the simulator ran (build/coverage.json, tools/reference/coverage.py) plus what a
static trace reaches from the vectors; the rest is data (.byte). Labels: Lxxxx for jump and
branch targets and ROM addresses used as operands. TIA and RIOT registers by name (read names
for loads and compares, write names for stores). Zero page addresses used with an absolute
mode keep it (.w), so the source assembles to the same bytes (tools/check: build/ref).

Usage: dis2600.py output.asm [--tk]

--tk: the version that runs on the TK2000 (src/main.s .incbin's it at $4000): ORG $4000 and,
instead of waiting for the timer and drawing the picture (WaitVblank and the kernel), a jump to
TK_FRAME ($4803, src/main.s), which draws and comes back to Overscan.
"""
import json
import os
import sys

from py65.devices.mpu6502 import MPU

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ORG = 0xF000
TK = '--tk' in sys.argv
TK_ORG, TK_FRAME, TK_HOOK, TK_HOOK_END = 0x4000, 0x4803, 0xF051, 0xF056
rom = open(os.path.join(ROOT, 'reference', 'basketball.a26'), 'rb').read()
SIZE = len(rom)
OPS = MPU().disassemble
LEN = {'imp': 1, 'acc': 1, 'imm': 2, 'zpg': 2, 'zpx': 2, 'zpy': 2, 'inx': 2, 'iny': 2, 'rel': 2,
       'abs': 3, 'abx': 3, 'aby': 3, 'ind': 3}

TIA_W = ('VSYNC VBLANK WSYNC RSYNC NUSIZ0 NUSIZ1 COLUP0 COLUP1 COLUPF COLUBK CTRLPF REFP0 REFP1 '
         'PF0 PF1 PF2 RESP0 RESP1 RESM0 RESM1 RESBL AUDC0 AUDC1 AUDF0 AUDF1 AUDV0 AUDV1 GRP0 GRP1 '
         'ENAM0 ENAM1 ENABL HMP0 HMP1 HMM0 HMM1 HMBL VDELP0 VDELP1 VDELBL RESMP0 RESMP1 HMOVE '
         'HMCLR CXCLR').split()
TIA_R = 'CXM0P CXM1P CXP0FB CXP1FB CXM0FB CXM1FB CXBLPF CXPPMM INPT0 INPT1 INPT2 INPT3 INPT4 INPT5'.split()
RIOT = {0x280: 'SWCHA', 0x281: 'SWACNT', 0x282: 'SWCHB', 0x283: 'SWBCNT', 0x284: 'INTIM',
        0x285: 'TIMINT', 0x294: 'TIM1T', 0x295: 'TIM8T', 0x296: 'TIM64T', 0x297: 'T1024T'}
# RAM names (the original's variables, $80-$D5), from reading the code and watching them in the
# simulator; '?' = not sure yet
RAM = {}
# routine names and a comment line for each
NAMES = {}
READS = {'LDA', 'LDX', 'LDY', 'BIT', 'CMP', 'CPX', 'CPY', 'AND', 'ORA', 'EOR', 'ADC', 'SBC'}


def byte(a):
    return rom[(a - ORG) % SIZE]


def operand(a, mode):
    if LEN[mode] == 2:
        return byte(a + 1)
    if LEN[mode] == 3:
        return byte(a + 1) | byte(a + 2) << 8
    return None


def target(a, mode, val):
    if mode == 'rel':
        return (a + 2 + (val - 256 if val >= 128 else val)) & 0xFFFF
    return val


cov = json.load(open(os.path.join(ROOT, 'build', 'coverage.json')))
starts = {ORG + o for o in cov['code']}
# static trace from the vectors (reset, BRK/IRQ) and from every instruction the simulator ran
todo = [byte(ORG + 0x7FC) | byte(ORG + 0x7FD) << 8, byte(ORG + 0x7FE) | byte(ORG + 0x7FF) << 8]
todo += sorted(starts)
seen = set()
while todo:
    a = todo.pop()
    while ORG <= a < ORG + SIZE and a not in seen:
        mn, mode = OPS[byte(a)]
        if mn == '???':
            break
        seen.add(a)
        val = operand(a, mode)
        if mode == 'rel' or (mn in ('JSR', 'JMP') and mode == 'abs'):
            todo.append(target(a, mode, val))
        if mn in ('JMP', 'RTS', 'RTI', 'BRK'):
            break
        a += LEN[mode]
starts |= seen
# instructions must not overlap: keep them in address order, the first one wins
code, owner = {}, {}
for a in sorted(starts):
    if a in owner:
        continue
    n = LEN[OPS[byte(a)][1]]
    if a + n > ORG + SIZE or any(a + i in owner for i in range(n)):
        continue
    code[a] = n
    for i in range(n):
        owner[a + i] = a

labels = {}
for a, n in code.items():
    mn, mode = OPS[byte(a)]
    val = operand(a, mode)
    if mode == 'rel' or (mode in ('abs', 'abx', 'aby', 'ind') and val >= ORG):
        t = target(a, mode, val)
        labels[t] = 'L%04X' % t
for t, (n, _) in NAMES.items():
    labels[t] = n
# vectors
for v in range(ORG + 0x7FA, ORG + 0x800, 2):
    t = byte(v) | byte(v + 1) << 8
    if ORG <= t < ORG + SIZE:
        labels.setdefault(t, 'L%04X' % t)


def ram_name(val):
    """A RAM address by name (or name+n inside a table)."""
    for base in range(val, 0x7F, -1):
        if base in RAM:
            n = val - base
            if n == 0:
                return RAM[base][0]
            return '%s+%d' % (RAM[base][0], n) if n < 6 else None
    return None


def name(a, mn, mode, val):
    """The operand text."""
    if mode in ('imp', 'acc'):
        return ''
    if mode == 'imm':
        return '#$%02X' % val
    if mode == 'rel':
        return labels[target(a, mode, val)]
    if mode in ('abs', 'abx', 'aby', 'ind') and val in labels:
        txt = labels[val]
    elif 0x80 <= val < 0x100 and ram_name(val):
        txt = ram_name(val)
    elif val < 0x80 and mode != 'ind' and not (val == 0 and mode in ('zpx', 'abx')):
        if mn in READS:
            txt = TIA_R[val & 0x0F] if (val & 0x0F) < len(TIA_R) and val < 0x10 else '$%02X' % val
        else:
            txt = TIA_W[val] if val < len(TIA_W) else '$%02X' % val
    elif val in RIOT:
        txt = RIOT[val]
    elif LEN[mode] == 3:
        txt = '$%04X' % val
    else:
        txt = '$%02X' % val
    suffix = {'zpx': ',X', 'abx': ',X', 'zpy': ',Y', 'aby': ',Y'}.get(mode, '')
    if mode == 'ind':
        return '(%s)' % txt
    if mode == 'inx':
        return '(%s,X)' % txt
    if mode == 'iny':
        return '(%s),Y' % txt
    return txt + suffix


out = ['; Basketball (Atari, 1978; study only), disassembled by tools/dis2600.py from reference/basketball.a26',
       '; (build/coverage.json: what the simulator ran). Assembles to the same 2048 bytes.', '',
       '        processor 6502', '']
for i, n in enumerate(TIA_W):
    out.append('%-15s = $%02X' % (n, i))
for i, n in enumerate(TIA_R):
    out.append('%-15s = $%02X' % (n, i))
for a, n in sorted(RIOT.items()):
    out.append('%-15s = $%04X' % (n, a))
out.append('')
for a, (n, c) in sorted(RAM.items()):
    out.append('%-15s = $%02X%s' % (n, a, '   ; ' + c if c else ''))
out.append('')
# labels that fall inside an instruction: equates
for t, l in sorted(labels.items()):
    if not (ORG <= t < ORG + SIZE) or (t in owner and owner[t] != t):
        out.append('%-15s = $%04X' % (l, t))
if TK:
    out.append('%-15s = $%04X   ; src/main.s: draw the frame, then JMP Overscan' % ('TK_FRAME', TK_FRAME))
out += ['', '        ORG $%04X' % (TK_ORG if TK else ORG), '']
a = ORG
data = []


def flush():
    while data:
        chunk = data[:8]
        del data[:8]
        out.append('        .byte ' + ','.join('$%02X' % byte(x) for x in chunk) +
                   ' ' * (40 - 6 * len(chunk)) + '; %04X' % chunk[0])


while a < ORG + SIZE:
    if a in labels:
        flush()
        if a in NAMES and NAMES[a][1]:
            out += ['', '; ' + NAMES[a][1]]
        out.append(labels[a])
    if TK and a == TK_HOOK:
        out.append('        JMP    TK_FRAME                 ; (TK2000: instead of the timer wait and the kernel)')
        a = TK_HOOK_END
        continue
    if a in code:
        flush()
        mn, mode = OPS[byte(a)]
        val = operand(a, mode)
        op = name(a, mn, mode, val)
        if LEN[mode] == 3 and val < 0x100:
            mn += '.w'
        text = '        %-6s %s' % (mn, op)
        raw = ' '.join('%02X' % byte(a + i) for i in range(code[a]))
        out.append('%-40s; %04X  %s' % (text.rstrip(), a, raw))
        a += code[a]
    else:
        data.append(a)
        if len(data) == 8 or a + 1 in labels or a + 1 in code:
            flush()
        a += 1
flush()
open(sys.argv[1], 'w').write('\n'.join(out) + '\n')
print('%d instructions, %d data bytes, %d labels' % (len(code), SIZE - len(owner), len(labels)))
