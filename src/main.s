; Garrafão: an original basketball game for the TK2000 II Color.
; Step 1: the court (layout A, tools/mkcourt.py) and the scoreboard.
; Step 2: a player (tools/mksprites.py, src/shift.s) who runs in 8 directions with the arrows.
; Step 3: the ball (src/ball.s): dribble, jump shot with an arc, rim, board, basket, rebound;
;         the bounce sound.
; Step 4: the computer's player (src/cpu.s), steals and blocks, the ball to the other team
;         after a basket (src/players.s).
; Step 6: the sounds (tools/mksounds.py, the tone player in Wait), one at a time: the rim.
; Step 5b: 2 against 2: the pass (a short SPACE), you control the player with the ball or the
;         one nearest to it (a mark over its head), the computer moves the others.
; Step 5a: the menu (tools/mktext.py), the game clock, the shot clock (over the board of the
;         hoop being attacked), 3-point shots (the line from tools/mkcourt.py), the end of the
;         game.
;
; Memory: code and data from $4000; the figures' shifts after them up to $9FFF, then in
; $0800-$1FFF, $C100-$CFFF and $F000- (src/shift.s); the two hi-res pages $2000 and $A000 (one is shown
; while the other is drawn, so nothing flickers); a clean copy of the court at $D000 (RAM under
; the ROM, RAMHI), used to erase; variables in $0200-$07FF.

        .setcpu "6502"

KBOUT   = $C000
KBIN    = $C010
VCOLOR  = $C050
PAGE1   = $C054         ; PAGE1 + 1: page 2
RAMHI   = $C05B         ; RAM at $C100-$FFFF
SPKR    = $C030         ; toggles the speaker
CLEAN   = $D0           ; the clean court's page (high byte)

