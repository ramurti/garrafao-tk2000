; --- the figures' 7 shifts for both teams, made at the start from FigData (tools/mksprites.py)
; Each figure row is 3 words: mask, white, team (bit i = pixel i). The team's pixels are cyan
; (the left pixel of each pair: 10) for home and red (the right one: 01) for the visitors. For a
; shift s the bits move s pixels to the right and are cut in 7-bit bytes; a byte the figure
; touches gets palette 1. Each (figure, shift) is 24 x 3 mask bytes then 24 x 3 picture bytes,
; 144 bytes; the 7 shifts of a figure (1008 bytes) are kept together, in the free RAM pieces
; of Regions. SprLo/SprHi: (team * 12 + figure) * 7 + shift.

NFIG    = 12
FIGBLK  = 7 * 144

MakeSprites:
        lda     #<FigData
        sta     ptr
        lda     #>FigData
        sta     ptr+1
        lda     #<SprFree
        sta     cln
        lda     #>SprFree
        sta     cln+1
        lda     #0
        sta     region
        sta     blk                 ; (team * 12 + figure)
        sta     shteam
@fig:   ; room for a whole figure in this piece?
        clc
        lda     cln
        adc     #<FIGBLK
        tax
        lda     cln+1
        adc     #>FIGBLK
        ldy     region
        cmp     RegEnd,y
        bcc     @room
        bne     @nextr
        cpx     #0
        beq     @room
@nextr: inc     region
        ldy     region
        lda     RegStart,y
        sta     cln+1
        lda     #0
        sta     cln
        jmp     @fig
@room:  lda     blk                 ; the pointers of the 7 shifts
        asl
        asl
        asl
        sec
        sbc     blk
        tax
        lda     #0
        sta     shs
@sh:    lda     cln
        sta     SprLo,x
        lda     cln+1
        sta     SprHi,x
        jsr     Shift1
        clc
        lda     cln
        adc     #144
        sta     cln
        bcc     :+
        inc     cln+1
:       inx
        inc     shs
        lda     shs
        cmp     #7
        bne     @sh
        clc                         ; the next figure's data
        lda     ptr
        adc     #<(24 * 6)
        sta     ptr
        lda     ptr+1
        adc     #>(24 * 6)
        sta     ptr+1
        inc     blk
        lda     blk
        cmp     #NFIG
        bne     @fig1
        lda     #<FigData           ; the second team: the same figures again, red
        sta     ptr
        lda     #>FigData
        sta     ptr+1
        lda     #1
        sta     shteam
@fig1:  lda     blk
        cmp     #2 * NFIG
        beq     :+
        jmp     @fig
:       rts

; one (figure, shift): ptr -> the figure's rows, cln -> the 144 bytes, shs = the shift
Shift1: txa
        pha
        lda     cln                 ; scr -> the picture bytes (72 after the mask)
        clc
        adc     #72
        sta     scr
        lda     cln+1
        adc     #0
        sta     scr+1
        lda     #0
        sta     srow
@row:   lda     srow                ; Y -> this row's 6 bytes
        asl
        sta     tmp
        asl
        adc     tmp
        tay
        lda     (ptr),y             ; the mask
        sta     m0
        iny
        lda     (ptr),y
        sta     m1
        iny
        lda     (ptr),y             ; the white
        sta     p0
        iny
        lda     (ptr),y
        sta     p1
        iny
        ldx     shteam
        lda     (ptr),y             ; the team's pixels, of its colour
        and     TeamLo,x
        ora     p0
        sta     p0
        iny
        lda     (ptr),y
        and     TeamHi,x
        ora     p1
        sta     p1
        lda     #0
        sta     m2
        sta     p2
        ldx     shs
        beq     @cut
:       asl     m0
        rol     m1
        rol     m2
        asl     p0
        rol     p1
        rol     p2
        dex
        bne     :-
@cut:   ; 3 bytes of 7 bits: bits 0-6, 7-13, 14-20
        lda     m0
        asl
        lda     m1
        rol
        sta     mb1
        lda     m1
        asl
        rol     m2
        asl
        rol     m2
        lda     m0
        and     #$7F
        sta     mb0
        lda     p0
        asl
        lda     p1
        rol
        sta     pb1
        lda     p1
        asl
        rol     p2
        asl
        rol     p2
        lda     p0
        and     #$7F
        sta     pb0
        ; store: the mask at cln + 3 * row, the picture at scr + 3 * row
        lda     srow
        asl
        adc     srow
        tay
        ldx     #0
@b:     lda     mb0,x
        and     #$7F
        beq     @none
        eor     #$7F
        sta     (cln),y
        lda     pb0,x
        ora     #$80
        sta     (scr),y
        jmp     @nb
@none:  lda     #$FF
        sta     (cln),y
        lda     #0
        sta     (scr),y
@nb:    iny
        inx
        cpx     #3
        bne     @b
        inc     srow
        lda     srow
        cmp     #FIGH
        beq     :+
        jmp     @row
:
        pla
        tax
        rts

TeamLo: .byte   <$1555, <$2AAA          ; home: cyan (pixels 0, 2, 4...), visitors: red
TeamHi: .byte   >$1555, >$2AAA
; the free RAM pieces for the figures: from the end of the program to page 2, then $0800-$1FFF,
; then $C200-$CFFF and $F000-$FFF0 (under the ROM; not $C100-$C1FF: with a disk interface
; that page reads its ROM even with the RAM selected)
RegStart: .byte >SprFree, $08, $C2, $F0
RegEnd:   .byte $A0, $20, $D0, $FF
