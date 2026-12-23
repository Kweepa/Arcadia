; Self-extracting wrapper for ARCADIA REMASTER.  build.py supplies TAIL_LEN, PAGES,
; READ_START and GAME_START and appends the packed data.  pack.py describes the format.

tail           = $4B                  ; last TAIL_LEN bytes of packed data
from           = $F7                  ; where a repeat is copied from (2)
to             = $F9                  ; output (2)
length         = $FB                  ; bytes still to write in this block (2)
offset         = $FD                  ; minus the distance of the last repeat (2)
bits           = $FF                  ; bits not used yet, then a 1

        * = $1001

; BASIC: 239 SYS4109
        .byte $0B,$10,$EF,$00,$9E,$34,$31,$30,$39,$00,$00,$00

; Move the unpacker to low RAM and the packed data to the top of memory, so that the
; output can grow upwards from $1000 without overtaking it.  The last bytes wait in zero
; page, as the output does reach those.
        sei
        ldx #TAIL_LEN
P01     lda packed_tail-1,x
        sta tail-1,x
        dex
        bne P01
        ldx #block_end-block
P02     lda block-1,x
        sta $01FF,x
        dex
        bne P02
        ldy #PAGES                      ; whole pages, last one first
P03     dex
P04     lda packed_tail-$100,x
P05     sta $1F00,x
        txa
        bne P03
        dec P05+2                       ; previous page
        dec P04+2
        dey
        bne P03                         ; leaves X = Y = 0
        stx to
        lda #$10
        sta to+1
        lda #$80
        sta bits
        jmp literals

block
        .logical $0200
literals
        jsr number
P06     jsr next_byte
        jsr put_byte
        bne P06
        jsr next_bit
        bcs new_offset
        jsr number                      ; repeat from the previous offset
repeat
        clc
        lda to
        adc offset
        sta from
        lda to+1
        adc offset+1
        sta from+1
        lda (from),y
        jsr put_byte
        bne repeat
        jsr next_bit
        bcc literals
new_offset
        jsr number                      ; high part + 1
        lda length
        beq finished                    ; 256: end of data
        eor #$FF                        ; -length, then halve offset and low part together
        clc
        adc #$01
        sec
        ror a
        sta offset+1
        jsr next_byte
        ror a
        sta offset
        jsr number_rest                 ; its first bit came with the low part
        inc length
        bne repeat
        inc length+1
        bne repeat
finished                                ; (interrupts stay off until the first wave)
        jmp GAME_START

put_byte                                ; store A; Z set when the block is complete
        sta (to),y
        inc to
        bne P07
        inc to+1
P07     lda length
        bne P08
        dec length+1
P08     dec length
        lda length
        ora length+1
        rts

number                                  ; read a number into length
        jsr next_bit
number_rest
        lda #$01
        sta length
        sty length+1
P09     bcs P10
        jsr next_bit
        rol length
        rol length+1
        jsr next_bit
        jmp P09

next_bit                                ; -> carry
        asl bits
        bne P10
        jsr next_byte                   ; carry (1) becomes the end marker
        rol a
        sta bits
P10     rts

next_byte                               ; -> A; keeps carry
        lda READ_START
        inc next_byte+1
        bne P11
        inc next_byte+2
        dec pages
        bne P11
        pha                             ; reached $2000: go on in zero page
        lda #<tail
        sta next_byte+1
        sty next_byte+2
        pla
P11     rts
pages   .byte PAGES
        .here
block_end
        .cerror block_end-block > 255, unpacker too long
