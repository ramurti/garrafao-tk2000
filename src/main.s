; Garrafão: an original basketball game for the TK2000 II Color.
; Step 1: the court (layout A, tools/mkcourt.py) and the scoreboard.
; Step 2: one player (tools/mksprites.py) who runs in 8 directions, moved with the arrows.
; Step 3: the ball (src/ball.s): dribble, jump shot with an arc, rim, board, basket, rebound;
;         the bounce sound.
;
; Memory: code and data $4000-$9FFF; the two hi-res pages $2000 and $A000 (one is shown while
; the other is drawn, so nothing flickers); a clean copy of the court at $D000 (RAM under the
; ROM, RAMHI), used to erase the player.

        .setcpu "6502"

KBOUT   = $C000
KBIN    = $C010
VCOLOR  = $C050
PAGE1   = $C054         ; PAGE1 + 1: page 2
RAMHI   = $C05B         ; RAM at $C100-$FFFF
CLEAN   = $D0           ; the clean court's page (high byte)

; the player's limits: feet row and the figure's left pair
YMIN    = 68
YMAX    = 186
XMIN    = 0
XMAX    = 129           ; (the figure's 3 bytes stay inside the 40 columns)
FIGH    = 24            ; the figure's lines
YSTEP   = 2             ; lines a frame in depth (one pair sideways)
JUMPLEN = 20            ; frames in the air
JUMPTOP = 10            ; the frame at the top of the jump: the best moment to let go
SPKR    = $C030         ; toggles the speaker

        .zeropage
lzsrc:  .res 2
lzdst:  .res 2
lzptr:  .res 2
lzflags: .res 1
lzcount: .res 1
lzlen:  .res 1
ptr:    .res 2
glyph:  .res 2
col:    .res 1
row:    .res 1
tmp:    .res 1
scr:    .res 2              ; a screen line
cln:    .res 2              ; the same line of the clean court
msk:    .res 2              ; the figure's mask bytes
pic:    .res 2              ; the figure's picture bytes
px:     .res 1              ; the player: the figure's left pair (0-139)
py:     .res 1              ; the feet's row
facing: .res 1              ; 0 right, 1 left
step:   .res 1              ; the running cycle: counts frames
moving: .res 1
keys:   .res 1              ; bit 0 up, 1 down, 2 left, 3 right, 4 SPACE (1 = down)
back:   .res 1              ; the page being drawn: 0 = page 1 ($2000), 1 = page 2 ($A000)
pagehi: .res 1              ; its high byte offset: 0 or $80
oldcol: .res 2              ; per page: where the figure was drawn (to erase it)
oldtop: .res 2
frames: .res 2              ; frames drawn (to measure the speed)
lines:  .res 1
ow:     .res 1              ; the width in bytes of what is drawn or erased
dpage:  .res 1              ; DrawScore: the page's high byte offset (0, $80, CLEAN-$20)
prevk:  .res 1              ; the keys of the frame before
pjump:  .res 1              ; frames since the jump started (0: on the floor)
pz:     .res 1              ; the player's height over the floor (lines)
jball:  .res 1              ; the jump started with the ball (it ends in a shot)
oldbcol: .res 2             ; per page: where the ball was drawn ($FF: not drawn)
oldbtop: .res 2
thump:  .res 1              ; a bounce sound to play in this frame's wait
dirty:  .res 1              ; the score changed: redraw it
        .include "ballzp.s"

        .segment "CODE"

Start:  sei
        cld
        ldx     #$FF
        txs
        sta     VCOLOR
        sta     PAGE1
        lda     #<Court
        sta     lzsrc
        lda     #>Court
        sta     lzsrc+1
        lda     #$00
        sta     lzdst
        lda     #$20
        sta     lzdst+1
        jsr     Unlz
        ; the scoreboard: home 00, clock, visitors 00
        lda     #0
        sta     scoreH
        sta     scoreV
        lda     #$02
        sta     clockM
        lda     #$00
        sta     clockS
        sta     dpage
        jsr     DrawScore
        ; page 2 and the clean court get a copy of page 1
        sta     RAMHI
        lda     #$20
        sta     ptr+1
        lda     #0
        sta     ptr
        sta     scr
        sta     cln
        lda     #$A0
        sta     scr+1
        lda     #CLEAN
        sta     cln+1
        ldy     #0
@copy:  lda     (ptr),y
        sta     (scr),y
        sta     (cln),y
        iny
        bne     @copy
        inc     scr+1
        inc     cln+1
        inc     ptr+1
        lda     ptr+1
        cmp     #$40
        bne     @copy
        ; the player at the left of the centre, facing right
        lda     #50
        sta     px
        lda     #140
        sta     py
        lda     #0
        sta     facing
        sta     step
        sta     frames
        sta     frames+1
        ldx     #1
@old:   lda     #20                 ; anything inside the screen: erasing it is harmless
        sta     oldcol,x
        lda     #100
        sta     oldtop,x
        dex
        bpl     @old
        lda     #$FF
        sta     oldbtop
        sta     oldbtop+1
        lda     #0
        sta     pjump
        sta     pz
        sta     prevk
        sta     thump
        sta     dirty
        jsr     BallInit
        lda     #1                  ; page 1 is shown: draw on page 2
        sta     back
        lda     #$80
        sta     pagehi

; --- the frame: keys, the move, erase and draw on the hidden page, show it ------------------
Frame:  jsr     ReadKeys
        jsr     Rnd
        jsr     Jump
        lda     pjump
        bne     :+
        jsr     Move
:       jsr     BallUpdate
        lda     keys
        sta     prevk
        ; erase where the player and the ball were drawn on this page, then draw them, the one
        ; further away first
        ldx     back
        lda     oldcol,x
        sta     col
        lda     oldtop,x
        sta     row
        lda     #3
        sta     ow
        lda     #FIGH
        sta     lines
        jsr     Erase
        ldx     back
        lda     oldbtop,x
        cmp     #$FF
        beq     :+
        sta     row
        lda     oldbcol,x
        sta     col
        lda     #2
        sta     ow
        lda     #5
        sta     lines
        jsr     Erase
:       lda     bd
        cmp     py
        bcc     :+
        jsr     DrawPlayer
        jsr     DrawBall
        jmp     @shown
:       jsr     DrawBall
        jsr     DrawPlayer
@shown: ldx     back                ; show the page just drawn
        lda     PAGE1,x
        txa
        eor     #1
        sta     back
        lda     pagehi
        eor     #$80
        sta     pagehi
        inc     frames
        bne     :+
        inc     frames+1
:       lda     dirty
        beq     :+
        jsr     ScoreAll
:       jsr     Wait
        jmp     Frame

; the speed: a fixed wait after the work. The bounce sound is played inside it: the same time,
; spent clicking the speaker.
WAITN   = 21                        ; chunks of about 1.3 ms
Wait:   ldx     #WAITN
@o:     lda     thump
        beq     @quiet
        dec     thump
        jsr     Thump               ; (one chunk's time)
        jmp     @n
@quiet: ldy     #0
@i:     dey
        bne     @i
@n:     dex
        bne     @o
        rts

; one chunk of the bounce: 8 slots of ~160 cycles; in each the speaker clicks or not, at random,
; less often as the sound dies (thump counts down): a dull knock, our own
Thump:  ldy     #8
@s:     jsr     Rnd
        and     #$0F
        cmp     thump               ; thump: 6 .. 0, the chance of a click goes down with it
        bcs     @no
        bit     SPKR
        jmp     @d
@no:    nop
        nop
        nop
@d:     txa
        pha
        ldx     #24
:       dex
        bne     :-
        pla
        tax
        dey
        bne     @s
        rts

; the scoreboard on both pages and the clean court
ScoreAll:
        lda     #0
        sta     dirty
        sta     dpage
        jsr     DrawScore
        lda     #$80
        sta     dpage
        jsr     DrawScore
        lda     #CLEAN-$20
        sta     dpage
        jmp     DrawScore

; the 8-bit random number (a Galois LFSR)
Rnd:    lda     rnd
        asl
        bcc     :+
        eor     #$1D
:       sta     rnd
        rts

; --- the jump: SPACE pressed on the floor starts it; with the ball, letting SPACE go (or the
; landing) shoots ---------------------------------------------------------------------------
Jump:   lda     pjump
        bne     @air
        lda     keys
        and     #$10
        beq     @out
        lda     prevk
        and     #$10
        bne     @out                ; (held from before: not a new press)
        lda     #1
        sta     pjump
        lda     bstate              ; holding the ball?
        cmp     #BHELD
        bne     :+
        lda     #1
        .byte   $2C                 ; (bit abs: skips the next lda)
:       lda     #0
        sta     jball
        jmp     @z
@air:   inc     pjump
        lda     jball
        beq     @land
        lda     bstate
        cmp     #BHELD
        bne     @land
        lda     keys                ; SPACE let go, or the landing: the shot
        and     #$10
        beq     @shoot
        lda     pjump
        cmp     #JUMPLEN
        bcc     @land
@shoot: lda     #0
        sta     jball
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
JumpZ:  .byte   0, 3, 5, 7, 9, 10, 11, 12, 13, 13, 14, 13, 13, 12, 11, 10, 9, 7, 5, 3, 0

; --- the keys: the arrows and SPACE (keyboard matrix: row out, column 0 in) ------------------
ReadKeys:
        lda     #0
        sta     keys
        ldx     #4
@k:     lda     KeyRow,x
        sta     KBOUT
        lda     KBIN
        lsr
        rol     keys
        dex
        bpl     @k
        rts
KeyRow: .byte   $40, $20, $08, $10, $04         ; UP, DOWN, LEFT, RIGHT, SPACE (bit 0..4)

; --- the move: one pair sideways and one line in depth a frame; the running cycle -----------
Move:   lda     #0
        sta     moving
        lda     keys
        and     #$01                ; up: away from us
        beq     :+
        lda     py
        cmp     #YMIN+YSTEP
        bcc     :+
        sbc     #YSTEP
        sta     py
        inc     moving
:       lda     keys
        and     #$02                ; down: towards us
        beq     :+
        lda     py
        cmp     #YMAX
        bcs     :+
        adc     #YSTEP
        sta     py
        inc     moving
:       lda     keys
        and     #$04                ; left
        beq     :+
        lda     #1
        sta     facing
        lda     px
        cmp     #XMIN+1
        bcc     :+
        dec     px
        inc     moving
:       lda     keys
        and     #$08                ; right
        beq     :+
        lda     #0
        sta     facing
        lda     px
        cmp     #XMAX
        bcs     :+
        inc     px
        inc     moving
:       lda     moving
        beq     :+
        inc     step
        rts
:       lda     #0                  ; standing: the cycle starts again
        sta     step
        rts

; --- erase: ow bytes x lines lines at (col, row) of the hidden page, from the clean court ---
Erase:  ldx     row
@l:     lda     RowLo,x
        clc
        adc     col
        sta     scr                 ; (never a carry: a line starts at most at $xxD0)
        sta     cln
        lda     RowHi,x
        adc     #CLEAN-$20
        sta     cln+1
        lda     RowHi,x
        adc     pagehi
        sta     scr+1
        ldy     #0
:       lda     (cln),y
        sta     (scr),y
        iny
        cpy     ow
        bne     :-
        inx
        dec     lines
        bne     @l
        rts

; --- draw the player on the hidden page and remember where -----------------------------------
DrawPlayer:
        ; the figure: facing * 6 + pose (0 standing; 1-4 running, a pose every 4 frames; 5 jump)
        lda     pjump
        beq     :+
        lda     #5
        bne     @pose
:       lda     step
        beq     @pose
        lsr
        lsr
        and     #3
        clc
        adc     #1
@pose:  ldx     facing
        beq     :+
        clc
        adc     #6
:       sta     tmp                 ; figure * 7 + shift
        asl
        asl
        asl
        sec
        sbc     tmp
        ldx     px
        clc
        adc     ShiftOf,x
        tay
        lda     SprLo,y
        sta     msk
        lda     SprHi,y
        sta     msk+1
        lda     ColOf,x
        sta     col
        lda     py                  ; the top line: feet - 23 - the jump's height
        sec
        sbc     #FIGH-1
        sec
        sbc     pz
        sta     row
        ldx     back
        sta     oldtop,x
        lda     col
        sta     oldcol,x
        lda     #3
        sta     ow
        lda     #FIGH
        sta     lines
        jmp     DrawObj

; the ball (3 pairs x 5 lines, its bottom at row bd - bz); not drawn when it is above the court
DrawBall:
        ldx     back
        lda     #$FF
        sta     oldbtop,x
        lda     bz
        bmi     @out
        lda     bd
        sec
        sbc     bz
        bcc     @out
        sbc     #4
        bcc     @out
        cmp     #13                 ; (under the scoreboard)
        bcc     @out
        sta     row
        sta     oldbtop,x
        ldy     bx
        lda     ColOf,y
        sta     col
        sta     oldbcol,x
        ldx     ShiftOf,y
        lda     BallLo,x
        sta     msk
        lda     BallHi,x
        sta     msk+1
        lda     #2
        sta     ow
        lda     #5
        sta     lines
        jmp     DrawObj
@out:   rts

; draw: ow bytes x lines lines at (col, row) of the hidden page; msk -> the mask bytes, the
; picture bytes after them (screen = screen AND mask OR picture)
DrawObj:
        ldx     ow                  ; pic = msk + ow * lines
        lda     #0
:       clc
        adc     lines
        dex
        bne     :-
        clc
        adc     msk
        sta     pic
        lda     msk+1
        adc     #0
        sta     pic+1
        ldx     row
@l:     lda     RowLo,x
        clc
        adc     col
        sta     scr
        lda     RowHi,x
        adc     pagehi
        sta     scr+1
        ldy     #0
:       lda     (scr),y
        and     (msk),y
        ora     (pic),y
        sta     (scr),y
        iny
        cpy     ow
        bne     :-
        lda     msk
        clc
        adc     ow
        sta     msk
        bcc     :+
        inc     msk+1
:       lda     pic
        clc
        adc     ow
        sta     pic
        bcc     :+
        inc     pic+1
:       inx
        dec     lines
        bne     @l
        rts

        .include "ball.s"

; --- the scoreboard: line 2, home score at column 2, the clock at 16, visitors at 33; a
; coloured bar under each score (cyan home, red visitors)
DrawScore:
        lda     scoreH
        ldx     #2
        jsr     Bcd2
        lda     clockM
        and     #$0F
        ldx     #16
        jsr     Digit
        lda     #10                 ; ':'
        ldx     #17
        jsr     Digit
        lda     clockS
        ldx     #18
        jsr     Bcd2
        lda     scoreV
        ldx     #34
        jsr     Bcd2
        ldx     #2
        lda     #$D5                ; cyan: pairs 10, palette 1 (even column)
        ldy     #$AA                ; (odd column)
        jsr     Bar
        ldx     #34
        lda     #$AA                ; red: pairs 01, palette 1 (even column)
        ldy     #$D5
        jmp     Bar

Bar:    sta     tmp                 ; columns x, x+1 on lines 10 and 11
        sty     col
        .repeat 2, L
        lda     RowLo + 10 + L
        sta     ptr
        lda     RowHi + 10 + L
        clc
        adc     dpage
        sta     ptr+1
        txa
        tay
        lda     tmp
        sta     (ptr),y
        iny
        lda     col
        sta     (ptr),y
        .endrepeat
        rts

; two BCD digits of A at column x
Bcd2:   pha
        lsr
        lsr
        lsr
        lsr
        jsr     Digit
        inx
        pla
        and     #$0F
        ; (falls into Digit)

; digit A (0-9, 10 = ':') at column x, lines 2-8, white; X kept
Digit:  sta     tmp
        asl
        asl
        asl
        sec
        sbc     tmp                 ; 7 bytes a glyph
        clc
        adc     #<Font
        sta     glyph
        lda     #>Font
        adc     #0
        sta     glyph+1
        stx     col
        lda     #0
        sta     row
@l:     lda     row
        clc
        adc     #2
        tay
        lda     RowLo,y
        sta     ptr
        lda     RowHi,y
        clc
        adc     dpage
        sta     ptr+1
        ldy     row
        lda     (glyph),y
        sta     tmp
        lda     col                 ; an odd column starts in the middle of a pixel pair:
        lsr                         ; the glyph one pixel to the right keeps it white
        lda     tmp
        bcc     :+
        asl
        and     #$7F
:       ldy     col
        sta     (ptr),y
        inc     row
        lda     row
        cmp     #7
        bne     @l
        ldx     col
        rts

; --- tools/lz.py data from (lzsrc) to (lzdst)
Unlz:   ldy     #0
@group: lda     (lzsrc),y
        sta     lzflags
        jsr     @next
        lda     #8
        sta     lzcount
@item:  lsr     lzflags
        bcs     @match
        lda     (lzsrc),y           ; a literal
        sta     (lzdst),y
        jsr     @next
        inc     lzdst
        bne     @done
        inc     lzdst+1
        jmp     @done
@match: lda     (lzsrc),y           ; offset low
        sta     lzptr
        jsr     @next
        lda     (lzsrc),y           ; offset high << 4 | length - 3
        jsr     @next
        pha
        and     #$0F
        clc
        adc     #3
        sta     lzlen
        pla
        lsr
        lsr
        lsr
        lsr
        sta     lzptr+1
        ora     lzptr
        bne     :+
        rts                         ; offset 0: the end
:       sec                         ; lzptr = lzdst - offset
        lda     lzdst
        sbc     lzptr
        sta     lzptr
        lda     lzdst+1
        sbc     lzptr+1
        sta     lzptr+1
        ldx     lzlen
:       lda     (lzptr),y
        sta     (lzdst),y
        inc     lzptr
        bne     :+
        inc     lzptr+1
:       inc     lzdst
        bne     :+
        inc     lzdst+1
:       dex
        bne     :---
@done:  dec     lzcount
        bne     @item
        jmp     @group
@next:  inc     lzsrc
        bne     :+
        inc     lzsrc+1
:       rts

        .segment "RODATA"
; our own digits, drawn in whole pixel pairs so they stay white (bit 0 = the leftmost pixel)
Font:   ; 3 cells of 2 pixels (pixel pairs), 7 lines: bits 2i, 2i+1 = cell i
        .byte $3F,$33,$33,$33,$33,$33,$3F   ; 0
        .byte $0C,$0F,$0C,$0C,$0C,$0C,$3F   ; 1
        .byte $3F,$30,$30,$3F,$03,$03,$3F   ; 2
        .byte $3F,$30,$30,$3C,$30,$30,$3F   ; 3
        .byte $33,$33,$33,$3F,$30,$30,$30   ; 4
        .byte $3F,$03,$03,$3F,$30,$30,$3F   ; 5
        .byte $3F,$03,$03,$3F,$33,$33,$3F   ; 6
        .byte $3F,$30,$30,$30,$30,$30,$30   ; 7
        .byte $3F,$33,$33,$3F,$33,$33,$3F   ; 8
        .byte $3F,$33,$33,$3F,$30,$30,$3F   ; 9
        .byte $00,$0C,$0C,$00,$0C,$0C,$00   ; :
RowLo:
        .repeat 192, I
        .byte <($2000 + ((I & 7) << 10) + ((I & $38) << 4) + (I >> 6) * 40)
        .endrepeat
RowHi:
        .repeat 192, I
        .byte >($2000 + ((I & 7) << 10) + ((I & $38) << 4) + (I >> 6) * 40)
        .endrepeat
; the figure's byte column and shift for each pair x (the first pair at pixel 2x mod 7)
ColOf:
        .repeat 140, I
        .byte (2 * I) / 7
        .endrepeat
ShiftOf:
        .repeat 140, I
        .byte (2 * I) .mod 7
        .endrepeat
Court:  .incbin "build/court.lz"
        .include "build/sprites.inc"

        .bss
scoreH: .res 1
scoreV: .res 1
clockM: .res 1
clockS: .res 1
