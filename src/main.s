; Garrafão: an original basketball game for the TK2000 II Color.
; Step 1: the court (layout A, tools/mkcourt.py) and the scoreboard.

        .setcpu "6502"

KBOUT   = $C000
KBIN    = $C010
VCOLOR  = $C050
PAGE1   = $C054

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
        jsr     DrawScore
:       jmp     :-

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
Court:  .incbin "build/court.lz"

        .bss
scoreH: .res 1
scoreV: .res 1
clockM: .res 1
clockS: .res 1
