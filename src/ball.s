; --- the ball ---------------------------------------------------------------------------------
; States: held by the player (dribbling, or over the head in a jump), a shot on its way (BFLY),
; free (BFREE: bouncing, rolling, after the rim or the board). The flight is simple physics in
; 8.8 fixed point: x, depth, height; gravity 1/4 line per frame per frame. A shot is aimed so
; that after tt frames it is at the rim (plus an error); then AtRim decides: in, rim or miss.
; tools/ballmodel.py is the same thing in Python; tools/testball.py checks one against the other.

BHELD   = 0
BFLY    = 1
BFREE   = 2
RIMD    = 127           ; the rims' depth (the posts stand on this floor row)
RIMZ    = 77            ; the rims' height over the floor
BOARDX  = 123           ; the right board's first pair (the left one: 16, its last)
BOARDZ0 = 72            ; the board's heights (lines over the floor at RIMD)
BOARDZ1 = 96
GRAV    = $40           ; 1/4 line per frame per frame
BALLDMIN = 66
BALLDMAX = 188
BALLXMAX = 136

; the ball's left pair when it is centred on each rim: hoop 0 (right: home attacks it),
; hoop 1 (left: the visitors)
RimX0:  .byte   118, 19

BallInit:
        lda     #0
        sta     nocatcht
        lda     #$5A
        sta     rnd
        lda     #$A5
        sta     rnd+1
        lda     #0
        sta     goal
        sta     hoop
        rts

; A: the player who gets the ball
SetHolder:
        sta     holder
        lda     #BHELD
        sta     bstate
        lda     #0
        sta     scored
        sta     drib
        sta     vxl
        sta     vxh
        sta     vdl
        sta     vdh
        sta     vzl
        sta     vzh
        lda     holder              ; the shot clock starts again for a new team, or after
        and     #1                  ; the ball touched the rim (not after a pass)
        tax
        cpx     shotteam
        bne     @new
        lda     rimtouch
        beq     @keep
@new:   stx     shotteam
        lda     #SHOTSEC
        sta     shotc
        lda     #0
        sta     rimtouch
        lda     dirty
        ora     #4
        sta     dirty
