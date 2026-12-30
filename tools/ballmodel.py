#!/usr/bin/env python3
"""The ball of src/ball.s in Python, the same integer arithmetic: Shoot (the aim and the error),
BallStep (one frame: the rim, the board, gravity, the floor, the walls, rolling) and AtRim.
State: a dict with the names of src/ballzp.s; 8.8 values as ints (x = bx * 256 + bxl)."""

RIMX0 = (118, 19)      # hoop 0 (right), hoop 1 (left)
RIMD, RIMZ = 127, 77
BOARDX, BOARDZ0, BOARDZ1 = 123, 72, 96
GRAV = 0x40
BHELD, BFLY, BFREE = 0, 1, 2
JUMPTOP = 10
DMIN, DMAX, XMAX = 66, 188, 136


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def rnd(st):
    """src/main.s Rnd: a 16-bit Galois LFSR (taps $B400), its low byte EOR the frame counter"""
    v = st['rnd']
    c = v & 1
    v >>= 1
    if c:
        v ^= 0xB400
    st['rnd'] = v
    return (v & 0xFF) ^ (st.get('frames', 0) & 0xFF)


def err(st):
    s = st['spread']
    if s == 0:
        return 0
    m = 2 * s + 1
    r = rnd(st)
    while r >= m:
        r -= m
    return (r - s) & 0xFF


def sdiv(delta, t):
    """delta in -255..255: delta * 256 / t, truncated toward zero, as the 6502 does"""
    q = (abs(delta) * 256) // t
    return s16(-q if delta < 0 else q)


def shoot(st, pjump):
    st['bstate'] = BFLY
    st['scored'] = 0
    st['spread'] = abs(pjump - JUMPTOP) // 2
    x0 = RIMX0[st['hoop']]
    dx = abs(x0 - st['bx'])
    st['spread'] += dx // 32
    tt = 22 + dx // 8
    e = err(st)
    tx = (e + x0) & 0xFF
    st['vx'] = sdiv(tx - st['bx'], tt) if True else 0
    e = err(st)
    td = (e + RIMD) & 0xFF
    st['vd'] = sdiv(td - st['bd'], tt)
    vz = sdiv(RIMZ - st['bz'], tt) + 32 * (tt - 1)
    st['vz'] = s16(vz)
    st['flight'] = tt


def at_rim(st):
    st['bstate'] = BFREE
    ex = (((st['x'] + 0x80) >> 8) - RIMX0[st['hoop']])
    ed = (((st['d'] + 0x80) >> 8) - RIMD)
    st['ex'], st['ed'] = ex & 0xFF, ed & 0xFF
    if abs(ex) >= 4 or abs(ed) >= 6:
        return
    if abs(ex) < 2 and abs(ed) < 3:
        st['scored'] += 1
        st['vx'] = st['vd'] = 0
        st['vz'] = -0x80
        st['points'][st['hoop']] += st.get('shotpts', 2)
        st['goal'] = st['hoop'] + 1
        return
    v = abs(st['vz']) >> 1
    st['vz'] = v
    st['vx'] = 0 if ex == 0 else (0x60 if ex > 0 else -0x60)
    st['vd'] = 0 if ed == 0 else (0x40 if ed > 0 else -0x40)


def asr(v, n):
    return v >> n          # Python's >> on negatives is arithmetic (floor), as cmp #$80 / ror


def ball_step(st):
    if st['bstate'] == BFLY:
        if st['flight'] == 0:
            at_rim(st)
        else:
            st['flight'] -= 1
    elif not st['scored']:
        st['hoop'] = 1 if (st['x'] >> 8) < 70 else 0       # the rim of its half
        if st['vz'] < 0 and st['z'] >= 0 and (st['z'] >> 8) >= RIMZ:
            nz = s16(st['z'] + st['vz'])
            if nz < 0 or (nz >> 8) < RIMZ:
                at_rim(st)
    # the boards
    xh = st['x'] >> 8
    if xh >= 70:
        hit = st['vx'] > 0 and BOARDX <= ((xh + 2) & 0xFF) < BOARDX + 3
    else:
        hit = st['vx'] < 0 and 14 <= xh < 17
    if hit:
        zh = (st['z'] >> 8) & 0xFF
        if st['z'] >= 0 and BOARDZ0 <= zh < BOARDZ1 \
                and (((st['d'] >> 8) - (RIMD - 8)) & 0xFF) < 17:
            st['vx'] = -(st['vx'] >> 1)
            st['bstate'] = BFREE
    st['x'] = (st['x'] + st['vx']) & 0xFFFF
    st['d'] = (st['d'] + st['vd']) & 0xFFFF
    st['z'] = s16(st['z'] + st['vz'])
    st['vz'] = s16(st['vz'] - GRAV)
    if st['z'] < 0:
        st['z'] = 0
        st['bstate'] = BFREE
        v = s16(-st['vz']) & 0xFFFF
        if (v >> 8) >= 1:
            st['thump'] = 8
        v >>= 1
        v = (v + (v >> 2)) & 0xFFFF
        if (v >> 8) == 0 and (v & 0xFF) < 0x80:
            v = 0
        st['vz'] = s16(v)
        for k in ('vx', 'vd'):
            st[k] = s16(st[k] - asr(st[k], 2))
    xh = st['x'] >> 8
    if xh >= 0xC0:
        st['x'] = 0
        st['vx'] = s16(-st['vx'])
    elif xh > XMAX:
        st['x'] = (XMAX << 8) | (st['x'] & 0xFF)
        st['vx'] = s16(-st['vx'])
    dh = st['d'] >> 8
    if dh < DMIN:
        st['d'] = (DMIN << 8) | (st['d'] & 0xFF)
        st['vd'] = s16(-st['vd'])
    elif dh > DMAX:
        st['d'] = (DMAX << 8) | (st['d'] & 0xFF)
        st['vd'] = s16(-st['vd'])
    if st['z'] == 0 and st['vz'] == 0:
        for k in ('vx', 'vd'):
            v = st[k]
            if -16 <= v < 16:
                st[k] = 0
            else:
                st[k] = s16(v - asr(v, 4))
