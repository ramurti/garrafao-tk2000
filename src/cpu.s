; --- the computer's players: keys made the same way the human's are read, so they follow the
; same rules (speed, jump, shot). Its level (1-3) changes how often it hesitates, how well it
; times its shots, how often it steals and blocks.
;   - with the ball: dribbles to a spot chosen at random in front of its hoop (going around the
;     defender), jumps and lets go near the top of the jump; after a while it shoots anyway;
;   - defending: stays between the ball and its own hoop; may jump at a shot (a block);
;   - a free ball: runs to it; a shot on its way: runs under the hoop for the rebound.

CpuSkip:  .byte 0, 3, 7, 0          ; per level: no move on frames with (frames & mask) = 0
CpuErr:   .byte 0, 4, 2, 1          ; the release's error, frames either way
CpuSteal: .byte 0, 3, 6, 12         ; the steal's chance per frame, /256
CpuBlock: .byte 0, 40, 90, 160      ; the chance of jumping at a shot, /256
CPUGAP  = 3                         ; the defender's distance: close enough to steal
OFFGAP  = 10                        ; from a man without the ball (2 against 2)
OffX:   .byte   88, 38              ; attacking without the ball: where to wait (per team)
CPUWAIT = 150                       ; frames of attack before it shoots anyway

CpuInit:
        lda     #0
        sta     pause
        lda     #2
        sta     level
        rts

; a new attack: the spot (its team attacks the left hoop)
CpuNewSpot:
        jsr     Rnd
        and     #31
        clc
        adc     #24
        sta     cspotx
        jsr     Rnd
        and     #31
        clc
        adc     #110
        sta     cspotd
        lda     #CPUWAIT
        sta     ctimer
        rts

; the keys of player cur
CpuKeys:
        lda     #0
        sta     ck
        ldx     cur
        lda     Pcharge,x           ; SPACE held with the ball (2 against 2): let go for a pass
        beq     @nochg
        lda     cwant
        bne     @put0
        lda     #KSPACE
        sta     ck
@put0:  jmp     @put
@nochg: lda     Pjump,x
        beq     @ground
        ; in the air: with the ball, SPACE is held until the release frame
        lda     Jball,x
        bne     @L1
        jmp     @put
@L1:
        lda     Pjump,x
        cmp     crel
        bcc     @L2
        jmp     @put
@L2:
        lda     #KSPACE
        sta     ck
        beq     @L3
        jmp     @put
@L3:
@ground:
        lda     bstate
        beq     @L4
        jmp     @loose
@L4:
        lda     holder
        cmp     cur
        bne     @L5
        jmp     @attack
@L5:
        eor     cur
        and     #1
        bne     @defend
        ; its teammate has the ball: get free on the other side, in front of the hoop
        txa
        and     #1
        tay
        lda     OffX,y
        sta     ctx
        ldy     holder
        lda     Py,y
        cmp     #RIMD
        lda     #96
        bcs     :+
        lda     #156
:       sta     ctd
        jmp     @go
@defend:
        ; defending: between its man and the hoop the man attacks; close to the holder
        lda     #OFFGAP
        sta     cgap
        lda     cur
        eor     #1
        tay
        cpy     holder
        bne     @mark
        lda     #CPUGAP
        sta     cgap
@mark:  lda     Py,y
        sta     ctd
        tya
        and     #1
        bne     :+
        lda     Px,y                ; home attacks the right hoop
        clc
        adc     cgap
        cmp     #XMAX
        bcc     @dx
        lda     #XMAX
        bne     @dx
:       lda     Px,y
        sec
        sbc     cgap
        bcs     @dx
        lda     #0
@dx:    sta     ctx
        ; a block: the holder has just jumped with the ball, near enough
        lda     Pjump,y
        bne     @L6
        jmp     @go
@L6:
        cmp     #6
        bcc     @L7
        jmp     @go
@L7:
        lda     Px,y
        sec
        sbc     Px,x
        clc
        adc     #10
        cmp     #21
        bcc     @L8
        jmp     @go
@L8:
        lda     Py,y
        sec
        sbc     Py,x
        clc
        adc     #8
        cmp     #17
        bcc     @L9
        jmp     @go
@L9:
        jsr     Rnd
        ldy     level
        cmp     CpuBlock,y
        bcc     @L10
        jmp     @go
@L10:
        lda     #KSPACE
        sta     ck
        jmp     @put
