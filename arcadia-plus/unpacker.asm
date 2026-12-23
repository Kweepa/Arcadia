; Self-extracting wrapper for ARCADIA PLUS.  build.py supplies TAIL_LEN, PAGES,
; READ_START, ESCAPE and GAME_START and appends run_bytes and the packed data.
; The code is the unpacker from the original Arcadia.prg (see ../disassembly).

out_ptr        = $2D                  ; copy source; BASIC's end-of-program pointer at the end
tail           = $4B                  ; last TAIL_LEN bytes of packed data
length         = $C3                  ; match / run length - 1

        * = $1001


; BASIC: 239 SYS4109
        .byte $0B,$10,$EF,$00,$9E,$34,$31,$30,$39,$00,$00,$00

;------------------------------------------------------------------------------
; START (SYS 4109).  Move the unpacker to low RAM and the packed data to the top of
; memory, so that the output can grow upwards from $1000 without overtaking it.
;------------------------------------------------------------------------------
start
        sei                             ; $100D
        ldx #TAIL_LEN-1                 ; $100E
L_1010
        lda packed_tail,x               ; $1010  last 9 data bytes -> $4B-$53
        sta tail,x                      ; $1013
        dex                             ; $1015
        bpl L_1010                      ; $1016
        ldx #$4C                        ; $1018
L_101A
        lda block_0200-1,x              ; $101A  bit reader -> $0200-$024B
        sta next_byte-1,x               ; $101D
        dex                             ; $1020
        bne L_101A                      ; $1021
        ldx #$C3                        ; $1023
L_1025
        lda block_00F7-1,x              ; $1025  main unpacker -> $F7-$01B9
        sta @w bit_buf-1,x              ; $1028  @w = keep the 3-byte form used in the original
        dex                             ; $102B
        bne L_1025                      ; $102C
        ldy #PAGES                        ; $102E  whole pages, last one first
L_1030
        dex                             ; $1030

page_src
        lda packed_tail-$100,x                     ; $1031  packed data -> $1300-$1FFF

page_dst
        sta $1F00,x                     ; $1034
        txa                             ; $1037
        bne L_1030                      ; $1038
        dec page_dst+2                  ; $103A  self-modifying: previous page
        dec page_src+2                  ; $103D
        dey                             ; $1040
        bne L_1030                      ; $1041
        jmp unpack                      ; $1043

;------------------------------------------------------------------------------
; Copied to low RAM and run there
;------------------------------------------------------------------------------
block_0200
        .logical $0200

;------------------------------------------------------------------------------
; Fetch the next packed byte into bit_buf; returns its first bit in carry.
;------------------------------------------------------------------------------
next_byte
        pha                             ; $0200

read_op
        lda READ_START                       ; $0201  self-modifying read pointer, starts at READ_START
        rol a                           ; $0204  carry (1) becomes the end-of-byte marker
        sta bit_buf                     ; $0205
        inc read_op+1                   ; $0207
        bne L_021D                      ; $020A
        inc read_op+2                   ; $020C
        dec pages                       ; $020F  PAGES page crossings bring us to $2000...
        bne L_021D                      ; $0211
        lda #$4B                        ; $0213  ...then the stream continues at $004B
        sta read_op+1                   ; $0215
        lda #$00                        ; $0218
        sta read_op+2                   ; $021A
L_021D
        pla                             ; $021D
        rts                             ; $021E

;------------------------------------------------------------------------------
; Read an Elias-gamma style number: count 1 bits (max 7), then that many more bits.
;------------------------------------------------------------------------------
get_value
        inx                             ; $021F
        txa                             ; $0220
L_0221
        asl bit_buf                     ; $0221
        bne L_0228                      ; $0223
        jsr next_byte                   ; $0225
L_0228
        bcc L_023A                      ; $0228
        inx                             ; $022A
        cpx #$08                        ; $022B
        bne L_0221                      ; $022D
        beq L_023A                      ; $022F

get_1_bit
        inx                             ; $0231  X must be 0: read one bit

get_x_bits
        asl bit_buf                     ; $0232  shift X more bits into A
        bne L_0239                      ; $0234
        jsr next_byte                   ; $0236
L_0239
        rol a                           ; $0239
L_023A
        dex                             ; $023A

bits_test
        bne get_x_bits                  ; $023B  entry: X bits still to read (0 = none)
        clc                             ; $023D
        rts                             ; $023E

