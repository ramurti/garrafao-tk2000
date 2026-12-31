; --- the players: each one's keys (the human's from the keyboard, the others' from the
; computer, src/cpu.s), the jump, the move; steals; the restart after a basket ---------------

Players:
        ldx     #0
@p:     stx     cur
        cpx     human
        beq     :+
        jsr     CpuKeys
:       ldx     cur
        lda     pause               ; after a basket everybody waits
        beq     :+
        lda     #0
        sta     Keys,x
:       jsr     LoadP
        jsr     Jump
        lda     pjump
        bne     :+
        jsr     Move
:       jsr     StoreP
        ldx     cur
        inx
        cpx     np
        bne     @p
        rts

; the tables' entries of player cur to the zero page and back
LoadP:  ldx     cur
        lda     Px,x
        sta     px
        lda     Pxf,x
        sta     pxf
        lda     Py,x
        sta     py
        lda     Facing,x
        sta     facing
        lda     Step,x
        sta     step
        lda     Pjump,x
        sta     pjump
        lda     Pz,x
        sta     pz
        lda     Jball,x
        sta     jball
        lda     Keys,x
        sta     keys
        lda     Prevk,x
        sta     prevk
        lda     Pcharge,x
        sta     charge
        rts
StoreP: ldx     cur
        lda     px
        sta     Px,x
        lda     pxf
        sta     Pxf,x
        lda     py
        sta     Py,x
        lda     facing
        sta     Facing,x
        lda     step
        sta     Step,x
        lda     pjump
        sta     Pjump,x
        lda     pz
        sta     Pz,x
        lda     jball
        sta     Jball,x
        lda     keys
        sta     Prevk,x
        lda     charge
        sta     Pcharge,x
        rts

; --- the jump: SPACE pressed on the floor starts it; with the ball, letting SPACE go (or the
; landing) shoots
TAPLEN  = 7                         ; 2 against 2: SPACE let go before this many frames: a pass
Jump:   lda     pjump
        bne     @air
        lda     charge
        bne     @charging
        lda     keys
        and     #KSPACE
        beq     @rts
        lda     prevk
        and     #KSPACE
        bne     @rts                ; (held from before: not a new press)
        lda     np                  ; with the ball in 2 against 2: a tap or a hold?
        cmp     #4
        bne     @jump
        jsr     HasBall
        bne     @jump
        lda     #1
        sta     charge
@rts:   rts
@charging:
        jsr     HasBall
        beq     :+
        lda     #0                  ; (the ball was lost meanwhile)
        sta     charge
        rts
:       lda     keys
        and     #KSPACE
        bne     @hold
        lda     #0                  ; let go: the pass
        sta     charge
        jmp     Pass
@hold:  inc     charge
        lda     charge
        cmp     #TAPLEN
        bcs     :+
        rts
:       lda     #0                  ; held: the jump shot
        sta     charge
@jump:  lda     #1
        sta     pjump
        lda     #0
        sta     jball
        lda     bstate              ; with the ball?
        bne     @z
        lda     holder
        cmp     cur
        bne     @z
        inc     jball
        jmp     @z
@air:   inc     pjump
        lda     jball
        beq     @land
        lda     bstate
        bne     @land
        lda     holder
        cmp     cur
        bne     @land
        lda     keys                ; SPACE let go, or the landing: the shot
        and     #KSPACE
        beq     @shoot
        lda     pjump
        cmp     #JUMPLEN
        bcc     @land
@shoot: lda     #0
        sta     jball
        lda     #$FF
        sta     holder
        lda     cur                 ; at the hoop of the shooter's team
        and     #1
        sta     hoop
        jsr     ShotPts
        jsr     Shoot
@land:  lda     pjump
        cmp     #JUMPLEN
        bcc     @z
        lda     #0
        sta     pjump
@z:     ldx     pjump
        lda     JumpZ,x
        sta     pz