@keep:  lda     holder
        and     #1
        beq     :+
        jmp     CpuNewSpot          ; (the computer's team: where it will shoot from)
:       rts

; every frame, after the players moved
BallUpdate:
        lda     bstate
        bne     @free
        ldx     holder
        lda     #0
        sta     bxl
        sta     bdl
        sta     bzl
        lda     Pjump,x
        bne     @over
        ; dribbling: at the front hand, a bit nearer to us than the feet (drawn over the player)
        inc     drib
        lda     drib
        and     #15
        tay
        lda     DribZ,y
        sta     bz
        bne     :+
        lda     #8                  ; it touches the floor: the bounce
        sta     thump
:       lda     Facing,x
        bne     @left
        lda     Px,x
        clc
        adc     #5
        bne     @sx
@left:  lda     Px,x
        sec
        sbc     #1
        bcs     @sx
        lda     #0
@sx:    sta     bx
        lda     Py,x
        clc
        adc     #1
        sta     bd
        rts
@over:  lda     Px,x                ; in a jump: over the head
        clc
        adc     #2
        sta     bx
        lda     Py,x
        sta     bd
        lda     Pz,x
        clc
        adc     #FIGH+1
        sta     bz
        rts
@free:  jsr     BallStep
        lda     nocatcht
        beq     :+
        dec     nocatcht
:       lda     goal                ; (after a basket: nobody catches it)
        bne     @out
        ; a ball near enough to a player's hands is caught; a shot on its way only by a
        ; jumping player of the other team (a block)
        ldx     #0
@c:     lda     nocatcht            ; (a pass: its first frames only for the receiver)
        beq     :+
        cpx     nocatch
        bne     @nc
:       lda     bstate
        cmp     #BFLY
        bne     @try
        lda     Pjump,x
        beq     @nc
        txa
        and     #1
        cmp     hoop                ; (hoop = the shooter's team)
        beq     @nc
@try:   lda     bz
        bmi     @nc
        sec
        sbc     Pz,x
        bcc     :+
        cmp     #FIGH+4
        bcs     @nc
:       lda     bx
        sec
        sbc     Px,x
        clc
        adc     #1                  ; bx - (px + 2) in -3..3: (bx - px + 1) in 0..6
        cmp     #7
        bcs     @nc
        lda     bd
        sec
        sbc     Py,x
        clc
        adc     #4
        cmp     #9
        bcs     @nc
        lda     #20
        sta     stealwait
        txa
        jmp     SetHolder
@nc:    inx
        cpx     np
        bne     @c
@out:   rts

; --- the pass (2 against 2): from the holder's hand to its teammate's hands, an arc of tt =
; 8 + |dx| / 4 frames; in its first 10 frames only the receiver can catch it, then anyone who
; touches it (an interception: a long pass is risky)
PASSZ   = 12
Pass:   lda     holder
        eor     #2
        tay
        sty     nocatch
        lda     #10
        sta     nocatcht
        lda     #4                  ; a little knock
        sta     thump
        lda     #BFREE
        sta     bstate
        lda     #0
        sta     scored
        sta     bxl
        sta     bdl
        sta     bzl
        lda     #PASSZ
        sta     bz
        lda     Px,y                ; the teammate's hands
        clc
        adc     #2
        sta     ex
        lda     Py,y
        sta     ed
        lda     ex                  ; tt
        sec
        sbc     bx
        bcs     :+
        eor     #$FF
        adc     #1
:       lsr
        lsr
        clc
        adc     #8
        sta     tt
        lda     ex                  ; x
        sec
        sbc     bx
        ldx     #0
        bcs     :+
        dex
:       ldy     tt
        jsr     SDiv
        lda     num
        sta     vxl
        lda     dv
        sta     vxh
        lda     ed                  ; depth
        sec
        sbc     bd
        ldx     #0
        bcs     :+
        dex
:       ldy     tt
        jsr     SDiv
        lda     num
        sta     vdl
        lda     dv
        sta     vdh
        ldx     tt                  ; height: back at PASSZ after tt frames: 32 * (tt - 1)
        dex
        txa
        lsr
        lsr
        lsr
        sta     vzh
        txa
        and     #7
        asl
        asl
        asl
        asl
        asl
        sta     vzl
        rts

DribZ:  .byte   11, 11, 10, 8, 6, 4, 2, 0, 2, 4, 6, 8, 10, 11, 11, 11

; --- the shot: from over the head (bx, bd, bz) to the rim in tt frames, off by up to spread
Shoot:
        lda     #BFLY
        sta     bstate
        lda     #0
        sta     scored
        ; spread = |pjump - JUMPTOP| / 2 + |RIMX0 - bx| / 32
        lda     pjump
        sec
        sbc     #JUMPTOP
        bcs     :+
        eor     #$FF
        adc     #1
:       lsr
        sta     spread
        ldx     hoop
        lda     RimX0,x
        sec
        sbc     bx
        bcs     :+
        eor     #$FF
        adc     #1
:       sta     tmp                 ; |dx|
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc     spread
        sta     spread
        lda     tmp                 ; tt = 22 + |dx| / 8
        lsr
        lsr
        lsr
        clc
        adc     #22
        sta     tt
        ; x: (RIMX0 + error - bx) / tt
        jsr     Err
        clc
        ldx     hoop
        adc     RimX0,x
        sec
        sbc     bx
        ldx     #0
        bcs     :+
        dex                         ; (negative)
:       ldy     tt
        jsr     SDiv
        lda     num
        sta     vxl
        lda     dv
        sta     vxh
        ; depth: (RIMD + error - bd) / tt
        jsr     Err
        clc
        adc     #RIMD
        sec
        sbc     bd
        ldx     #0
        bcs     :+
        dex
:       ldy     tt
        jsr     SDiv
        lda     num
        sta     vdl
        lda     dv
        sta     vdh
        ; height: (RIMZ - bz) / tt + GRAV * (tt - 1) / 2  (so that it is at RIMZ after tt frames)
        lda     #RIMZ
        sec
        sbc     bz
        ldx     #0
        bcs     :+
        dex
:       ldy     tt
        jsr     SDiv
        ldx     tt                  ; + 32 * (tt - 1) = 8.8: hi (tt-1)/8, lo ((tt-1)&7)*32
        dex
        txa
        lsr
        lsr
        lsr
        sta     tmp
        txa
        and     #7
        asl
        asl
        asl
        asl
        asl
        clc
        adc     num
        sta     vzl
        lda     tmp
        adc     dv
        sta     vzh
        lda     tt
        sta     flight
        rts

; a random error in -spread..spread (A); 0 when spread is 0
Err:    lda     spread
        beq     @z
        asl
        sta     tmp                 ; 2 * spread + 1 values
        inc     tmp
        jsr     Rnd
:       cmp     tmp
        bcc     :+
        sbc     tmp
        bcs     :-
:       sec
        sbc     spread
@z:     rts

; signed (X:A, an integer from -255 to 255) * 256 / Y -> 8.8 in dv (high), num (low)
SDiv:   sty     dv
        stx     sgn
        cpx     #$80
        bcc     :+
        eor     #$FF
        clc
        adc     #1
:       sta     num                 ; |delta| / dv: the integer part
        lda     #0
        ldx     #8
@a:     asl     num
        rol
        cmp     dv
        bcc     :+
        sbc     dv
        inc     num
:       dex
        bne     @a
        ldy     num                 ; (the integer part)
        sty     tmp
        ldx     #0
        stx     num                 ; remainder * 256 / dv: the fraction
        ldx     #8
@b:     asl     num
        rol
        cmp     dv
        bcc     :+
        sbc     dv
        inc     num
:       dex
        bne     @b
        lda     tmp
        sta     dv                  ; dv = the integer part now
        lda     sgn
        bpl     @r
        lda     #0
        sec
        sbc     num
        sta     num
        lda     #0
        sbc     dv
        sta     dv
@r:     rts

; --- one frame of a ball that is not held
BallStep:
        lda     bstate
        cmp     #BFLY
        bne     @geo
        lda     flight
        bne     :+
        jsr     AtRim               ; the shot reached the rim
        jmp     @board
:       dec     flight
        jmp     @board
@geo:   lda     scored              ; a free ball falling through the rim's height
        bne     @board
        ldx     #0                  ; (the rim of its half)
        lda     bx
        cmp     #70
        bcs     :+
        inx
:       stx     hoop
        lda     vzh
        bpl     @board
        lda     bz
        bmi     @board
        cmp     #RIMZ
        bcc     @board
        lda     bzl
        clc
        adc     vzl
        lda     bz
        adc     vzh
        bmi     :+
        cmp     #RIMZ
        bcs     @board
:       jsr     AtRim
@board: ; a board: the ball going at it, its edge on it, at its height, near its depth
        lda     bx
        cmp     #70
        bcc     @lb
        lda     vxh                 ; the right one
        bmi     @move
        ora     vxl
        beq     @move
        lda     bx
        clc
        adc     #2
        cmp     #BOARDX
        bcc     @move
        cmp     #BOARDX+3
        bcs     @move
        bcc     @bz
@lb:    lda     vxh                 ; the left one: the ball's left pair on 14..16
        bpl     @move
        lda     bx
        cmp     #14
        bcc     @move
        cmp     #17
        bcs     @move
@bz:    lda     bz
        bmi     @move
        cmp     #BOARDZ0
        bcc     @move
        cmp     #BOARDZ1
        bcs     @move
        lda     bd
        sec
        sbc     #RIMD-8
        cmp     #17
        bcs     @move
        lda     vxh                 ; back at half the speed
        cmp     #$80
        ror     vxh
        ror     vxl
        jsr     NegVX
        lda     #BFREE
        sta     bstate
@move:  clc
        lda     bxl
        adc     vxl
        sta     bxl
        lda     bx
        adc     vxh
        sta     bx
        clc
        lda     bdl
        adc     vdl
        sta     bdl
        lda     bd
        adc     vdh
        sta     bd
        clc
        lda     bzl
        adc     vzl
        sta     bzl
        lda     bz
        adc     vzh
        sta     bz
        sec
        lda     vzl
        sbc     #GRAV
        sta     vzl
        lda     vzh
        sbc     #0
        sta     vzh
        ; the floor
        lda     bz
        bpl     @walls
        lda     #0
        sta     bz
        sta     bzl
        lda     #BFREE
        sta     bstate
        sec                         ; v = -vz
        lda     #0
        sbc     vzl
        sta     vzl
        lda     #0
        sbc     vzh
        sta     vzh
        cmp     #1                  ; a real bounce (at least 1 line a frame): the sound
        bcc     :+
        lda     #8
        sta     thump
:       lsr     vzh                 ; v / 2 + v / 8
        ror     vzl
        lda     vzh
        sta     tmp
        lda     vzl
        sta     num
        lsr     tmp
        ror     num
        lsr     tmp
        ror     num
        clc
        lda     vzl
        adc     num
        sta     vzl
        lda     vzh
        adc     tmp
        sta     vzh
        bne     :+
        lda     vzl
        cmp     #$80                ; under half a line a frame: it stops bouncing
        bcs     :+
        lda     #0
        sta     vzl
:       ldx     #vxl                ; each bounce slows it down: v -= v / 4
        jsr     Slow4
        ldx     #vdl
        jsr     Slow4
@walls: lda     bx
        cmp     #$C0
        bcs     @xneg
        cmp     #BALLXMAX+1
        bcc     @dw
        lda     #BALLXMAX
        sta     bx
        jsr     NegVX
        jmp     @dw
@xneg:  lda     #0
        sta     bx
        sta     bxl
        jsr     NegVX
@dw:    lda     bd
        cmp     #BALLDMIN
        bcs     :+
        lda     #BALLDMIN
        sta     bd
        jsr     NegVD
        jmp     @roll
:       cmp     #BALLDMAX+1
        bcc     @roll
        lda     #BALLDMAX
        sta     bd
        jsr     NegVD
@roll:  ; rolling on the floor: it slows down and stops
        lda     bz
        ora     bzl
        ora     vzh
        ora     vzl
        bne     @out
        ldx     #vxl
        jsr     Slow16
        ldx     #vdl
        jsr     Slow16
@out:   rts

NegVX:  sec
        lda     #0
        sbc     vxl
        sta     vxl
        lda     #0
        sbc     vxh
        sta     vxh
        rts
NegVD:  sec
        lda     #0
        sbc     vdl
        sta     vdl
        lda     #0
        sbc     vdh
        sta     vdh
        rts

; v -= v / 4 (the speed at zero page X, X+1; signed)
Slow4:  lda     1,x
        cmp     #$80
        ror
        sta     tmp
        lda     0,x
        ror
        sta     num
        lda     tmp
        cmp     #$80
        ror
        sta     tmp
        lda     num
        ror
        sta     num
        jmp     SubV
; v -= v / 16, and 0 when it is under 1/16
Slow16: lda     1,x
        beq     @pos
        cmp     #$FF
        bne     @go
        lda     0,x
        cmp     #$F0
        bcs     @zero
        bcc     @go
@pos:   lda     0,x
        cmp     #$10
        bcs     @go
@zero:  lda     #0
        sta     0,x
        sta     1,x
        rts
@go:    lda     1,x
        sta     tmp
        lda     0,x
        sta     num
        ldy     #4
:       lda     tmp
        cmp     #$80
        ror     tmp
        ror     num
        dey
        bne     :-
SubV:   sec
        lda     0,x
        sbc     num
        sta     0,x
        lda     1,x
        sbc     tmp
        sta     1,x
        rts

; --- the ball at the rim's height: in (2 points), the rim (it jumps up and out), or a miss
AtRim:  lda     #BFREE
        sta     bstate
        lda     bxl                 ; ex = round(x) - RIMX0, ed = round(depth) - RIMD
        asl
        lda     bx
        adc     #0
        sec
        ldx     hoop
        sbc     RimX0,x
        sta     ex
        lda     bdl
        asl
        lda     bd
        adc     #0
        sec
        sbc     #RIMD
        sta     ed
        lda     ex
        jsr     Abs
        cmp     #4
        bcs     @out                ; a miss
        tax
        lda     ed
        jsr     Abs
        cmp     #6
        bcs     @out
        inc     rimtouch            ; (the shot clock)
        cpx     #2
        bcs     @rim
        cmp     #3
        bcs     @rim
        ; in: it drops through the net
        inc     scored
        lda     #SNET               ; the swish
        jsr     PlaySnd
        lda     hoop                ; your basket: the crowd cheers
        bne     :+
        lda     #CROWDLEN
        sta     crowd
:
        lda     #0
        sta     vxl
        sta     vxh
        sta     vdl
        sta     vdh
        lda     #$80
        sta     vzl
        lda     #$FF
        sta     vzh                 ; -1/2
        sed
        clc
        ldx     hoop                ; (scoreH, scoreV)
        lda     scoreH,x
        adc     shotpts             ; 2 or 3
        sta     scoreH,x
        cld
        lda     #1
        sta     dirty
        inx
        stx     goal
@out:   rts
@rim:   lda     #SRIM               ; the clang
        jsr     PlaySnd
        lda     vzh                 ; up again at half the speed
        bpl     :+
        jsr     NegVZ
:       lsr     vzh
        ror     vzl
        lda     #0                  ; and away from the rim's centre
        sta     vxl
        sta     vxh
        sta     vdl
        sta     vdh
        lda     ex
        beq     @d
        bmi     :+
        lda     #$60
        sta     vxl
        bne     @d
:       lda     #$A0
        sta     vxl
        lda     #$FF
        sta     vxh
@d:     lda     ed
        beq     @r
        bmi     :+
        lda     #$40
        sta     vdl
        rts
:       lda     #$C0
        sta     vdl
        lda     #$FF
        sta     vdh
@r:     rts

NegVZ:  sec
        lda     #0
        sbc     vzl
        sta     vzl
        lda     #0
        sbc     vzh
        sta     vzh
        rts

Abs:    cmp     #$80
        bcc     :+
        eor     #$FF
        adc     #0                  ; (carry set: + 1)
:       rts