;------------------------------------------------------------------------------
; End of data: set BASIC's end-of-program pointer and start the game.
;------------------------------------------------------------------------------
finished
        lda put_byte+1                  ; $023F
        sta out_ptr                     ; $0241
        lda put_byte+2                  ; $0243
        sta out_ptr+1                   ; $0245
        cli                             ; $0247
        jmp GAME_START                       ; $0248
        .here

;------------------------------------------------------------------------------
; Copied to low RAM and run there
;------------------------------------------------------------------------------
block_00F7
        .logical $00F7

; Bit buffer, $80 = empty.
bit_buf
        .byte $80

; Current 2-bit escape code.
escape
        .byte ESCAPE

; Page crossings left before the read pointer moves to $4B.
pages
        .byte PAGES

;------------------------------------------------------------------------------
; Store A at the output pointer.
;------------------------------------------------------------------------------
put_byte
        sta $1000                       ; $00FA  its operand is the output pointer
        inc put_byte+1                  ; $00FD
        bne L_0103                      ; $00FF
        inc put_byte+2                  ; $0101
L_0103
        rts                             ; $0103

;------------------------------------------------------------------------------
; MAIN UNPACK LOOP
;------------------------------------------------------------------------------
new_escape
        ldy escape                      ; $0104  literal that also changes the escape code
        ldx #$02                        ; $0106
        jsr bits_test                   ; $0108  new 2-bit escape code
        sta escape                      ; $010B
        tya                             ; $010D

literal
        ldx #$06                        ; $010E  two bits already read + 6 more = one byte
        jsr bits_test                   ; $0110
        jsr put_byte                    ; $0113

unpack
        ldy #$00                        ; $0116  <- execution starts here
        tya                             ; $0118
        ldx #$02                        ; $0119
        jsr bits_test                   ; $011B  read 2 bits
        cmp escape                      ; $011E
        bne literal                     ; $0120  not the escape code: plain literal
        jsr get_value                   ; $0122  length
        sta length                      ; $0125
        lsr a                           ; $0127
        bne long_match                  ; $0128  length 3 or more: match with long offset
        jsr get_1_bit                   ; $012A
        lsr a                           ; $012D
        bcc copy_match                  ; $012E  0: two-byte match
        jsr get_1_bit                   ; $0130
        lsr a                           ; $0133
        bcc new_escape                  ; $0134  10: escaped literal
        iny                             ; $0136  11: run of one repeated byte
        jsr get_value                   ; $0137  run length, low part
        sta length                      ; $013A
        cmp #$80                        ; $013C
        bcc L_014B                      ; $013E
        ldx #$01                        ; $0140
        jsr get_x_bits                  ; $0142  long run: one more bit...
        sta length                      ; $0145
        jsr get_value                   ; $0147  ...and a high byte
        tay                             ; $014A
L_014B
        jsr get_value                   ; $014B  byte to repeat, as a rank in the table
        tax                             ; $014E
        lda run_bytes-1,x               ; $014F
        cpx #$20                        ; $0152
        bcc L_015C                      ; $0154
        txa                             ; $0156
        ldx #$03                        ; $0157
        jsr get_x_bits                  ; $0159  not in the table: read the rest of the byte
L_015C
        ldx length                      ; $015C
        inx                             ; $015E
L_015F
        jsr put_byte                    ; $015F
        dex                             ; $0162
        bne L_015F                      ; $0163
        dey                             ; $0165
L_0166
        beq unpack                      ; $0166
        bne L_015F                      ; $0168

long_match
        jsr get_value                   ; $016A  offset high part
        cmp #$FF                        ; $016D
        bne L_0174                      ; $016F  $FF = end of data
        jmp finished                    ; $0171
L_0174
        sbc #$00                        ; $0174  carry clear, so this subtracts 1
        ldx #$00                        ; $0176
        jsr bits_test                   ; $0178

copy_match
        sta out_ptr+1                   ; $017B  A = offset, high
        ldx #$08                        ; $017D
        jsr get_x_bits                  ; $017F  offset, low 8 bits (arrives inverted)
        adc put_byte+1                  ; $0182  source = output pointer - offset
        sta out_ptr                     ; $0184
        lda put_byte+2                  ; $0186
        sbc out_ptr+1                   ; $0188
        sta out_ptr+1                   ; $018A
        ldx length                      ; $018C
        inx                             ; $018E
L_018F
        lda (out_ptr),y                 ; $018F
        jsr put_byte                    ; $0191
        iny                             ; $0194
        dex                             ; $0195
        bne L_018F                      ; $0196
        beq L_0166                      ; $0198