; the players' limits: the feet's row and the figure's left pair
YMIN    = 68
YMAX    = 186
XMIN    = 0
XMAX    = 129           ; (the figure's 3 bytes stay inside the 40 columns)
FIGH    = 24            ; the figure's lines
YSTEP   = 2             ; lines a frame in depth
HFRAC   = $55           ; sideways: 1 + 1/3 pairs a frame (the owner, 30/12/2026)
JUMPLEN = 20            ; frames in the air
JUMPTOP = 10            ; the frame at the top of the jump: the best moment to let go
NPMAX   = 4             ; players (2 now; 4 in 2 against 2)
KUP     = $01
KDOWN   = $02
KLEFT   = $04
KRIGHT  = $08
KSPACE  = $10
FPS     = 30            ; frames a second (the clocks)
SHOTSEC = $15           ; the shot clock, seconds (BCD)
SHOTROW = 23            ; its digits' top line, over the board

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
; the player being moved (a copy of its entries in the tables of src/players.s)
cur:    .res 1
px:     .res 1              ; the figure's left pair (0-139)
pxf:    .res 1              ; (its fraction)
py:     .res 1              ; the feet's row
facing: .res 1              ; 0 right, 1 left
step:   .res 1              ; the running cycle: counts frames
pjump:  .res 1              ; frames since the jump started (0: on the floor)
pz:     .res 1              ; the height over the floor (lines)
jball:  .res 1              ; the jump started with the ball (it ends in a shot)
keys:   .res 1              ; bit 0 up, 1 down, 2 left, 3 right, 4 SPACE (1 = down)
prevk:  .res 1              ; the keys of the frame before
moving: .res 1
charge: .res 1              ; frames SPACE has been held with the ball before the jump (2x2)
waitn:  .res 1              ; Wait's chunks (fewer with 4 players: more work per frame)
back:   .res 1              ; the page being drawn: 0 = page 1 ($2000), 1 = page 2 ($A000)
pagehi: .res 1              ; its high byte offset: 0 or $80
frames: .res 2              ; frames drawn (to measure the speed)
lines:  .res 1
ow:     .res 1              ; the width in bytes of what is drawn or erased
dpage:  .res 1              ; DrawScore: the page's high byte offset (0, $80, CLEAN-$20)
thump:  .res 1              ; a bounce sound to play in this frame's wait
dirty:  .res 1              ; the score changed: redraw it
np:     .res 1              ; the number of players
human:  .res 1              ; the player the keys move
dtop:   .res 1              ; Digit: the top line
off:    .res 2              ; DrawObj3
sndt:   .res 1              ; the sound effect playing: chunks left (0: none)
sndw:   .res 2              ; its tables (tools/mksounds.py): pulse on, off, periods
sndr:   .res 2
sndn:   .res 2
cw:     .res 1              ; (the chunk being played)
cr:     .res 1
cn:     .res 1
; src/shift.s
region: .res 1
blk:    .res 1
shteam: .res 1
shs:    .res 1
srow:   .res 1
m0:     .res 1
m1:     .res 1
mb0:    .res 1
mb1:    .res 1
m2:     .res 1              ; (mb2)
p0:     .res 1
p1:     .res 1
pb0:    .res 1
pb1:    .res 1
p2:     .res 1              ; (pb2)
        .include "ballzp.s"
        .include "cpuzp.s"

        .segment "CODE"

Start:  sei
        cld
        ldx     #$FF
        txs
        sta     RAMHI
        lda     #0
        sta     human
        sta     PAGE1               ; the title, while the figures are shifted: its packed
        lda     #<TitleLz           ; picture lies where the shifts go, so it is shown once
        sta     lzsrc
        lda     #>TitleLz
        sta     lzsrc+1
        lda     #$00
        sta     lzdst
        lda     #$20
        sta     lzdst+1
        jsr     Unlz
        jsr     MakeSprites
        sta     VCOLOR
        lda     #0
        sta     msel
        sta     msel+1
        sta     mrow
        lda     #1                  ; the level: medium
        sta     msel+2
:       jsr     ReadKeys            ; SPACE (pressed after the title showed) goes on
        and     #KSPACE
        bne     :-
        jsr     Music               ; (until SPACE)
        ; (falls into Menu)

; --- the menu: up/down choose the row, left/right the option, SPACE plays ---------------------
Menu:   ldx     #$FF                ; (also from the end of a game)
        txs
        sta     PAGE1
        lda     #<MenuLz
        sta     lzsrc
        lda     #>MenuLz
        sta     lzsrc+1
        lda     #$00
        sta     lzdst
        lda     #$20
        sta     lzdst+1
        jsr     Unlz
        jsr     MenuMarks
        jsr     ReadKeys
        sta     prevk
@loop:  ldx     #8                  ; (about 10 ms)
        jsr     Delay
        jsr     ReadKeys
        tay
        lda     prevk               ; the new presses
        eor     #$FF
        sty     prevk
        and     prevk
        beq     @loop
        sta     keys
        and     #KSPACE
        beq     @nosp
        jmp     NewGame
@nosp:  lda     keys                ; up/down: the row (round)
        and     #KUP
        beq     :+
        dec     mrow
        bpl     :+
        lda     #MENUROWS-1
        sta     mrow
:       lda     keys
        and     #KDOWN
        beq     :+
        inc     mrow
        lda     mrow
        cmp     #MENUROWS
        bcc     :+
        lda     #0
        sta     mrow
:       ldx     mrow                ; left/right: the option (no wrap)
        lda     keys
        and     #KLEFT
        beq     :+
        lda     msel,x
        beq     :+
        dec     msel,x
:       lda     keys
        and     #KRIGHT
        beq     :+
        lda     msel,x
        clc
        adc     #1
        cmp     MenuNOpt,x
        bcs     :+
        sta     msel,x
:       jsr     MenuMarks
        jmp     @loop

; the marks on page 1: a red block before the active row, a cyan bar under each chosen option
MenuMarks:
        ldx     #0
@r:     stx     i
        lda     MenuRowY,x
        sta     row
        lda     #7
        sta     lines
        lda     #0
        sta     col
        lda     #1
        sta     ow
        lda     #0
        cpx     mrow
        bne     :+
        lda     #$AA                ; red
:       sta     tmp
        sta     tmp2
        jsr     Fill
        ldx     i
        lda     MenuRowY,x
        clc
        adc     #10
        sta     row
        lda     #0
        sta     mopt
@o:     jsr     @bar
        inc     mopt
        lda     mopt
        ldx     i
        cmp     MenuNOpt,x
        bne     @o
        inx
        cpx     #MENUROWS
        bne     @r
        rts
@bar:   ldx     i                   ; option mopt of row i: its column, then chosen or not
        txa
        asl
        adc     i                   ; (carry clear: a small number)
        adc     mopt
        tay
        lda     MenuOptCol,y
        sta     col
        lda     MenuBarW,x
        sta     ow
        lda     msel,x
        cmp     mopt
        bne     @no
        lda     #$D5                ; cyan (even columns)
        ldy     #$AA
        bne     @f
@no:    lda     #0
        tay
@f:     sta     tmp
        sty     tmp2
        lda     #2
        sta     lines
        lda     row
        pha
        jsr     Fill
        pla
        sta     row
        rts

; fill ow bytes x lines lines at (col, row) of page 1: tmp in the even columns, tmp2 in the odd
Fill:   ldx     row
@l:     lda     RowLo,x
        sta     scr
        lda     RowHi,x
        sta     scr+1
        ldy     col
@c:     tya
        lsr
        lda     tmp
        bcc     :+
        lda     tmp2
:       sta     (scr),y
        iny
        tya
        sec
        sbc     col
        cmp     ow
        bne     @c
        inx
        dec     lines
        bne     @l
        rts

; X chunks of about 1.3 ms
Delay:  ldy     #0
:       dey
        bne     :-
        dex
        bne     Delay
        rts

; --- a new game with the menu's choices ------------------------------------------------------
NewGame:
        lda     #$02                ; 2 or 4 minutes
        ldx     msel+1
        beq     :+
        lda     #$04
:       sta     clockM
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
        sta     clockS
        sta     dpage
        jsr     DrawScore
        ; page 2 and the clean court get a copy of page 1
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
        lda     #0
        sta     frames
        sta     frames+1
        sta     thump
        sta     dirty
        sta     human
        sta     tick
        sta     rimtouch
        sta     sndt
        sta     whist
        lda     #$FF
        sta     shotteam
        ldx     msel                ; 1 or 2 against 2
        lda     NpOf,x
        sta     np
        lda     WaitOf,x
        sta     waitn
        ldx     #2*NPMAX-1
@old:   lda     #20                 ; anything inside the screen: erasing it is harmless
        sta     OldCol,x
        lda     #100
        sta     OldTop,x
        dex
        bpl     @old
        lda     #$FF
        sta     oldbtop
        sta     oldbtop+1
        jsr     BallInit
        jsr     CpuInit
        lda     #0                  ; home starts with the ball
        jsr     Restart
        lda     #1                  ; page 1 is shown: draw on page 2
        sta     back
        lda     #$80
        sta     pagehi

NpOf:   .byte   2, 4
WaitOf: .byte   WAITN, WAITN4

; --- the frame: keys, the moves, erase and draw on the hidden page, show it -----------------
Frame:  jsr     ChooseHuman         ; (src/players.s: 2 against 2)
        jsr     ReadKeys
        jsr     Rnd
        jsr     Players             ; (src/players.s: the computer's keys, jumps, moves)
        jsr     BallUpdate
        jsr     Steal
        jsr     Referee
        jsr     EraseAll
        jsr     DrawAll
        ldx     back                ; show the page just drawn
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
:       jsr     Clocks
        lda     dirty
        beq     :+
        jsr     ScoreAll
:       jsr     EndCheck
        lda     whist               ; the whistle stops the game a moment (in place of the wait)
        beq     :+
        jsr     Blow
        jmp     Frame
:       jsr     Wait
        jmp     Frame

; --- the clocks: a second every FPS frames ----------------------------------------------------
Clocks: inc     tick
        lda     tick
        cmp     #FPS
        bcc     @out
        lda     #0
        sta     tick
        lda     clockM              ; the game clock stops at 0:00
        ora     clockS
        beq     @shot
        sed
        sec
        lda     clockS
        sbc     #1
        bcs     :+
        lda     clockM              ; (carry clear: minus 1)
        sbc     #0
        sta     clockM
        lda     #$59
:       sta     clockS
        cld
        lda     dirty
        ora     #2
        sta     dirty
@shot:  ; the shot clock runs while a player holds the ball on the floor
        lda     bstate
        bne     @out
        lda     goal
        bne     @out
        ldx     holder
        lda     Pjump,x
        bne     @out
        lda     shotc
        beq     @out
        sed
        sec
        sbc     #1
        cld
        sta     shotc
        lda     dirty
        ora     #4
        sta     dirty
        lda     shotc
        bne     @out
        lda     shotteam            ; time is up: the ball to the other team, as after a
        clc                         ; basket (src/players.s Referee), with no points
        adc     #1
        sta     goal
        lda     #1                  ; and the whistle, once the board shows 00
        sta     whist
@out:   rts

; --- the end: 0:00 and no ball that can still go in --------------------------------------------
EndCheck:
        lda     clockM
        ora     clockS
        bne     @out
        lda     bstate
        cmp     #BFLY
        beq     @out                ; a shot on its way counts
        cmp     #BFREE
        bne     @held
        lda     scored
        bne     @held
        lda     bz
        bmi     @held
        cmp     #RIMZ-8             ; off the rim or the board, it may still fall in
        bcs     @out
@held:  lda     goal                ; a basket at the buzzer: show it a moment
        beq     GameOver
        lda     pause
        cmp     #PAUSE-30
        bcc     GameOver
@out:   rts

; the result over the court on both pages; SPACE goes back to the menu
GameOver:
        ldx     #2                  ; a draw
        lda     scoreH
        cmp     scoreV
        beq     :+
        ldx     #0                  ; you won
        bcs     :+
        inx                         ; the computer won
:       lda     BanLo,x
        sta     lzsrc
        lda     BanHi,x
        sta     lzsrc+1
        lda     #<Banner
        sta     lzdst
        lda     #>Banner
        sta     lzdst+1
        jsr     Unlz
        lda     #0
        jsr     @blit
        lda     #$80
        jsr     @blit
        jsr     Buzz                ; the buzzer (also the pause before SPACE counts)
@rel:   jsr     ReadKeys
        and     #KSPACE
        bne     @rel
@prs:   jsr     ReadKeys
        and     #KSPACE
        beq     @prs
        jmp     Menu
@blit:  sta     pagehi
        lda     #<Banner
        sta     ptr
        lda     #>Banner
        sta     ptr+1
        ldx     #BANROW
@l:     lda     RowLo,x
        clc
        adc     #BANCOL
        sta     scr
        lda     RowHi,x
        adc     pagehi
        sta     scr+1
        ldy     #BANW-1
:       lda     (ptr),y
        sta     (scr),y
        dey
        bpl     :-
        lda     ptr
        clc
        adc     #BANW
        sta     ptr
        bcc     :+
        inc     ptr+1
:       inx
        cpx     #BANROW+BANH
        bne     @l
        rts
BanLo:  .byte   <Ban0Lz, <Ban1Lz, <Ban2Lz
BanHi:  .byte   >Ban0Lz, >Ban1Lz, >Ban2Lz

; the speed: a fixed wait after the work. The bounce sound is played inside it: the same time,
; spent clicking the speaker.
WAITN   = 15                        ; chunks of about 1.3 ms (1 against 1)
WAITN4  = 5                         ; (2 against 2)
Wait:   ldx     waitn
@o:     lda     sndt                ; an effect first, then the bounce
        beq     @th
        dec     sndt
        jsr     Tone
        jmp     @n
@th:    lda     thump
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

; A = the effect (SRIM...): it starts now (in place of the one playing)
SRIM    = 0
SNET    = 1
PlaySnd:
        tax
        lda     SndWLo,x
        sta     sndw
        lda     SndWHi,x
        sta     sndw+1
        lda     SndRLo,x
        sta     sndr
        lda     SndRHi,x
        sta     sndr+1
        lda     SndNLo,x
        sta     sndn
        lda     SndNHi,x
        sta     sndn+1
        lda     SndLen,x
        sta     sndt
        rts
SndWLo: .byte   <RimW, <NetW
SndWHi: .byte   >RimW, >NetW
SndRLo: .byte   <RimR, <NetR
SndRHi: .byte   >RimR, >NetR
SndNLo: .byte   <RimN, <NetN
SndNHi: .byte   >RimN, >NetN
SndLen: .byte   RimLEN, NetLEN

; the whistle: a square wave, all at once (the game waits). Whistle: segments of a half period
; (L loops; bit 7 set: silent) and a count of periods, ended by a 0. A period is 10L+32 cycles.
Blow:   lda     #0
        sta     whist
        ldy     #0
@seg:   lda     Whistle,y
        beq     @end
        sta     cw
        lda     Whistle+1,y
        sta     cn
@p:     lda     cw
        bmi     :+
        bit     SPKR
:       and     #$7F
        tax
:       dex
        bne     :-
        lda     cw
        bmi     :+
        bit     SPKR
:       and     #$7F
        tax
:       dex
        bne     :-
        dec     cn
        bne     @p
        iny
        iny
        bne     @seg
@end:   rts

; the end buzzer, all at once: segments of a pulse on W, off R loops of 20 cycles, N periods
; (bit 7 of N set: silent), ended by a 0. A period is 20(W+R)+32 cycles.
Buzz:   ldy     #0
@seg:   lda     Buzzer,y
        beq     @end
        sta     cw
        lda     Buzzer+1,y
        sta     cr
        lda     Buzzer+2,y
        sta     cn
        and     #$80
        sta     binv                ; (silent)
        lda     cn
        and     #$7F
        sta     cn
        jsr     Pulse
        iny
        iny
        iny
        bne     @seg
@end:   rts

; cn periods of a pulse: on cw, off cr loops of 20 cycles (silent if binv); Y kept
Pulse:
@p:     lda     binv
        bne     :+
        bit     SPKR
:       ldx     cw
:       bit     $00
        bit     $00
        bit     $00
        nop
        nop
        nop
        dex
        bne     :-
        lda     binv
        bne     :+
        bit     SPKR
:       ldx     cr
:       bit     $00
        bit     $00
        bit     $00
        nop
        nop
        nop
        dex
        bne     :-
        dec     cn
        bne     @p
        rts

; the title's tune (our own, tools/mksounds.py), over and over until SPACE is pressed. Song:
; pairs (note, length in 1/16ths), a length 0 ends it; note 0 is a rest. A note's 1/16th is
; PitN periods of a pulse PitW on, PitR off; a short silence follows each note.
Music:  lda     #0
@top:   sta     mpos
@note:  ldy     mpos
        lda     Song+1,y
        beq     @top                ; (A = 0)
        sta     mlen
        ldx     Song,y
        iny
        iny
        sty     mpos
        lda     PitW,x
        sta     cw
        lda     PitR,x
        sta     cr
        txa
        sta     binv                ; (0: a rest, silent)
        dec     binv
        lda     #0
        cpx     #0
        beq     :+
        sta     binv
:
@unit:  lda     PitN,x
        sta     cn
        jsr     Pulse
        jsr     ReadKeys
        and     #KSPACE
        bne     @out
        ldx     mpos                ; (the note again: Song,mpos-2)
        dex
        dex
        lda     Song,x
        tax
        dec     mlen
        bne     @unit
        lda     #1                  ; the gap between notes
        sta     binv
        lda     #MUSGAP
        sta     cn
        jsr     Pulse
        jmp     @note
@out:   rts

; one chunk of the effect: N periods of a pulse, on W loops and off R loops; X kept
Tone:   txa
        pha
        ldy     sndt
        lda     (sndw),y
        sta     cw
        lda     (sndr),y
        sta     cr
        lda     (sndn),y
        sta     cn
@p:     bit     SPKR
        ldy     cw
:       dey
        bne     :-
        bit     SPKR
        ldy     cr
:       dey
        bne     :-
        dec     cn
        bne     @p
        pla
        tax
        rts

; one chunk of the bounce: 8 slots of ~160 cycles; in each the speaker clicks or not, at random,
; less often as the sound dies (thump counts down): a dull knock, our own
Thump:  ldy     #8
@s:     jsr     Rnd
        and     #$0F
        cmp     thump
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

; the parts of the scoreboard that changed (dirty: 1 the scores, 2 the clock, 4 the shot
; clock), on both pages and the clean court
ScoreAll:
        lda     dirty
        sta     dbits
        lda     #0
        sta     dirty
        sta     dpage
        jsr     @parts
        lda     #$80
        sta     dpage
        jsr     @parts
        lda     #CLEAN-$20
        sta     dpage
@parts: lda     dbits
        lsr
        bcc     :+
        jsr     DrawScores
:       lda     dbits
        and     #2
        beq     :+
        jsr     DrawClock
:       lda     dbits
        and     #4
        beq     :+
        jmp     DrawShot
:       rts

; a random byte: a 16-bit Galois LFSR (taps $B400), mixed with the frame counter (an 8-bit one
; read at fixed moments of a fixed frame repeated the same values: the computer never stole)
Rnd:    lsr     rnd+1
        ror     rnd
        bcc     :+
        lda     rnd+1
        eor     #$B4
        sta     rnd+1
:       lda     rnd
        eor     frames
        rts

; --- the keys: the arrows and SPACE (keyboard matrix: row out, column 0 in) ------------------
ReadKeys:
        lda     #0
        sta     tmp
        ldx     #4
@k:     lda     KeyRow,x
        sta     KBOUT
        lda     KBIN
        lsr
        rol     tmp
        dex
        bpl     @k
        lda     tmp
        ldx     human
        sta     Keys,x
        rts
KeyRow: .byte   $40, $20, $08, $10, $04         ; UP, DOWN, LEFT, RIGHT, SPACE (bit 0..4)

; --- erase what was drawn on this page (the players, the ball) from the clean court ----------
EraseAll:
        lda     back                ; OldCol/OldTop: page * NPMAX + player
        asl
        asl
        sta     tmp2
        lda     #0
        sta     i
@p:     lda     tmp2
        clc
        adc     i
        tax
        lda     OldCol,x
        sta     col
        lda     OldTop,x
        sta     row
        lda     #3
        sta     ow
        lda     #FIGH+4             ; (with the mark's lines over the head)
        sta     lines
        jsr     Erase3
        inc     i
        lda     i
        cmp     np
        bne     @p
        ldx     back
        lda     oldbtop,x
        cmp     #$FF
        beq     @out
        sta     row
        lda     oldbcol,x
        sta     col
        lda     #2
        sta     ow
        lda     #5
        sta     lines
        jmp     Erase
@out:   rts

; --- draw the players and the ball, the furthest first (the smaller row) ---------------------
HUMBONUS = 8
DrawAll:
        ldx     #0                  ; Depth: the players, then the ball
@dep:   lda     Py,x
        cpx     human               ; yours counts a little nearer: when two players stand
        bne     :+                  ; at about the same depth yours stays whole, on top,
        clc                         ; instead of the two swapping every frame
        adc     #HUMBONUS
:       sta     Depth,x
        lda     #0
        sta     Done,x
        inx
        cpx     np
        bne     @dep
        lda     bstate              ; the ball in your hands: the same bonus
        cmp     #BHELD
        bne     @bd
        lda     holder
        cmp     human
        bne     @bd
        lda     bd
        clc
        adc     #HUMBONUS
        bne     @bds
@bd:    lda     bd
@bds:   sta     Depth,x
        lda     #0
        sta     Done,x
        inx
        stx     nobj
@next:  ldx     #$FF                ; the undrawn one with the smallest depth
        lda     #$FF
        sta     tmp2
        ldy     #0
@f:     lda     Done,y
        bne     @nf
        lda     Depth,y
        cmp     tmp2
        bcc     :+
        cpx     #$FF
        bne     @nf
:       sta     tmp2
        tya
        tax
@nf:    iny
        cpy     nobj
        bne     @f
        cpx     #$FF
        beq     @out
        lda     #1
        sta     Done,x
        cpx     np
        beq     @ball
        stx     i
        jsr     DrawPlayer
        jmp     @next
@ball:  jsr     DrawBall
        jmp     @next
@out:   rts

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

; --- draw player i on the hidden page and remember where --------------------------------------
DrawPlayer:
        ; the figure: team * 12 + facing * 6 + pose (0 standing; 1-4 running, a pose every
        ; 4 frames; 5 jump)
        ldx     i
        lda     Pjump,x
        beq     :+
        lda     #5
        bne     @pose
:       lda     Step,x
        beq     @pose
        lsr
        lsr
        and     #3
        clc
        adc     #1
@pose:  ldy     Facing,x
        beq     :+
        clc
        adc     #6
:       sta     tmp
        txa
        and     #1                  ; the team: even players home, odd visitors
        beq     :+
        lda     #12
:       clc
        adc     tmp
        sta     tmp                 ; figure * 7 + shift
        asl
        asl
        asl
        sec
        sbc     tmp
        ldy     Px,x
        clc
        adc     ShiftOf,y
        tay
        lda     SprLo,y
        sta     msk
        lda     SprHi,y
        sta     msk+1
        ldy     Px,x
        lda     ColOf,y
        sta     col
        lda     Py,x                ; the top line: feet - 23 - the jump's height
        sec
        sbc     #FIGH-1
        sec
        sbc     Pz,x
        sta     row
        lda     back
        asl
        asl
        clc
        adc     i
        tax
        lda     row
        sec
        sbc     #4                  ; (the mark's place)
        sta     OldTop,x
        lda     col
        sta     OldCol,x
        lda     #3
        sta     ow
        lda     #FIGH
        sta     lines
        jsr     DrawObj3
        lda     np                  ; 2 against 2: the mark over the player you control
        cmp     #4
        bne     @out
        lda     i
        cmp     human
        bne     @out
        lda     row
        sec
        sbc     #4
        sta     row
        ldx     i
        ldy     Px,x
        ldx     ShiftOf,y
        lda     MarkLo,x
        sta     msk
        lda     MarkHi,x
        sta     msk+1
        lda     #3
        sta     ow
        lda     #3
        sta     lines
        jmp     DrawObj3
@out:   rts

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

; the same for 3 bytes wide (the players, the mark), faster: Y runs over the whole figure
; (mask at (msk),y, picture at (pic),y) and the screen pointer is moved back 3 bytes a line
DrawObj3:
        lda     lines               ; pic = msk + 3 * lines
        asl
        adc     lines
        adc     msk
        sta     pic
        lda     msk+1
        adc     #0
        sta     pic+1
        lda     col
        sta     off
        lda     #0
        sta     off+1
        tay
        ldx     row
@l:     lda     RowLo,x
        clc
        adc     off
        sta     scr
        lda     RowHi,x
        adc     off+1
        clc
        adc     pagehi
        sta     scr+1
        .repeat 3
        lda     (scr),y
        and     (msk),y
        ora     (pic),y
        sta     (scr),y
        iny
        .endrepeat
        lda     off
        sec
        sbc     #3
        sta     off
        bcs     :+
        dec     off+1
:       inx
        dec     lines
        bne     @l
        rts

; erase 3 bytes x lines lines at (col, row) of the hidden page, from the clean court
Erase3: ldx     row
@l:     lda     RowLo,x
        sta     scr
        sta     cln
        lda     RowHi,x
        clc
        adc     #CLEAN-$20
        sta     cln+1
        lda     RowHi,x
        adc     pagehi              ; (no carry: CLEAN-$20 + RowHi < $100)
        sta     scr+1
        ldy     col
        .repeat 3
        lda     (cln),y
        sta     (scr),y
        iny
        .endrepeat
        inx
        dec     lines
        bne     @l
        rts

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

        .include "players.s"
        .include "cpu.s"
        .include "ball.s"
        .include "shift.s"

; --- the scoreboard: line 2, home score at column 2, the clock at 16, visitors at 33; a
; coloured bar under each score (cyan home, red visitors)
DrawScore:
        jsr     DrawClock
DrawScores:
        lda     #2
        sta     dtop
        lda     scoreH
        ldx     #2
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

DrawClock:
        lda     #2
        sta     dtop
        lda     clockM
        and     #$0F
        ldx     #16
        jsr     Digit
        lda     #10                 ; ':'
        ldx     #17
        jsr     Digit
        lda     clockS
        ldx     #18
        jmp     Bcd2

; the shot clock over the board of the hoop being attacked (home: the right one); the other
; one blank
DrawShot:
        lda     #SHOTROW
        sta     dtop
        lda     #11
        ldx     #3
        jsr     Digit
        inx
        lda     #11
        jsr     Digit
        lda     #11
        ldx     #35
        jsr     Digit
        inx
        lda     #11
        jsr     Digit
        ldx     #35
        lda     shotteam
        beq     :+
        bmi     @out
        ldx     #3
:       lda     shotc
        jmp     Bcd2
@out:   rts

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
        adc     dtop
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
        .byte $00,$00,$00,$00,$00,$00,$00   ; (blank)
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
        .include "build/three.inc"
        .include "build/text.inc"
        .include "build/sounds.inc"
        .include "build/sprites.inc"
SprFree:                            ; (the figures' shifts start here: src/shift.s)
        .include "build/title.inc"          ; (overwritten by them once shown)

        .bss
scoreH: .res 1
scoreV: .res 1
clockM: .res 1
clockS: .res 1
SprLo:  .res 2 * 12 * 7
SprHi:  .res 2 * 12 * 7
OldCol: .res 2 * NPMAX              ; page * NPMAX + player: where the figure was drawn
OldTop: .res 2 * NPMAX
oldbcol: .res 2                     ; per page: where the ball was drawn ($FF: not drawn)
oldbtop: .res 2
Depth:  .res NPMAX + 1
Done:   .res NPMAX + 1
nobj:   .res 1
i:      .res 1
tmp2:   .res 1
mopt:   .res 1                      ; (the menu's marks: the option drawn)
msel:   .res 3                      ; the menu's choices: the teams (0: 1 against 1), the time, the level (0-2)
mrow:   .res 1                      ; (0: 2 minutes); the active row
tick:   .res 1                      ; frames of this second
shotc:  .res 1                      ; the shot clock (BCD)
shotteam: .res 1                    ; the team it runs for ($FF: none yet)
mpos:   .res 1                      ; the tune: the next note's place in Song
mlen:   .res 1                      ; 1/16ths left of the note playing
whist:  .res 1                      ; blow the whistle after this frame
rimtouch: .res 1                    ; the ball touched the rim: the shot clock starts again
dbits:  .res 1
binv:   .res 1
Banner: .res BANW * BANH
        .include "playersbss.s"
