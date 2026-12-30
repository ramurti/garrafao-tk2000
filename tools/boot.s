; A TK2000 game disk's boot loader (tools/mkdsk.py), from the Kung Fu Master port.
; The disk interface's boot ROM (CALL 49408) reads physical sectors 0 to 3 of track 0 (the
; count is this file's first byte) into $0800-$0BFF and jumps to $0801: this copies itself to
; $0400-$07FF, then reads the game with its own disk code, from track 1 on (a page a sector:
; the page index = (track - 1) * 16 + physical sector): the program from page LOW_FIRST and,
; if any, a second part into the RAM under the ROM from page HIGH_FIRST (as the tape loads
; them); then starts it as the tape does (jmp START), with the ROM selected when there is no
; second part. The loader's own memory ($0200-$07FF, $F0-$F9) is the game's afterwards.
; Given by mkdsk.py (ca65 -D): LOW_FIRST, LOW_PAGES, HIGH_FIRST, HIGH_PAGES, START.

PHASE_OFF   = $C090         ; + phase * 2 (+ 1: on); the interface's registers ($C090-$C09F)
MOTOR_OFF   = $C098
DATA        = $C09C         ; the read latch (Q6 off, Q7 off)
COLOUR      = $C050
RAMSEL      = $C05B         ; the RAM under the ROM ($C100-$FFFF; $C100-$C1FF stays the
                            ; interface's ROM)

TOTAL       = LOW_PAGES + HIGH_PAGES
TRACKS      = (TOTAL + 15) / 16

DecTable    = $0200         ; nibble -> 6-bit value (256 bytes)
Aux         = $0300         ; the 86 low-bit values of a sector
Done        = $0360         ; sectors read on this track (16)

dst         = $F0           ; where the sector goes
track       = $F2
ht          = $F3           ; the head: half tracks
target      = $F4
count       = $F5
chk         = $F6
tmp         = $F7
sector      = $F8
page        = $F9           ; page index (0 to TOTAL - 1)

        .org    $0400

        .byte   4                   ; the sectors the boot ROM reads (0 to 3)

; at $0801 (the boot ROM jumps here): copy the 4 pages to $0400 and go on there
        ldy     #0
@copy:  lda     $0800,y
        sta     $0400,y
        lda     $0900,y
        sta     $0500,y
        lda     $0A00,y
        sta     $0600,y
        lda     $0B00,y
        sta     $0700,y
        iny
        bne     @copy
        jmp     Loader

Loader: sei
        cld
        sta     COLOUR              ; a picture at $2000 shows in colour as it loads
.if HIGH_PAGES > 0
        sta     RAMSEL
.endif
        ldx     #63                 ; the decoding table
@dec:   ldy     WriteTable,x
        txa
        sta     DecTable,y
        dex
        bpl     @dec
        lda     #0                  ; the boot ROM left the head on track 0 (phase 0 on)
        sta     ht
        lda     #1
        sta     track

; --- a track: its 16 sectors, as they come under the head
@track: lda     track
        asl
        jsr     Seek
        ldx     #15
        lda     #0
@clear: sta     Done,x
        dex
        bpl     @clear
        sta     count
@sector:
        jsr     ReadAddress
        bcs     @sector
        ldx     sector
        lda     Done,x
        bne     @sector
        lda     track               ; page = (track - 1) * 16 + sector
        sec
        sbc     #1
        asl
        asl
        asl
        asl
        ora     sector
        sta     page
        cmp     #TOTAL
        bcs     @mark               ; past the end: nothing to read
        cmp     #LOW_PAGES
        bcs     @high
        adc     #LOW_FIRST          ; the program
        bne     @dest
@high:  sbc     #LOW_PAGES          ; (C = 1) the packed files
        clc
        adc     #HIGH_FIRST
@dest:  sta     dst+1
        lda     #0
        sta     dst
        jsr     ReadData
        bcs     @sector             ; a bad checksum: read it again
@mark:  ldx     sector
        lda     #1
        sta     Done,x
        inc     count
        lda     count
        cmp     #16
        bne     @sector
        inc     track
        lda     track
        cmp     #TRACKS + 1
        bne     @track
        lda     MOTOR_OFF
        jmp     START

; --- Seek: A = the half track to go to, a phase at a time (about 13 ms each)
Seek:   sta     target
@step:  lda     ht
        cmp     target
        beq     @there
        bcc     @up
        dec     ht
        bcs     @move
@up:    inc     ht
@move:  lda     ht                  ; the phase of the new half track on
        and     #3
        asl
        tay
        lda     PHASE_OFF+1,y
        jsr     Wait
        lda     ht                  ; the others off
        and     #3
        sta     tmp
        ldx     #3
@off:   cpx     tmp
        beq     :+
        txa
        asl
        tay
        lda     PHASE_OFF,y
:       dex
        bpl     @off
        jmp     @step
@there: jsr     Wait                ; settle
        rts

Wait:   ldx     #10
@outer: ldy     #0
@inner: dey
        bne     @inner
        dex
        bne     @outer
        rts

; --- ReadAddress: the next address field of this track: sector (C = 0), or C = 1 (another
; track's, or a bad checksum)
ReadAddress:
@sync:  lda     DATA
        bpl     @sync
@d5:    cmp     #$D5
        bne     @sync
:       lda     DATA
        bpl     :-
        cmp     #$AA
        bne     @d5
:       lda     DATA
        bpl     :-
        cmp     #$96
        bne     @d5
        ldy     #4                  ; volume, track, sector, checksum (4-and-4)
        lda     #0
        sta     chk
@field: jsr     Read44
        sta     Fields-1,y
        eor     chk
        sta     chk
        dey
        bne     @field
        lda     chk                 ; the four together: 0
        bne     @bad
        lda     Fields+2            ; the track
        cmp     track
        bne     @bad
        lda     Fields+1            ; the sector
        sta     sector
        clc
        rts
@bad:   sec
        rts

Read44: lda     DATA
        bpl     Read44
        sec
        rol
        sta     tmp
:       lda     DATA
        bpl     :-
        and     tmp
        rts

Fields: .res    4                   ; checksum, sector, track, volume

; --- ReadData: the data field into (dst): C = 1 if bad
ReadData:
        ldy     #32                 ; the data field's prologue, right after
@sync:  dey
        beq     @bad
:       lda     DATA
        bpl     :-
@d5:    cmp     #$D5
        bne     @sync
:       lda     DATA
        bpl     :-
        cmp     #$AA
        bne     @d5
:       lda     DATA
        bpl     :-
        cmp     #$AD
        bne     @d5
        lda     #0
        sta     chk
        ldy     #0
@aux:   lda     DATA                ; 86 values of low bits, then 256 of high 6 bits; each
        bpl     @aux                ; nibble is the value XOR the previous one
        tax
        lda     chk
        eor     DecTable,x
        sta     chk
        sta     Aux,y
        iny
        cpy     #86
        bne     @aux
        ldy     #0
@high:  lda     DATA
        bpl     @high
        tax
        lda     chk
        eor     DecTable,x
        sta     chk
        sta     (dst),y
        iny
        bne     @high
:       lda     DATA                ; the checksum
        bpl     :-
        tax
        lda     chk
        eor     DecTable,x
        bne     @bad
        ldx     #0                  ; the bytes: the high 6 bits, then the 2 low ones (kept
@byte:  lda     (dst),y             ; swapped: bit 1, then bit 0), 86 values apart
        lsr     Aux,x
        rol
        lsr     Aux,x
        rol
        sta     (dst),y
        inx
        cpx     #86
        bne     :+
        ldx     #0
:       iny
        bne     @byte
        clc
        rts
@bad:   sec
        rts

WriteTable:
        .byte   $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
        .byte   $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
        .byte   $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
        .byte   $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF

        .assert * <= $0800, error, "the boot loader is over 4 sectors"