@out:   rts
; 2 or 3 points: the feet (the figure's centre pair, the row) beyond the 3-point line of the
; hoop (build/three.inc, the line drawn on the court); behind the rim: 2
ShotPts:
        lda     #2
        sta     shotpts
        lda     py                  ; |row - RIMROW|
        sec
        sbc     #RIMROW
        bcs     :+
        eor     #$FF
        adc     #1
:       cmp     #64
        bcs     @out
        tay
        lda     px
        clc
        adc     #3
        sta     tmp
        ldx     hoop
        bne     @left
        lda     #HOOPFX0            ; the right hoop: the court is on its left
        sec
        sbc     tmp
        jmp     @cmp
@left:  lda     tmp
        sec
        sbc     #HOOPFX1
@cmp:   bcc     @out
        cmp     ThreeHW,y
        beq     @out
        bcc     @out
        inc     shotpts
@out:   rts

; Z set when player cur holds the ball
HasBall:
        lda     bstate
        bne     :+
        lda     holder
        cmp     cur
:       rts

JumpZ:  .byte   0, 3, 5, 7, 9, 10, 11, 12, 13, 13, 14, 13, 13, 12, 11, 10, 9, 7, 5, 3, 0

; --- the move: 1 1/3 pairs sideways and 2 lines in depth a frame; the running cycle
Move:   lda     #0
        sta     moving
        lda     keys
        and     #KUP                ; away from us
        beq     :+
        lda     py
        cmp     #YMIN+YSTEP
        bcc     :+
        sbc     #YSTEP
        sta     py
        inc     moving
:       lda     keys
        and     #KDOWN              ; towards us
        beq     :+
        lda     py
        cmp     #YMAX
        bcs     :+
        adc     #YSTEP
        sta     py
        inc     moving
:       lda     keys
        and     #KLEFT
        beq     @r
        lda     #1
        sta     facing
        inc     moving
        clc
        lda     pxf
        adc     #HFRAC
        sta     pxf
        lda     #0                  ; px - 1 - the fraction's carry
        rol
        eor     #$FF
        clc
        adc     px
        bcs     :+
        lda     #XMIN
:       sta     px
@r:     lda     keys
        and     #KRIGHT
        beq     @cyc
        lda     #0
        sta     facing
        inc     moving
        clc
        lda     pxf
        adc     #HFRAC
        sta     pxf
        lda     px
        adc     #1
        cmp     #XMAX+1
        bcc     :+
        lda     #XMAX
:       sta     px
@cyc:   lda     moving
        beq     :+
        inc     step
        rts
:       lda     #0                  ; standing: the cycle starts again
        sta     step
        rts

; --- steals: a player of the other team touching the one who dribbles, with the ball low,
; may take it. You get a wider touch and a higher ball than the computer, and a chance that
; depends on the level (as the computer's does)
StealHum: .byte 0, 40, 24, 12       ; your chance per frame, /256, per level (easy, medium, hard)
SBox:   .byte   4, 6                ; the touch: |dx| and |depth| at most (computer, you)
SLow:   .byte   5, 9                ; the ball lower than this (in the dribble's bounce)
Steal:  lda     stealwait
        beq     :+
        dec     stealwait
        rts
:       lda     bstate
        ora     goal
        bne     @x0
        ldx     holder
        lda     Pjump,x
        beq     @go
@x0:    rts
@go:    ldy     #0
@j:     tya
        eor     holder
        and     #1
        beq     @nj                 ; (the same team)
        lda     Pjump,y
        bne     @nj
        lda     #0                  ; the stealer: 0 the computer, 1 you
        cpy     human
        bne     :+
        lda     #1
:       sta     tmp2
        stx     tmp
        tax
        lda     bz
        cmp     SLow,x
        bcs     @nj1
        lda     SBox,x
        asl
        sta     sbox2               ; (2 * box)
        lda     SBox,x
        ldx     tmp
        clc                         ; |Px(y) - Px(x)| <= box
        adc     Px,y
        sec
        sbc     Px,x
        cmp     sbox2
        beq     :+
        bcs     @nj
:       ldx     tmp2
        lda     SBox,x
        ldx     tmp
        clc                         ; |Py(y) - Py(x)| <= box
        adc     Py,y
        sec
        sbc     Py,x
        cmp     sbox2
        beq     :+
        bcs     @nj
:       sty     tmp2
        jsr     Rnd
        ldy     tmp2
        ldx     level
        cpy     human
        bne     :+
        cmp     StealHum,x
        jmp     @try
:       cmp     CpuSteal,x
@try:   bcs     @nj1
        lda     #4                  ; a little knock
        sta     thump
        lda     #30
        sta     stealwait
        tya
        jmp     SetHolder
@nj1:   ldx     holder
@nj:    iny
        cpy     np
        bne     @j
@out:   rts

; --- after a basket (or when the shot clock runs out: main.s Clocks): a pause, then the other
; team restarts with the ball
PAUSE   = 45
Referee:
        lda     goal
        beq     @out
        lda     pause
        bne     @count
        lda     #PAUSE
        sta     pause
@out:   rts
@count: dec     pause
        bne     @out
        lda     goal                ; hoop 0 (goal 1) went in: the visitors restart
        and     #1
        ldx     #0
        stx     goal
        ; (falls into Restart)

; A = the team that gets the ball: its player near the centre on its own half, facing its
; hoop; the other in front of it
Restart:
        sta     tmp2
        jsr     SetLevel
        ldy     tmp2
        ldx     #0
@p:     lda     #0
        sta     Pxf,x
        sta     Step,x
        sta     Pjump,x
        sta     Pz,x
        sta     Jball,x
        sta     Keys,x
        sta     Prevk,x
        lda     #112                ; (2 against 2: the second pair nearer to us)
        cpx     #2
        bcc     :+
        lda     #148
:       sta     Py,x
        lda     #0
        sta     Pcharge,x
        txa
        and     #1
        cmp     tmp2
        bne     @def
        lda     RecvX,y
        sta     Px,x
        lda     RecvFace,y
        sta     Facing,x
        jmp     @n
@def:   lda     DefX,y
        sta     Px,x
        lda     RecvFace,y
        eor     #1
        sta     Facing,x
@n:     inx
        cpx     np
        bne     @p
        lda     #30
        sta     stealwait
        lda     tmp2                ; (player 0 or 1: the team's first player)
        jmp     SetHolder
RecvX:  .byte   50, 80
DefX:   .byte   74, 56
RecvFace: .byte 0, 1

; --- 2 against 2: you control the home player with the ball; otherwise the one nearest to the
; ball (the other one must be nearer by 8 to take over, so it does not flicker)
ChooseHuman:
        lda     np
        cmp     #4
        bne     @out
        lda     bstate
        bne     @near
        lda     holder
        lsr
        bcs     @near               ; (the visitors have it)
        lda     holder
        jmp     @set
@near:  ldx     human
        lda     Pjump,x
        bne     @out                ; (in the air: keep it)
        jsr     Dist
        clc
        adc     #8
        bcs     :+
        sta     tmp2                ; (the current one's distance + 8)
        lda     human
        eor     #2
        tax
        jsr     Dist
        cmp     tmp2
        bcs     @out
        txa
        jmp     @set
:       rts
@set:   cmp     human
        beq     @out
        tay
        ldx     human               ; the keys held go on with the new one
        lda     Prevk,x
        sta     Prevk,y
        lda     #0
        sta     Keys,x
        sty     human
@out:   rts

; player X's distance to the ball: |bx - (px + 2)| + |bd - py| / 2 (at most 255); X kept
Dist:   lda     Px,x
        clc
        adc     #2
        sec
        sbc     bx
        bcs     :+
        eor     #$FF
        adc     #1
:       sta     dsum
        lda     Py,x
        sec
        sbc     bd
        bcs     :+
        eor     #$FF
        adc     #1
:       lsr
        clc
        adc     dsum
        bcc     :+
        lda     #$FF
:       rts

; the computer's level: the menu's choice (1 easy, 2 medium, 3 hard)
SetLevel:
        lda     msel+2
        clc
        adc     #1
        sta     level
        rts