@loose: cmp     #BFLY
        bne     @free
        ldy     hoop                ; under the hoop of the shot
        lda     RebX,y
        sta     ctx
        lda     #RIMD-4
        sta     ctd
        jmp     @go
@free:  lda     np                  ; 2 against 2: the nearer of the team goes to the ball,
        cmp     #4                  ; the other marks its man
        bne     @chase
        lda     nocatcht            ; a pass on its way: the receiver goes to it, the passer
        beq     @near               ; does not
        lda     cur
        cmp     nocatch
        beq     @chase
        eor     nocatch
        and     #1
        beq     @markm
@near:  jsr     Dist
        sta     ctx
        txa
        eor     #2
        tax
        jsr     Dist
        ldx     cur
        cmp     ctx
        bcs     @chase
@markm: lda     #OFFGAP
        sta     cgap
        lda     cur
        eor     #1
        tay
        jmp     @mark
@chase: lda     bx                  ; to the ball
        sec
        sbc     #2
        bcs     :+
        lda     #0
:       sta     ctx
        lda     bd
        sta     ctd
        jmp     @go
@attack:
        lda     np                  ; 2 against 2: a pass after 1 s, one time in two
        cmp     #4
        bne     @nopass
        lda     ctimer
        cmp     #CPUWAIT-30
        bne     @nopass
        jsr     Rnd
        cmp     #128
        bcs     @nopass
        lda     Prevk,x
        and     #KSPACE
        bne     @nopass
        lda     #1
        sta     cwant
        lda     #KSPACE
        sta     ck
        dec     ctimer
        jmp     @put
@nopass:
        lda     ctimer
        beq     @shoot
        dec     ctimer
        lda     cspotx
        sta     ctx
        lda     cspotd
        sta     ctd
        ; near the spot: shoot
        lda     Px,x
        sec
        sbc     ctx
        clc
        adc     #2
        cmp     #5
        bcs     @around
        lda     Py,x
        sec
        sbc     ctd
        clc
        adc     #3
        cmp     #7
        bcc     @shoot
@around:
        ; a defender close in front (on the hoop's side): go around it in depth
        ldy     #0
@d:     tya
        eor     cur
        and     #1
        beq     @nd
        lda     Px,x
        sec
        sbc     Px,y
        cmp     #14                 ; 0..13 pairs to its left
        bcs     @nd
        lda     Py,y
        sec
        sbc     Py,x
        clc
        adc     #10
        cmp     #21
        bcs     @nd
        lda     Py,y                ; away from it
        cmp     Py,x
        bcc     @down
        lda     Py,x
        sec
        sbc     #24
        bcs     :+
        lda     #YMIN
:       sta     ctd
        jmp     @nd
@down:  lda     Py,x
        clc
        adc     #24
        sta     ctd
@nd:    iny
        cpy     np
        bne     @d
        jmp     @go
@shoot: lda     Prevk,x             ; (SPACE must be a new press)
        and     #KSPACE
        beq     @L11
        jmp     @put
@L11:
        lda     #0
        sta     cwant
        lda     #KSPACE
        sta     ck
        ; the release: the top of the jump, give or take the level's error
        ldy     level
        lda     CpuErr,y
        sta     spread
        jsr     Err
        clc
        adc     #JUMPTOP
        sta     crel
        jmp     @put
@go:    ; the arrows towards (ctx, ctd), except on the frames the level skips
        ldy     level
        lda     CpuSkip,y
        beq     :+
        and     frames
        bne     @L12
        jmp     @put
@L12:
:       ldx     cur
        lda     Px,x
        sec
        sbc     ctx
        beq     @vd
        bcs     :+
        cmp     #$FF                ; (one pair off: close enough)
        beq     @vd
        lda     #KRIGHT
        bne     @hx
:       cmp     #1
        beq     @vd
        lda     #KLEFT
@hx:    ora     ck
        sta     ck
@vd:    lda     Py,x
        sec
        sbc     ctd
        bne     @L13
        jmp     @put
@L13:
        bcs     :+
        cmp     #$FE
        bcc     @L14
        jmp     @put
@L14:
        lda     #KDOWN
        bne     @hd
:       cmp     #2
        bcs     @L15
        jmp     @put
@L15:
        lda     #KUP
@hd:    ora     ck
        sta     ck
@put:   ldx     cur
        lda     ck
        sta     Keys,x
        rts
RebX:   .byte   108, 24             ; under each hoop: where to wait for the rebound

