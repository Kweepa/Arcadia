; ARCADIA - VIC-20 (unexpanded), Imagine Software, 1982, by David H. Lawson ("D.H.L.")
; Annotated disassembly of the UNPACKED game, $1000-$1FFF.
;
; The distributed Arcadia.prg is a compressed copy of this image; see
; arcadia-unpacker.asm.  Names and comments are reconstructions, not original.
; Addresses in the comment column are run-time addresses.
; Assemble:  python asm6502.py arcadia.asm arcadia-unpacked.prg


;------------------------------------------------------------------------------
; ZERO PAGE
;------------------------------------------------------------------------------
hiscore        = $01                  ; high score, 3 BCD bytes, high first (3 bytes)
next_extra     = $04                  ; level (BCD) that must be passed for next extra ship
score          = $05                  ; score, 3 BCD bytes, high first (3 bytes)
lives          = $08                  ; ships left, including the one in play
level          = $09                  ; level number, BCD
wave           = $0A                  ; wave type 0-7
clock          = $0B                  ; level clock, BCD, 99 down to 0
ptr_txt        = $0C                  ; pointer for printing digits (2 bytes)
anim_div       = $0E                  ; frame divider for alien animation
seed           = $0F                  ; random seed
ship_frames    = $11                  ; four pointers to ship images (8 bytes)
key_shoot      = $19                  ; fire pressed
orders         = $1A                  ; flag bits forced onto all aliens ($08 dive, $10 retreat)
key_dir        = $1B                  ; 0 none, 1 right, 2 left
key_up         = $1C                  ; thrust pressed
ptr_keys       = $1D                  ; key mask table for scan_keys (2 bytes)
col            = $1F                  ; working column (or pixel x)
row            = $20                  ; working row (or pixel y)
ptr_scr        = $21                  ; screen / colour pointer (2 bytes)
colour         = $23                  ; colour for plot, lasers
chr            = $24                  ; character for put_char
clock_div      = $25                  ; main-loop divider for the clock
ptr_img        = $27                  ; ship image source (2 bytes)
cnt_a          = $29                  ; lines left
cnt_b          = $2A                  ; columns left
img_dest       = $2B                  ; offset into characters 1-9
ship_x         = $2C                  ; ship x in pixels, 0-114
ship_y         = $2D                  ; ship y in pixels, 16-248
alien_no       = $2F                  ; alien being processed, 0-11
laser_state    = $30                  ; 0 free, 1-$1B flying, $1C+ burst (2 bytes)
laser_lo       = $32                  ; screen address, low (2 bytes)
laser_hi       = $34                  ; screen address, high (2 bytes)
laser_chr      = $36                  ; character (2 bytes)
laser_x        = $38                  ; pixel x (2 bytes)
laser_y        = $3A                  ; pixel y (2 bytes)
bombs          = $3D                  ; bombs in flight
ship_moved     = $3E                  ; 0 = no need to redraw the ship
cnt_c          = $41                  ; general counter
cnt_d          = $42                  ; general counter
temp           = $43                  ; used by wave_x12
flags          = $44                  ; flags of current alien
old_ptr        = $45                  ; where current alien is drawn (2 bytes)
anim           = $47                  ; animation frame 0-3
aliens_left    = $48                  ; aliens alive (or waiting)
ai_vec         = $49                  ; movement routine (2 bytes)
removed        = $4B                  ; current alien was just removed
frame          = $4C                  ; game frame counter
swarm_dir      = $4D                  ; shared direction, wave 3
swarm_set      = $4E                  ; swarm_dir chosen this pass
grace          = $4F                  ; aliens harmless and invulnerable while > 0
dying          = $50                  ; ship explosion counter, 0 = alive
dead           = $51                  ; $FF once the explosion has played
snd_thr        = $52                  ; thrust sound timer
snd_fire       = $53                  ; laser sound timer
snd_boom       = $54                  ; alien explosion timer
snd_burst      = $55                  ; laser burst timer
snd_death      = $56                  ; ship explosion timer

;------------------------------------------------------------------------------
; HARDWARE
;------------------------------------------------------------------------------
IRQVEC         = $0314                ; KERNAL IRQ vector
VIC            = $9000                ; VIC registers
RASTER         = $9004                ; raster line / 2
BASS           = $900A                ; voice 1
ALTO           = $900B                ; voice 2
SOPRANO        = $900C                ; voice 3
NOISE          = $900D                ; noise voice
VOLUME         = $900E                ; volume (0-3), auxiliary colour (4-7)
SCRCOL         = $900F                ; background, border, reverse
V1_PA          = $9111                ; joystick up/down/left/fire
V1_ACR         = $911B
V1_PCR         = $911C
V1_IER         = $911E
V2_PB          = $9120                ; keyboard columns; bit 7 = joystick right
V2_PA          = $9121                ; keyboard rows
V2_DDRB        = $9122
V2_DDRA        = $9123
V2_T1L         = $9124                ; timer 1
V2_T1H         = $9125
V2_T2L         = $9128                ; timer 2
V2_T2H         = $9129
V2_ACR         = $912B
V2_PCR         = $912C
V2_IFR         = $912D
V2_IER         = $912E

;------------------------------------------------------------------------------
; RAM
;------------------------------------------------------------------------------
SCREEN         = $1E00                ; 16 x 32 characters (overwrites the init code)
COLRAM         = $9600                ; colour RAM = SCREEN + $7800
ALIENS         = $1A00                ; 12 alien records of 12 bytes, then 12 bombs of 5

; ALIEN RECORD (x = alien * 12) and BOMB RECORD (x = bomb * 5)
AL_COL         = $1A00                ; column 0-15
AL_ROW         = $1A01                ; row 0-31 (entry delay while waiting)
AL_LO          = $1A02                ; screen address where drawn
AL_HI          = $1A03
AL_DIR         = $1A04                ; direction (waves 6, 7)
AL_CNT         = $1A05                ; step counter / explosion counter
AL_ANIM        = $1A06                ; animation counter
AL_FLAGS       = $1A07                ; see below
AL_CHAR        = $1A08                ; first character
AL_COLOUR      = $1A09                ; colour
AL_AILO        = $1A0A                ; movement routine
AL_AIHI        = $1A0B
BM_CHAR        = $1A90                ; 0 = free, else character
BM_LO          = $1A91                ; screen address
BM_HI          = $1A92
BM_X           = $1A93                ; pixel x
BM_Y           = $1A94                ; pixel y

; AL_FLAGS:  $80 in use      $40 exploding   $20 waiting to enter  $10 retreating up
;            $08 diving off  $04 two characters wide  $02 two frames (else four)

        * = $1000


; A dead JMP $0500 (nothing exists there on an unexpanded VIC-20).
        .byte $4C,$00,$05

;------------------------------------------------------------------------------
; ENTRY.  The unpacker jumps here once the whole image is in memory.
;------------------------------------------------------------------------------
start
        jmp init                        ; $1003  set up hardware, copy low-RAM blocks

;------------------------------------------------------------------------------
; MAIN PROGRAM
;
; Title -> new game -> level loop.  All movement happens in the timer IRQ;
; this foreground loop only scans the controls, runs the level clock and
; decides when a wave, level or life is over.
;------------------------------------------------------------------------------
main
        jsr init_vic                    ; $1006
        lda #$00                        ; $1009  clear score (first run only)
        sta score                       ; $100B
        sta score+1                     ; $100D
        sta score+2                     ; $100F

title_loop
        jsr title                       ; $1011  title screen, wait for fire / any key
        jsr update_high                 ; $1014  keep last game's score if it beats the high score
        ldy #$07                        ; $1017  reset extra-life mark, score, lives, level, wave
L_1019
        lda vars_init-1,y               ; $1019
        sta next_extra-1,y              ; $101C
        dey                             ; $101F
        bne L_1019                      ; $1020

new_level
        jsr irqs_off                    ; $1022  IRQs off while we rebuild the level
        lda #$99                        ; $1025  level clock = 99 (BCD)
        sta clock                       ; $1027

new_wave
        ldy #$70                        ; $1029  re-entered when a wave is wiped out: clock NOT reset
        lda #$00                        ; $102B
L_102D
        sta ptr_txt,y                   ; $102D  zero page $0D-$7C = 0
        dey                             ; $1030
        bne L_102D                      ; $1031
        jsr clear_screen                ; $1033
        lda #$38                        ; $1036  ship x = 56
        sta ship_x                      ; $1038
        lda #$10                        ; $103A  ship y = 16: it drops in from the top
        sta ship_y                      ; $103C
        ldy #$08                        ; $103E
L_1040
        lda frame_ptrs-1,y              ; $1040  ship_frames = 4 pre-shifted ship images
        sta ship_frames-1,y             ; $1043
        dey                             ; $1046
        bne L_1040                      ; $1047
        jsr show_labels                 ; $1049
        jsr show_status                 ; $104C  draw status, maybe award extra life
        lda RASTER                      ; $104F  seed RNG from the raster position
        sta seed                        ; $1052
        jsr init_wave                   ; $1054  build the 12 alien records
        jsr init_vic                    ; $1057  restore VIC registers
        jsr irqs_on                     ; $105A  start the two timer IRQs

main_loop
        inc seed                        ; $105D  stir RNG
        jsr read_controls               ; $105F  keyboard + joystick
        lda dead                        ; $1062
        bne ship_lost                   ; $1064  ship has finished exploding
        inc clock_div                   ; $1066
        lda clock_div                   ; $1068
        and #$1F                        ; $106A
        bne L_1071                      ; $106C  every 32nd pass: clock - 1
        jsr tick_clock                  ; $106E  (so clock speed depends on spare CPU time)
L_1071
        lda clock                       ; $1071
        beq time_up                     ; $1073  clock ran out -> level survived
        lda aliens_left                 ; $1075
        beq L_107F                      ; $1077  all 12 aliens gone?
        jsr show_status                 ; $1079
        jmp main_loop                   ; $107C
L_107F
        sei                             ; $107F  yes: send the same wave again, same clock
        jmp new_wave                    ; $1080

time_up
        lda #$08                        ; $1083  flag $08: every alien now dives off the screen
        sta orders                      ; $1085
        lda aliens_left                 ; $1087
        bne main_loop                   ; $1089  wait until aliens are gone...
        lda bombs                       ; $108B
        bne main_loop                   ; $108D  ...and bombs too
        lda wave                        ; $108F
        clc                             ; $1091
        adc #$01                        ; $1092
        and #$07                        ; $1094  next of the 8 wave types
        sta wave                        ; $1096
        sed                             ; $1098
        lda level                       ; $1099
        clc                             ; $109B
        adc #$01                        ; $109C  level + 1 (BCD)
        sta level                       ; $109E
        cld                             ; $10A0
L_10A1
        jmp new_level                   ; $10A1

ship_lost
        lda #$10                        ; $10A4  flag $10: every alien now retreats upwards
        sta orders                      ; $10A6
        lda aliens_left                 ; $10A8
        bne main_loop                   ; $10AA  wait for aliens...
        lda bombs                       ; $10AC
        bne main_loop                   ; $10AE  ...and bombs to clear
        lda #$00                        ; $10B0
        sta VOLUME                      ; $10B2  sound off
        dec lives                       ; $10B5
        bne L_10A1                      ; $10B7  lives left: replay this wave, clock back to 99
        jmp title_loop                  ; $10B9  game over

; Start values for $04-$0A: extra-life mark 4, score 0, 6 ships, level 1, wave 0.
vars_init
        .byte $04,$00,$00,$00,$06,$01,$00

; Ship images for x AND 6 = 0, 2, 4, 6.
frame_ptrs
        .word ship_f0,ship_f1,ship_f2,ship_f3

;------------------------------------------------------------------------------
; Disable every VIA interrupt source.
;------------------------------------------------------------------------------
irqs_off
        lda #$7F                        ; $10CB
        sta V1_IER                      ; $10CD
        sta V2_IER                      ; $10D0
        rts                             ; $10D3

;------------------------------------------------------------------------------
; Start the two VIA 2 timers.  Both count $3F00 cycles (~69 Hz PAL, ~63 Hz NTSC).
; T1 free-runs and drives the game; T2 is re-armed each time and drives sound.
;------------------------------------------------------------------------------
irqs_on
        lda #$00                        ; $10D4
        sta V2_T2L                      ; $10D6
        sta V2_T1L                      ; $10D9
        lda #$3F                        ; $10DC
        sta V2_T1H                      ; $10DE
        lda #$3F                        ; $10E1
        sta V2_T2H                      ; $10E3
        lda #$E0                        ; $10E6  enable T1 ($40) + T2 ($20)
        sta V2_IER                      ; $10E8
        cli                             ; $10EB
        rts                             ; $10EC

;------------------------------------------------------------------------------
; IRQ HANDLER (via $0314; the KERNAL has already pushed A, X, Y).
;------------------------------------------------------------------------------
irq
        cld                             ; $10ED
        lda V2_IFR                      ; $10EE
        and #$40                        ; $10F1  T1 -> game frame, otherwise T2 -> sound
        beq L_10FB                      ; $10F3
        jsr game_frame                  ; $10F5
        jmp irq_exit                    ; $10F8
L_10FB
        jsr sound_frame                 ; $10FB

irq_exit
        pla                             ; $10FE  restore registers saved by KERNAL
        tay                             ; $10FF
        pla                             ; $1100
        tax                             ; $1101
        pla                             ; $1102
        rti                             ; $1103

;------------------------------------------------------------------------------
; GAME FRAME (timer 1).  Order: death animation, ship, lasers, aliens, bombs, fire.
;------------------------------------------------------------------------------
game_frame
        lda dying                       ; $1104
        beq L_110B                      ; $1106
        jsr dying_step                  ; $1108
L_110B
        inc frame                       ; $110B
        jsr move_ship                   ; $110D
        jsr move_lasers                 ; $1110
        lda ship_y                      ; $1113
        cmp #$80                        ; $1115  aliens and bombs are frozen until the
        bcc L_111F                      ; $1117  ship has dropped into the lower half
        jsr move_aliens                 ; $1119
        jsr move_bombs                  ; $111C
L_111F
        lda key_shoot                   ; $111F
        beq L_112C                      ; $1121
        jsr fire_laser                  ; $1123
        bcc L_112C                      ; $1126  no free laser
        lda #$10                        ; $1128  laser sound, 16 ticks
        sta snd_fire                    ; $112A
L_112C
        lda #$00                        ; $112C  consume the control flags
        sta key_shoot                   ; $112E
        sta key_dir                     ; $1130
        sta key_up                      ; $1132
        lda V2_T1L                      ; $1134  reading T1C-L acknowledges the IRQ
        rts                             ; $1137

;------------------------------------------------------------------------------
; SOUND TICK (timer 2).
;------------------------------------------------------------------------------
sound_frame
        inc seed                        ; $1138
        jsr sound_tick                  ; $113A
        lda #$3F                        ; $113D  re-arm T2 (also acknowledges)
        sta V2_T2H                      ; $113F
        rts                             ; $1142

;------------------------------------------------------------------------------
; Ship is exploding: flicker two images for 32 frames, then flash the screen.
;------------------------------------------------------------------------------
dying_step
        inc dying                       ; $1143
        lda #$80                        ; $1145  death noise, 128 ticks
        sta snd_death                   ; $1147
        lda dying                       ; $1149
        cmp #$20                        ; $114B
        bcc L_1171                      ; $114D
        lda #$FF                        ; $114F  tell main loop the ship is gone
        sta dead                        ; $1151
        lda #$01                        ; $1153  wrap: keeps exploding until level restarts
        sta dying                       ; $1155
        lda SCRCOL                      ; $1157
        pha                             ; $115A
        lda #$19                        ; $115B  white screen, border white
        sta SCRCOL                      ; $115D
        sei                             ; $1160
        ldx #$20                        ; $1161  busy-wait about 57000 cycles (~50 ms)
L_1163
        ldy #$00                        ; $1163
L_1165
        nop                             ; $1165
        dey                             ; $1166
        bne L_1165                      ; $1167
        dex                             ; $1169
        bne L_1163                      ; $116A
        cli                             ; $116C
        pla                             ; $116D
        sta SCRCOL                      ; $116E  back to black
L_1171
        and #$10                        ; $1171  swap image every 16 frames
        beq L_1179                      ; $1173
        lda #<boom_f1                   ; $1175  low byte of boom_f1 ($0124)
        bne L_117B                      ; $1177
L_1179
        lda #<boom_f0                   ; $1179  low byte of boom_f0 ($0100)
L_117B
        sta ship_frames                 ; $117B
        lda #>boom_f0                   ; $117D  both explosion images live in page 1
        sta ship_frames+1               ; $117F
        lda ship_x                      ; $1181
        and #$F8                        ; $1183  align x so that image slot 0 is used
        sta ship_x                      ; $1185
        lda #$00                        ; $1187
        sta key_up                      ; $1189
        rts                             ; $118B

;------------------------------------------------------------------------------
; MOVE AND DRAW THE SHIP
;
; The ship is a 3x3 block of characters 1-9 whose bitmaps are rewritten each
; frame.  x moves in 2-pixel steps (hence 4 pre-shifted images), y in pixels.
;------------------------------------------------------------------------------
move_ship
        sei                             ; $118C
        lda dying                       ; $118D
        bne L_1197                      ; $118F
        lda ship_y                      ; $1191
        cmp #$F8                        ; $1193  resting on the bottom ($F8)?
        bne L_119B                      ; $1195
L_1197
        lda #$00                        ; $1197
        beq L_119D                      ; $1199
L_119B
        lda #$FF                        ; $119B  falling: must redraw
L_119D
        ora key_dir                     ; $119D  or steering, or thrusting
        ora key_up                      ; $119F
        sta ship_moved                  ; $11A1
        bne L_11A8                      ; $11A3
        jmp draw_ship                   ; $11A5  nothing changed, skip erase
L_11A8
        lda ship_x                      ; $11A8  keep old position for the erase
        pha                             ; $11AA
        lda ship_y                      ; $11AB
        pha                             ; $11AD
        lda key_dir                     ; $11AE  0 none, 1 right, 2 left
        beq L_11CD                      ; $11B0
        cmp #$01                        ; $11B2
        bne L_11C6                      ; $11B4
        lda ship_x                      ; $11B6
        clc                             ; $11B8
        adc #$02                        ; $11B9  right 2 pixels
        cmp #$73                        ; $11BB  limit x < 115
        bcc set_ship_x                  ; $11BD
        bcs L_11CD                      ; $11BF

set_ship_x
        sta ship_x                      ; $11C1
        jmp L_11CD                      ; $11C3
L_11C6
        lda ship_x                      ; $11C6
        sec                             ; $11C8
        sbc #$02                        ; $11C9  left 2 pixels, ignored below 0
        bpl set_ship_x                  ; $11CB
L_11CD
        lda key_up                      ; $11CD
        beq L_11E3                      ; $11CF
        lda #$08                        ; $11D1  thrust noise
        sta snd_thr                     ; $11D3
        lda ship_y                      ; $11D5
        sec                             ; $11D7
        sbc #$02                        ; $11D8  thrust: up 2 pixels
        cmp #$80                        ; $11DA  ceiling is the middle of the screen
        bcc L_11E3                      ; $11DC

set_ship_y
        sta ship_y                      ; $11DE
        jmp L_11EC                      ; $11E0
L_11E3
        lda ship_y                      ; $11E3  no thrust: gravity pulls down 1 pixel
        clc                             ; $11E5
        adc #$01                        ; $11E6
        cmp #$F9                        ; $11E8  floor at $F8
        bcc set_ship_y                  ; $11EA
L_11EC
        ldy #$08                        ; $11EC
        lda #$00                        ; $11EE
L_11F0
        sta CHARSET+$07,y               ; $11F0  clear bitmaps of characters 1-9
        sta CHARSET+$0F,y               ; $11F3
        sta CHARSET+$17,y               ; $11F6
        sta CHARSET+$1F,y               ; $11F9
        sta CHARSET+$27,y               ; $11FC
        sta CHARSET+$2F,y               ; $11FF
        sta CHARSET+$37,y               ; $1202
        sta CHARSET+$3F,y               ; $1205
        sta CHARSET+$47,y               ; $1208
        dey                             ; $120B
        bne L_11F0                      ; $120C
        pla                             ; $120E  old position
        tay                             ; $120F
        pla                             ; $1210
        tax                             ; $1211
        jsr xy_to_cell                  ; $1212
        lda #$00                        ; $1215
        sta colour                      ; $1217
        ldy #$03                        ; $1219  erase: 3 columns...
L_121B
        lda #$00                        ; $121B
        ldx #$03                        ; $121D  ...of 3 rows
L_121F
        jsr plot                        ; $121F
        inc row                         ; $1222
        dex                             ; $1224
        bne L_121F                      ; $1225
        lda row                         ; $1227
        sec                             ; $1229
        sbc #$03                        ; $122A
        sta row                         ; $122C
        inc col                         ; $122E
        dey                             ; $1230
        bne L_121B                      ; $1231

draw_ship
        ldx ship_x                      ; $1233
        ldy ship_y                      ; $1235
        jsr xy_to_cell                  ; $1237
        lda key_up                      ; $123A
        beq L_1242                      ; $123C
        lda #$0F                        ; $123E  thrusting: multicolour yellow
        bne L_1244                      ; $1240
L_1242
        lda #$0E                        ; $1242  otherwise: multicolour blue
L_1244
        sta colour                      ; $1244
        lda dying                       ; $1246
        beq L_124E                      ; $1248
        ldy #$02                        ; $124A  explosion is 2 columns wide
        bne L_1250                      ; $124C
L_124E
        ldy #$03                        ; $124E
L_1250
        lda #$01                        ; $1250  first ship character
L_1252
        ldx #$03                        ; $1252
L_1254
        jsr plot                        ; $1254
        clc                             ; $1257
        adc #$01                        ; $1258
        inc row                         ; $125A
        dex                             ; $125C
        bne L_1254                      ; $125D
        pha                             ; $125F
        lda row                         ; $1260
        sec                             ; $1262
        sbc #$03                        ; $1263
        sta row                         ; $1265
        inc col                         ; $1267
        pla                             ; $1269
        dey                             ; $126A
        bne L_1252                      ; $126B
        lda ship_moved                  ; $126D
        bne build_ship                  ; $126F
        lda dying                       ; $1271
        bne build_ship                  ; $1273
        rts                             ; $1275

build_ship
        lda ship_x                      ; $1276  pick image for x AND 6
        and #$06                        ; $1278
        tax                             ; $127A
        lda ship_frames,x               ; $127B
        sta ptr_img                     ; $127D
        inx                             ; $127F
        lda ship_frames,x               ; $1280
        sta ptr_img+1                   ; $1282
        lda ship_y                      ; $1284
        and #$07                        ; $1286
        tax                             ; $1288
        sta img_dest                    ; $1289  vertical offset inside the characters
        lda #$03                        ; $128B  3 columns
        sta cnt_b                       ; $128D
        ldy #$00                        ; $128F
        lda key_up                      ; $1291
        beq L_1299                      ; $1293
        lda #$0C                        ; $1295  thrusting: all 12 lines, with flame
        bne L_129B                      ; $1297
L_1299
        lda #$08                        ; $1299  otherwise: only the top 8 lines
L_129B
        pha                             ; $129B
L_129C
        sta cnt_a                       ; $129C
L_129E
        lda (ptr_img),y                 ; $129E
        sta CHARSET+$08,x               ; $12A0
        inx                             ; $12A3
        iny                             ; $12A4
        dec cnt_a                       ; $12A5
        bne L_129E                      ; $12A7
        ldy #$00                        ; $12A9
        lda #$0C                        ; $12AB  next image column (12 bytes)
        clc                             ; $12AD
        adc ptr_img                     ; $12AE
        sta ptr_img                     ; $12B0
        lda #$00                        ; $12B2
        adc ptr_img+1                   ; $12B4
        sta ptr_img+1                   ; $12B6
        lda #$18                        ; $12B8  next character column (3 chars = 24 bytes)
        clc                             ; $12BA
        adc img_dest                    ; $12BB
        sta img_dest                    ; $12BD
        tax                             ; $12BF
        pla                             ; $12C0
        pha                             ; $12C1
        dec cnt_b                       ; $12C2
        bne L_129C                      ; $12C4
        pla                             ; $12C6
        rts                             ; $12C7

;------------------------------------------------------------------------------
; Pixel position X,Y -> character col,row.
;------------------------------------------------------------------------------
xy_to_cell
        tya                             ; $12C8
        lsr a                           ; $12C9
        lsr a                           ; $12CA
        lsr a                           ; $12CB
        sta row                         ; $12CC
        txa                             ; $12CE
        lsr a                           ; $12CF
        lsr a                           ; $12D0
        lsr a                           ; $12D1
        sta col                         ; $12D2
        rts                             ; $12D4

;------------------------------------------------------------------------------
; FIRE.  Two lasers may be in flight: slot 0 from the left wing tip, slot 1 from
; the right.  Returns carry set if a shot was started.
;------------------------------------------------------------------------------
fire_laser
        lda ship_y                      ; $12D5
        cmp #$80                        ; $12D7  no shooting while still dropping in
        bcs L_12DC                      ; $12D9
        rts                             ; $12DB
L_12DC
        lda laser_state                 ; $12DC
        bne L_12E9                      ; $12DE
        ldx #$00                        ; $12E0  slot 0
        lda ship_x                      ; $12E2
        sta laser_x                     ; $12E4
        jmp L_12F6                      ; $12E6
L_12E9
        lda laser_state+1               ; $12E9
        bne laser_none                  ; $12EB  both busy
        lda ship_x                      ; $12ED  slot 1, 12 pixels to the right
        clc                             ; $12EF
        adc #$0C                        ; $12F0
        sta laser_x+1                   ; $12F2
        ldx #$01                        ; $12F4
L_12F6
        lda #$01                        ; $12F6
        sta laser_state,x               ; $12F8  state 1 = flying
        lda ship_y                      ; $12FA
        sta laser_y,x                   ; $12FC
        tay                             ; $12FE
        and #$04                        ; $12FF
        beq L_1307                      ; $1301  choose upper or lower half character
        lda #$0A                        ; $1303
        bne L_1309                      ; $1305
L_1307
        lda #$0B                        ; $1307
L_1309
        sta laser_chr,x                 ; $1309
        txa                             ; $130B
        pha                             ; $130C
        lda laser_x,x                   ; $130D
        tax                             ; $130F
        jsr xy_to_cell                  ; $1310
        jsr row_addr                    ; $1313
        pla                             ; $1316
        tax                             ; $1317
        lda col                         ; $1318
        clc                             ; $131A
        adc ptr_scr                     ; $131B
        sta laser_lo,x                  ; $131D  screen address of the shot
        lda #$00                        ; $131F
        adc ptr_scr+1                   ; $1321
        sta laser_hi,x                  ; $1323
        lda laser_x,x                   ; $1325
        and #$07                        ; $1327
        clc                             ; $1329
        adc laser_chr,x                 ; $132A  +0,2,4,6 for the x offset
        sta laser_chr,x                 ; $132C
        sec                             ; $132E  carry set: fired
        rts                             ; $132F

;------------------------------------------------------------------------------
; MOVE BOTH LASERS.  laser_state: 0 free, 1-$1B flying, $1C-$20 burst animation.
; A shot climbs 4 pixels a frame, so its reach is 27 frames = 108 pixels.
;------------------------------------------------------------------------------
move_lasers
        ldx #$00                        ; $1330
        jsr move_laser                  ; $1332
        ldx #$01                        ; $1335

move_laser
        lda laser_state,x               ; $1337
        bne L_133D                      ; $1339

laser_none
        clc                             ; $133B  carry clear: nothing done
        rts                             ; $133C
L_133D
        cmp #$1C                        ; $133D
        bcs laser_burst                 ; $133F
        lda #$0B                        ; $1341  multicolour cyan
        sta colour                      ; $1343
        lda laser_lo,x                  ; $1345
        sta ptr_scr                     ; $1347
        lda laser_hi,x                  ; $1349
        sta ptr_scr+1                   ; $134B
        ldy #$00                        ; $134D
        tya                             ; $134F
        sta (ptr_scr),y                 ; $1350  erase
        lda laser_y,x                   ; $1352
        sec                             ; $1354
        sbc #$04                        ; $1355  up 4 pixels
        sta laser_y,x                   ; $1357
        lda laser_chr,x                 ; $1359
        eor #$01                        ; $135B  flip lower/upper half
        sta laser_chr,x                 ; $135D
        and #$01                        ; $135F
        bne laser_draw                  ; $1361
        lda laser_lo,x                  ; $1363  moved into the next row up
        sec                             ; $1365
        sbc #$10                        ; $1366
        sta laser_lo,x                  ; $1368
        sta ptr_scr                     ; $136A
        lda laser_hi,x                  ; $136C
        sbc #$00                        ; $136E
        sta laser_hi,x                  ; $1370
        sta ptr_scr+1                   ; $1372

laser_draw
        lda laser_state,x               ; $1374
        clc                             ; $1376
        adc #$01                        ; $1377  state + 1
        sta laser_state,x               ; $1379
        ldy #$00                        ; $137B
        lda laser_chr,x                 ; $137D
        sta (ptr_scr),y                 ; $137F
        jsr to_colour                   ; $1381  now the colour cell
        ldy #$00                        ; $1384
        lda colour                      ; $1386
        sta (ptr_scr),y                 ; $1388
        rts                             ; $138A

;------------------------------------------------------------------------------
; Laser burst: characters $12,$12,$13,$12,$13, then free the slot.
;------------------------------------------------------------------------------
laser_burst
        sec                             ; $138B
        sbc #$1C                        ; $138C
        bne L_1398                      ; $138E
        lda #$08                        ; $1390  burst sound
        sta snd_burst                   ; $1392
L_1394
        lda #$12                        ; $1394  small burst
        bne L_13B6                      ; $1396
L_1398
        cmp #$01                        ; $1398
        beq L_1394                      ; $139A
        cmp #$02                        ; $139C
        bne L_13A4                      ; $139E
L_13A0
        lda #$13                        ; $13A0  large burst
        bne L_13B6                      ; $13A2
L_13A4
        cmp #$03                        ; $13A4
        beq L_1394                      ; $13A6
        cmp #$04                        ; $13A8
        beq L_13A0                      ; $13AA
        lda #$FF                        ; $13AC  becomes 0 (free) at laser_draw
        sta laser_state,x               ; $13AE
        lda #$00                        ; $13B0
        sta laser_chr,x                 ; $13B2
        beq L_13BA                      ; $13B4
L_13B6
        sta laser_chr,x                 ; $13B6
        lda #$01                        ; $13B8  white
L_13BA
        sta colour                      ; $13BA
        lda laser_lo,x                  ; $13BC
        sta ptr_scr                     ; $13BE
        lda laser_hi,x                  ; $13C0
        sta ptr_scr+1                   ; $13C2
        jmp laser_draw                  ; $13C4
        rts                             ; $13C7  stray RTS, never reached

;------------------------------------------------------------------------------
; MAYBE DROP A BOMB from the current alien (1 chance in 32 per call).
;------------------------------------------------------------------------------
drop_bomb
        lda flags                       ; $13C8
        and #$18                        ; $13CA  not while diving or retreating
        bne L_13D4                      ; $13CC
        lda bombs                       ; $13CE
        cmp #$0D                        ; $13D0  bomb table holds 12
        bcc L_13D5                      ; $13D2
L_13D4
        rts                             ; $13D4
L_13D5
        jsr random                      ; $13D5
        and #$1F                        ; $13D8
        bne L_13D4                      ; $13DA
        txa                             ; $13DC
        pha                             ; $13DD
        ldx #$00                        ; $13DE  look for a free slot
        ldy #$0C                        ; $13E0
L_13E2
        lda BM_CHAR,x                   ; $13E2
        beq L_13F2                      ; $13E5
        txa                             ; $13E7
        clc                             ; $13E8
        adc #$05                        ; $13E9
        tax                             ; $13EB
        dey                             ; $13EC
        bne L_13E2                      ; $13ED
L_13EF
        pla                             ; $13EF
        tax                             ; $13F0
        rts                             ; $13F1
L_13F2
        lda col                         ; $13F2  x = middle of the character
        asl a                           ; $13F4
        asl a                           ; $13F5
        asl a                           ; $13F6
        clc                             ; $13F7
        adc #$04                        ; $13F8
        sta BM_X,x                      ; $13FA
        lda row                         ; $13FD
        cmp #$02                        ; $13FF  not from the two status rows
        bcc L_13EF                      ; $1401
        asl a                           ; $1403
        asl a                           ; $1404
        asl a                           ; $1405
        sta BM_Y,x                      ; $1406  y
        and #$04                        ; $1409  always 0 here (y is a multiple of 8)...
        beq L_1411                      ; $140B
        lda #$0A                        ; $140D  ...so this branch is dead code
        bne L_1413                      ; $140F
L_1411
        lda #$0B                        ; $1411
L_1413
        sta BM_CHAR,x                   ; $1413
        lda old_ptr                     ; $1416  starts at the alien's own cell
        sta BM_LO,x                     ; $1418
        lda old_ptr+1                   ; $141B
        sta BM_HI,x                     ; $141D
        lda BM_X,x                      ; $1420
        and #$07                        ; $1423
        clc                             ; $1425
        adc BM_CHAR,x                   ; $1426  x offset 4 selects characters $0E/$0F
        sta BM_CHAR,x                   ; $1429
        inc bombs                       ; $142C
        pla                             ; $142E
        tax                             ; $142F
        sec                             ; $1430
        rts                             ; $1431

;------------------------------------------------------------------------------
; MOVE ALL BOMBS (12 records of 5 bytes).
;------------------------------------------------------------------------------
move_bombs
        lda #$0C                        ; $1432
        sta cnt_c                       ; $1434
        ldx #$00                        ; $1436
L_1438
        jsr move_bomb                   ; $1438
        txa                             ; $143B
        clc                             ; $143C
        adc #$05                        ; $143D
        tax                             ; $143F
        dec cnt_c                       ; $1440
        bne L_1438                      ; $1442
        rts                             ; $1444

move_bomb
        lda BM_CHAR,x                   ; $1445
        bne L_144B                      ; $1448
        rts                             ; $144A
L_144B
        lda BM_LO,x                     ; $144B
        sta ptr_scr                     ; $144E
        lda BM_HI,x                     ; $1450
        sta ptr_scr+1                   ; $1453
        ldy #$00                        ; $1455
        tya                             ; $1457
        sta (ptr_scr),y                 ; $1458  erase
        lda BM_Y,x                      ; $145A
        cmp #$FC                        ; $145D  off the bottom?
        bcs kill_bomb                   ; $145F
        clc                             ; $1461
        adc #$04                        ; $1462  down 4 pixels
        sta BM_Y,x                      ; $1464
        sta row                         ; $1467
        lda BM_X,x                      ; $1469
        sta col                         ; $146C
        lda BM_CHAR,x                   ; $146E
        eor #$01                        ; $1471  flip upper/lower half
        sta BM_CHAR,x                   ; $1473
        and #$01                        ; $1476
        bne L_148F                      ; $1478
        lda BM_LO,x                     ; $147A  next screen row
        clc                             ; $147D
        adc #$10                        ; $147E
        sta BM_LO,x                     ; $1480
        sta ptr_scr                     ; $1483
        lda BM_HI,x                     ; $1485
        adc #$00                        ; $1488
        sta BM_HI,x                     ; $148A
        sta ptr_scr+1                   ; $148D
L_148F
        jsr hit_ship                    ; $148F
        bcs kill_bomb                   ; $1492  hit the ship: remove
        ldy #$00                        ; $1494
        lda BM_CHAR,x                   ; $1496
        sta (ptr_scr),y                 ; $1499
        jsr to_colour                   ; $149B
        ldy #$00                        ; $149E
        lda #$0D                        ; $14A0  multicolour green
        sta (ptr_scr),y                 ; $14A2
        rts                             ; $14A4

;------------------------------------------------------------------------------
; Is pixel (col,row) inside the ship (x..x+14, y..y+7)?  Carry set if so.
; Also starts the ship's death unless aliens are still in their grace period.
;------------------------------------------------------------------------------
hit_ship
        lda col                         ; $14A5
        cmp ship_x                      ; $14A7
        bcc L_14B4                      ; $14A9
        lda ship_x                      ; $14AB
        clc                             ; $14AD
        adc #$0E                        ; $14AE
        cmp col                         ; $14B0
        bcs L_14B6                      ; $14B2
L_14B4
        clc                             ; $14B4
        rts                             ; $14B5
L_14B6
        lda row                         ; $14B6
        cmp ship_y                      ; $14B8
        bcc L_14B4                      ; $14BA
        lda ship_y                      ; $14BC
        clc                             ; $14BE
        adc #$07                        ; $14BF
        cmp row                         ; $14C1
        bcc L_14B4                      ; $14C3
        lda dying                       ; $14C5
        bne L_14D1                      ; $14C7  already dying
        lda grace                       ; $14C9
        bne L_14D1                      ; $14CB  grace period: ship is safe
        lda #$01                        ; $14CD  ship starts to explode
        sta dying                       ; $14CF
L_14D1
        sec                             ; $14D1
        rts                             ; $14D2

kill_bomb
        lda #$00                        ; $14D3
        sta BM_CHAR,x                   ; $14D5
        dec bombs                       ; $14D8
        rts                             ; $14DA

;------------------------------------------------------------------------------
; MOVE ALL ALIENS (12 records of 12 bytes, see ALIEN RECORD above).
;------------------------------------------------------------------------------
move_aliens
        ldx #$00                        ; $14DB
        stx alien_no                    ; $14DD
        stx swarm_set                   ; $14DF  swarm direction not chosen yet
        inc anim_div                    ; $14E1

alien_loop
        lda AL_FLAGS,x                  ; $14E3
        ora orders                      ; $14E6  add dive / retreat order from the main loop
        sta flags                       ; $14E8
        and #$80                        ; $14EA
        bne L_14F1                      ; $14EC
        jmp next_alien                  ; $14EE  slot empty
L_14F1
        lda anim_div                    ; $14F1
        and #$07                        ; $14F3
        bne L_14FA                      ; $14F5
        inc AL_ANIM,x                   ; $14F7  animation frame + 1 every 8 frames
L_14FA
        lda AL_ANIM,x                   ; $14FA
        and #$03                        ; $14FD
        sta anim                        ; $14FF
        lda #$00                        ; $1501
        sta removed                     ; $1503
        lda AL_COL,x                    ; $1505
        pha                             ; $1508
        sta col                         ; $1509
        lda AL_ROW,x                    ; $150B
        pha                             ; $150E
        sta row                         ; $150F
        lda AL_LO,x                     ; $1511  remember where it is drawn now
        sta old_ptr                     ; $1514
        lda AL_HI,x                     ; $1516
        sta old_ptr+1                   ; $1519
        lda grace                       ; $151B
        beq L_1523                      ; $151D
        dec grace                       ; $151F  grace counter drops once per alien
        bne L_1536                      ; $1521  still in grace: cannot be hit
L_1523
        lda flags                       ; $1523
        and #$20                        ; $1525
        bne L_1536                      ; $1527  waiting off-screen: cannot be hit
        ldy #$00                        ; $1529
        jsr laser_hits                  ; $152B  hit by laser 0?
        ldy #$01                        ; $152E
        jsr laser_hits                  ; $1530  hit by laser 1?
        jsr alien_hits_ship             ; $1533  touching the ship?
L_1536
        pla                             ; $1536
        sta row                         ; $1537
        pla                             ; $1539
        sta col                         ; $153A
        lda frame                       ; $153C
        and #$07                        ; $153E  aliens move only every 8th frame
        beq L_154B                      ; $1540
        lda flags                       ; $1542
        and #$20                        ; $1544
        beq draw_alien                  ; $1546
        jmp save_alien                  ; $1548
L_154B
        lda flags                       ; $154B
        and #$20                        ; $154D
        beq L_155E                      ; $154F
        dec row                         ; $1551  waiting: row counts down as a delay
        beq L_1558                      ; $1553
        jmp save_alien                  ; $1555
L_1558
        lda flags                       ; $1558  enter the screen
        and #$DF                        ; $155A
        sta flags                       ; $155C
L_155E
        lda grace                       ; $155E
        beq L_156A                      ; $1560
        lda #$04                        ; $1562  grace period: drift straight down
        jsr step_dir                    ; $1564
        jmp draw_alien                  ; $1567
L_156A
        lda flags                       ; $156A
        and #$40                        ; $156C
        beq L_1578                      ; $156E
        dec AL_CNT,x                    ; $1570  exploding: count down
        beq kill_alien                  ; $1573
        jmp draw_alien                  ; $1575
L_1578
        lda flags                       ; $1578
        and #$10                        ; $157A
        beq L_1599                      ; $157C
        dec row                         ; $157E  retreating: up 1 + 1 rows
        lda #$00                        ; $1580

alien_step
        jsr step_dir                    ; $1582
        lda row                         ; $1585
        cmp #$03                        ; $1587
        bcs L_15A6                      ; $1589

kill_alien
        lda #$FF                        ; $158B  reached the top or finished exploding
        sta removed                     ; $158D
        lda #$00                        ; $158F
        sta AL_FLAGS,x                  ; $1591
        dec aliens_left                 ; $1594  one alien fewer
        jmp draw_alien                  ; $1596
L_1599
        lda flags                       ; $1599
        and #$08                        ; $159B
        beq L_15A6                      ; $159D
        inc row                         ; $159F  diving: down 1 + 1 rows, wraps to the top
        lda #$04                        ; $15A1
        jmp alien_step                  ; $15A3
L_15A6
        jsr drop_bomb                   ; $15A6
        jsr alien_ai                    ; $15A9  wave-specific movement

draw_alien
        ldy #$00                        ; $15AC
        tya                             ; $15AE
        sta (old_ptr),y                 ; $15AF  erase old position
        lda flags                       ; $15B1
        and #$04                        ; $15B3
        beq L_15BB                      ; $15B5
        tya                             ; $15B7
        iny                             ; $15B8
        sta (old_ptr),y                 ; $15B9  two characters wide
L_15BB
        lda removed                     ; $15BB
        bne next_alien                  ; $15BD
        jsr cell_addr                   ; $15BF
        lda ptr_scr                     ; $15C2
        sta AL_LO,x                     ; $15C4
        lda ptr_scr+1                   ; $15C7
        sta AL_HI,x                     ; $15C9
        ldy #$00                        ; $15CC
        lda flags                       ; $15CE
        and #$02                        ; $15D0
        beq L_15DB                      ; $15D2
        lda anim                        ; $15D4  two animation frames
        and #$01                        ; $15D6
        jmp L_15DD                      ; $15D8
L_15DB
        lda anim                        ; $15DB  or four
L_15DD
        pha                             ; $15DD
        lda flags                       ; $15DE
        and #$04                        ; $15E0
        beq L_15E7                      ; $15E2
        pla                             ; $15E4
        asl a                           ; $15E5  frames are 2 characters apart when wide
        pha                             ; $15E6
L_15E7
        pla                             ; $15E7
        clc                             ; $15E8
        adc AL_CHAR,x                   ; $15E9
        pha                             ; $15EC
        sta (ptr_scr),y                 ; $15ED
        lda flags                       ; $15EF
        and #$04                        ; $15F1
        beq L_15FF                      ; $15F3
        iny                             ; $15F5
        pla                             ; $15F6
        clc                             ; $15F7
        adc #$01                        ; $15F8  right half
        sta (ptr_scr),y                 ; $15FA
        dey                             ; $15FC
        beq L_1600                      ; $15FD
L_15FF
        pla                             ; $15FF
L_1600
        jsr to_colour                   ; $1600
        lda AL_COLOUR,x                 ; $1603  colour
        sta (ptr_scr),y                 ; $1606
        iny                             ; $1608
        sta (ptr_scr),y                 ; $1609

save_alien
        lda col                         ; $160B
        sta AL_COL,x                    ; $160D
        lda row                         ; $1610
        sta AL_ROW,x                    ; $1612
        lda flags                       ; $1615
        sta AL_FLAGS,x                  ; $1617

next_alien
        inc alien_no                    ; $161A
        lda alien_no                    ; $161C
        cmp #$0C                        ; $161E
        beq L_162A                      ; $1620
        txa                             ; $1622
        clc                             ; $1623
        adc #$0C                        ; $1624
        tax                             ; $1626
        jmp alien_loop                  ; $1627
L_162A
        rts                             ; $162A

;------------------------------------------------------------------------------
; Jump to this alien's movement routine.
;------------------------------------------------------------------------------
alien_ai
        lda AL_AILO,x                   ; $162B
        sta ai_vec                      ; $162E
        lda AL_AIHI,x                   ; $1630
        sta ai_vec+1                    ; $1633
        jmp (ai_vec)                    ; $1635

;------------------------------------------------------------------------------
; Move (col,row) one step in direction A: 0 up, 1 up-right, 2 right ... 7 up-left.
;------------------------------------------------------------------------------
step_dir
        tay                             ; $1638
        lda col                         ; $1639
        clc                             ; $163B
        adc dir_dx,y                    ; $163C
        sta col                         ; $163F
        lda row                         ; $1641
        clc                             ; $1643
        adc dir_dy,y                    ; $1644
        sta row                         ; $1647
        jmp wrap_cell                   ; $1649

; Direction tables: 0 up, then clockwise in 45-degree steps.
dir_dx
        .byte $00,$01,$01,$01,$00,$FF,$FF,$FF,$00

dir_dy
        .byte $FF,$FF,$00,$01,$01,$01,$00,$FF

index_x12
        lda alien_no                    ; $165D  X = alien number * 12
        jmp L_1664                      ; $165F

wave_x12
        lda wave                        ; $1662  X = wave number * 12
L_1664
        asl a                           ; $1664
        asl a                           ; $1665
        sta temp                        ; $1666
        asl a                           ; $1668
        clc                             ; $1669
        adc temp                        ; $166A
        tax                             ; $166C
        rts                             ; $166D

;------------------------------------------------------------------------------
; SET UP THE WAVE: clear records, copy the template 12 times, place the aliens.
;------------------------------------------------------------------------------
init_wave
        ldy #$CC                        ; $166E
        lda #$00                        ; $1670
L_1672
        sta ALIENS-1,y                  ; $1672  clear alien and bomb tables
        dey                             ; $1675
        bne L_1672                      ; $1676
        ldx wave                        ; $1678
        lda wave_grace,x                ; $167A
        sta grace                       ; $167D  grace period for this wave
        lda wave_count,x                ; $167F  always 12
        sta aliens_left                 ; $1682
        sta cnt_c                       ; $1684
        jsr wave_x12                    ; $1686
        txa                             ; $1689
        pha                             ; $168A
        ldy #$00                        ; $168B
L_168D
        jsr copy_template               ; $168D  copy the 12-byte template for each alien
        pla                             ; $1690
        pha                             ; $1691
        tax                             ; $1692
        dec cnt_c                       ; $1693
        bne L_168D                      ; $1695
        pla                             ; $1697
        lda aliens_left                 ; $1698
        sta cnt_d                       ; $169A
        lda #$00                        ; $169C
        sta alien_no                    ; $169E
        jsr wave_x12                    ; $16A0
        txa                             ; $16A3
        tay                             ; $16A4
L_16A5
        jsr index_x12                   ; $16A5
        lda start_cols,y                ; $16A8
        sta AL_COL,x                    ; $16AB
        lda start_rows,y                ; $16AE
        sta AL_ROW,x                    ; $16B1
        jsr random                      ; $16B4
        and #$03                        ; $16B7
        sta AL_ANIM,x                   ; $16B9  random first animation frame
        tya                             ; $16BC
        pha                             ; $16BD
        lda AL_ANIM,x                   ; $16BE
        tay                             ; $16C1
        lda alien_colours,y             ; $16C2  random colour 3-6; keeps multicolour bit
        ora AL_COLOUR,x                 ; $16C5
        sta AL_COLOUR,x                 ; $16C8
        pla                             ; $16CB
        tay                             ; $16CC
        iny                             ; $16CD
        inc alien_no                    ; $16CE
        dec cnt_d                       ; $16D0
        bne L_16A5                      ; $16D2
        rts                             ; $16D4

; Cyan, purple, green, blue.
alien_colours
        .byte $03,$04,$05,$06

copy_template
        lda #$0C                        ; $16D9
        sta cnt_d                       ; $16DB
L_16DD
        lda wave_templates,x            ; $16DD
        sta AL_COL,y                    ; $16E0
        inx                             ; $16E3
        iny                             ; $16E4
        dec cnt_d                       ; $16E5
        bne L_16DD                      ; $16E7
        rts                             ; $16E9

;------------------------------------------------------------------------------
; LASER Y vs CURRENT ALIEN (character-cell test).
;------------------------------------------------------------------------------
laser_hits
        lda laser_state,y               ; $16EA
        beq L_1724                      ; $16ED
        cmp #$1C                        ; $16EF  already bursting
        bcs L_1724                      ; $16F1
        lda laser_x,y                   ; $16F3
        lsr a                           ; $16F6
        lsr a                           ; $16F7
        lsr a                           ; $16F8
        and #$0F                        ; $16F9
        cmp col                         ; $16FB
        beq L_1710                      ; $16FD
        sta cnt_c                       ; $16FF
        lda flags                       ; $1701
        and #$04                        ; $1703
        beq L_1724                      ; $1705
        lda col                         ; $1707  wide alien: test second cell as well
        clc                             ; $1709
        adc #$01                        ; $170A
        cmp cnt_c                       ; $170C
        bne L_1724                      ; $170E
L_1710
        lda laser_y,y                   ; $1710
        lsr a                           ; $1713
        lsr a                           ; $1714
        lsr a                           ; $1715
        and #$1F                        ; $1716
        cmp row                         ; $1718
        bne L_1724                      ; $171A
        lda #$1C                        ; $171C  laser starts its burst
        sta laser_state,y               ; $171E
        jsr alien_hit                   ; $1721
L_1724
        rts                             ; $1724

;------------------------------------------------------------------------------
; CURRENT ALIEN vs SHIP: test two points, 8 pixels apart.
;------------------------------------------------------------------------------
alien_hits_ship
        lda col                         ; $1725
        asl a                           ; $1727
        asl a                           ; $1728
        asl a                           ; $1729
        sta col                         ; $172A
        lda row                         ; $172C
        asl a                           ; $172E
        asl a                           ; $172F
        asl a                           ; $1730
        sta row                         ; $1731
        jsr hit_ship                    ; $1733
        bcs alien_hit                   ; $1736
        lda col                         ; $1738
        clc                             ; $173A
        adc #$08                        ; $173B
        sta col                         ; $173D
        jsr hit_ship                    ; $173F
        bcc L_1724                      ; $1742

;------------------------------------------------------------------------------
; Alien destroyed: start its explosion and score it.
;------------------------------------------------------------------------------
alien_hit
        lda flags                       ; $1744
        and #$40                        ; $1746
        bne L_1724                      ; $1748  already exploding
        lda #$30                        ; $174A  explosion noise
        sta snd_boom                    ; $174C
        lda #$08                        ; $174E  explode for 8 moves (64 frames)
        sta AL_CNT,x                    ; $1750
        lda flags                       ; $1753
        ora #$40                        ; $1755
        sta flags                       ; $1757
        and #$04                        ; $1759
        beq L_1761                      ; $175B
        lda #$36                        ; $175D  wide explosion characters
        bne L_1763                      ; $175F
L_1761
        lda #$3A                        ; $1761  narrow explosion characters
L_1763
        sta AL_CHAR,x                   ; $1763
        lda #$01                        ; $1766  white
        sta AL_COLOUR,x                 ; $1768
        jmp add_score                   ; $176B  score += level number

;------------------------------------------------------------------------------
; WAVE 4 AI ("birds"): one step in a random direction, slight drift down.
;------------------------------------------------------------------------------
ai_random
        jsr random                      ; $176E
        and #$07                        ; $1771
        jsr step_dir                    ; $1773
        jmp maybe_down                  ; $1776

;------------------------------------------------------------------------------
; WAVE 1 AI ("darts"): left 1 or 2 columns, sometimes down.
;------------------------------------------------------------------------------
ai_left
        dec col                         ; $1779
        jsr random                      ; $177B
        and #$01                        ; $177E
        beq L_1784                      ; $1780
        dec col                         ; $1782
L_1784
        jmp maybe_down                  ; $1784

;------------------------------------------------------------------------------
; WAVE 2 AI ("butterflies"): jitter left/right, two chances to move down.
;------------------------------------------------------------------------------
ai_jitter
        jsr random                      ; $1787
        and #$01                        ; $178A
        beq L_1796                      ; $178C
        inc col                         ; $178E
L_1790
        jsr maybe_down                  ; $1790
        jmp maybe_down                  ; $1793
L_1796
        dec col                         ; $1796
        jmp L_1790                      ; $1798

;------------------------------------------------------------------------------
; WAVE 3 AI ("crawlers"): the first alien picks a direction, the whole swarm
; follows, and everything also sinks one row.
;------------------------------------------------------------------------------
ai_swarm
        lda swarm_set                   ; $179B
        bne L_17AA                      ; $179D
        lda #$FF                        ; $179F
        sta swarm_set                   ; $17A1
        jsr random                      ; $17A3
        and #$07                        ; $17A6
        sta swarm_dir                   ; $17A8
L_17AA
        inc row                         ; $17AA
        lda swarm_dir                   ; $17AC
        jmp step_dir                    ; $17AE

;------------------------------------------------------------------------------
; WAVE 5 AI ("blocks"): odd aliens go down-right, even ones down-left.
;------------------------------------------------------------------------------
ai_diagonal
        lda alien_no                    ; $17B1
        and #$01                        ; $17B3
        beq L_17BC                      ; $17B5
        lda #$03                        ; $17B7
        jmp step_dir                    ; $17B9
L_17BC
        lda #$05                        ; $17BC
        jmp step_dir                    ; $17BE

;------------------------------------------------------------------------------
; WAVE 6 AI ("squares"): march sideways, drop 3 rows at each edge.
;------------------------------------------------------------------------------
ai_march
        lda AL_CNT,x                    ; $17C1
        bne L_17F2                      ; $17C4
        lda AL_DIR,x                    ; $17C6
        cmp #$02                        ; $17C9
        beq L_17D6                      ; $17CB
        lda col                         ; $17CD
        beq L_17E1                      ; $17CF
        dec col                         ; $17D1
        jmp wrap_cell                   ; $17D3
L_17D6
        lda col                         ; $17D6
        cmp #$0F                        ; $17D8
        beq L_17EE                      ; $17DA
        inc col                         ; $17DC
        jmp wrap_cell                   ; $17DE
L_17E1
        lda #$02                        ; $17E1  now go right
L_17E3
        sta AL_DIR,x                    ; $17E3
        lda #$03                        ; $17E6  after dropping 3 rows
        sta AL_CNT,x                    ; $17E8
        jmp wrap_cell                   ; $17EB
L_17EE
        lda #$06                        ; $17EE  now go left
        bne L_17E3                      ; $17F0
L_17F2
        inc row                         ; $17F2
        dec AL_CNT,x                    ; $17F4
        jmp wrap_cell                   ; $17F7

;------------------------------------------------------------------------------
; WAVE 7 AI ("rings"): hold a direction for 0-7 steps, then turn 90 degrees right.
; The step on which it turns uses the random count as its direction (a slip?).
;------------------------------------------------------------------------------
ai_spiral
        dec AL_CNT,x                    ; $17FA
        beq L_1805                      ; $17FD
        lda AL_DIR,x                    ; $17FF
        jmp step_dir                    ; $1802
L_1805
        lda AL_DIR,x                    ; $1805
        clc                             ; $1808
        adc #$02                        ; $1809
        and #$07                        ; $180B
        sta AL_DIR,x                    ; $180D
        jsr random                      ; $1810
        and #$07                        ; $1813
        sta AL_CNT,x                    ; $1815
        inc AL_CNT,x                    ; $1818
        jmp step_dir                    ; $181B  A is still the random count, not AL_DIR

;------------------------------------------------------------------------------
; WAVE 8 AI ("arches"): wander sideways until above the ship, then dive 1-16 rows.
;------------------------------------------------------------------------------
ai_hunt
        lda AL_CNT,x                    ; $181E
        bne L_1846                      ; $1821
L_1823
        lda ship_x                      ; $1823
        lsr a                           ; $1825
        lsr a                           ; $1826
        lsr a                           ; $1827
        and #$0F                        ; $1828
        cmp col                         ; $182A  above ship's left column?
        beq L_1850                      ; $182C
        clc                             ; $182E
        adc #$01                        ; $182F
        cmp col                         ; $1831  or the next one?
        beq L_1850                      ; $1833
        jsr random                      ; $1835  no: random step left or right
        and #$01                        ; $1838
        beq L_1841                      ; $183A
        inc col                         ; $183C
        jmp wrap_cell                   ; $183E
L_1841
        dec col                         ; $1841
        jmp wrap_cell                   ; $1843
L_1846
        dec AL_CNT,x                    ; $1846
        beq L_1823                      ; $1849
        inc row                         ; $184B
        jmp wrap_cell                   ; $184D
L_1850
        jsr random                      ; $1850
        and #$0F                        ; $1853
        clc                             ; $1855
        adc #$01                        ; $1856
        sta AL_CNT,x                    ; $1858
        bne L_1846                      ; $185B

;------------------------------------------------------------------------------
; One chance in four of moving down a row.
;------------------------------------------------------------------------------
maybe_down
        jsr random                      ; $185D
        and #$03                        ; $1860
        beq L_1866                      ; $1862
        bne wrap_cell                   ; $1864
L_1866
        inc row                         ; $1866

wrap_cell
        lda col                         ; $1868  col mod 16, row mod 32
        and #$0F                        ; $186A
        sta col                         ; $186C
        lda row                         ; $186E
        and #$1F                        ; $1870
        sta row                         ; $1872
        rts                             ; $1874

init_vic
        ldx #$10                        ; $1875
L_1877
        lda vic_init-1,x                ; $1877
        sta VIC-1,x                     ; $187A
        dex                             ; $187D
        bne L_1877                      ; $187E
        rts                             ; $1880

; VIC registers $9000-$900F: 16 columns x 32 rows, screen $1E00, characters
; $1C00, auxiliary colour orange, black background, red border.
vic_init
        .byte $14,$16,$90,$C0,$00,$FF,$00,$00
        .byte $FF,$FF,$00,$00,$00,$00,$80,$0A

;------------------------------------------------------------------------------
; READ CONTROLS.  Sets key_dir (1 right, 2 left), key_shoot and key_up.
; Nothing is cleared here: the game frame clears them after use.
;------------------------------------------------------------------------------
read_controls
        lda dying                       ; $1891
        beq L_1896                      ; $1893
        rts                             ; $1895
L_1896
        lda #<tab_left                  ; $1896  left?
        sta ptr_keys                    ; $1898
        lda #>tab_left                  ; $189A
        sta ptr_keys+1                  ; $189C
        jsr scan_keys                   ; $189E
        bcs L_18AA                      ; $18A1
        lda V1_PA                       ; $18A3  joystick left
        and #$10                        ; $18A6
        bne L_18B1                      ; $18A8
L_18AA
        lda #$02                        ; $18AA
L_18AC
        sta key_dir                     ; $18AC
        jmp L_18D2                      ; $18AE
L_18B1
        lda #<tab_right                 ; $18B1  right?
        sta ptr_keys                    ; $18B3
        lda #>tab_right                 ; $18B5
        sta ptr_keys+1                  ; $18B7
        jsr scan_keys                   ; $18B9
        bcs L_18CE                      ; $18BC
        ldx #$00                        ; $18BE  joystick right shares a line with the keyboard,
        stx V2_DDRB                     ; $18C0
        lda V2_PB                       ; $18C3  so port B becomes an input for a moment
        dex                             ; $18C6
        stx V2_DDRB                     ; $18C7
        and #$80                        ; $18CA
        bne L_18D2                      ; $18CC
L_18CE
        lda #$01                        ; $18CE
        bne L_18AC                      ; $18D0
L_18D2
        lda #<tab_fire                  ; $18D2  fire?
        sta ptr_keys                    ; $18D4
        lda #>tab_fire                  ; $18D6
        sta ptr_keys+1                  ; $18D8
        jsr scan_keys                   ; $18DA
        bcs L_18E6                      ; $18DD
        lda V1_PA                       ; $18DF  joystick fire
        and #$20                        ; $18E2
        bne L_18EA                      ; $18E4
L_18E6
        lda #$FF                        ; $18E6
        sta key_shoot                   ; $18E8
L_18EA
        lda #<tab_thrust                ; $18EA  thrust?
        sta ptr_keys                    ; $18EC
        lda #>tab_thrust                ; $18EE
        sta ptr_keys+1                  ; $18F0
        jsr scan_keys                   ; $18F2
        bcs L_18FE                      ; $18F5
        lda V1_PA                       ; $18F7  joystick up
        and #$04                        ; $18FA
        bne L_1902                      ; $18FC
L_18FE
        lda #$FF                        ; $18FE
        sta key_up                      ; $1900
L_1902
        rts                             ; $1902

;------------------------------------------------------------------------------
; Scan all 8 keyboard columns against the mask table at (ptr_keys).
; Carry set if any key in the mask is down.
;------------------------------------------------------------------------------
scan_keys
        ldy #$08                        ; $1903
        ldx #$FE                        ; $1905
L_1907
        txa                             ; $1907  select one column
        sta V2_PB                       ; $1908
        sec                             ; $190B
        rol a                           ; $190C
        tax                             ; $190D
        lda V2_PA                       ; $190E
        eor #$FF                        ; $1911  1 = pressed
        and (ptr_keys),y                ; $1913
        bne L_191C                      ; $1915
        dey                             ; $1917
        bne L_1907                      ; $1918
        clc                             ; $191A
        rts                             ; $191B
L_191C
        sec                             ; $191C
        rts                             ; $191D

; KEY MASKS.  Entry n (1-8) is the row mask for column 8-n; entry 0 is unused.
; Thrust: middle row (A S D F G H J K L : ; = STOP), also F1, Q and left-arrow.
tab_thrust
        .byte $00,$00,$01,$7E,$80,$01,$7E,$01,$00

; Fire: upper row (W E R T Y U I O P @ * up-arrow left-arrow CTRL), 1, F3, CRSR-DOWN.
tab_fire
        .byte $00,$00,$7E,$80,$00,$80,$01,$7F,$01

; Right: SPACE Z C B M . right-SHIFT
tab_right
        .byte $00,$00,$00,$00,$7F,$00,$00,$00,$00

; Left: C= left-SHIFT X V N , /
tab_left
        .byte $00,$00,$00,$01,$00,$7E,$00,$00,$00

clear_screen
        ldx #$00                        ; $1942  white on black, all blank
L_1944
        lda #$01                        ; $1944
        sta COLRAM,x                    ; $1946
        sta COLRAM+$100,x               ; $1949
        lda #$00                        ; $194C
        sta init,x                      ; $194E
        sta SCREEN+$100,x               ; $1951
        dex                             ; $1954
        bne L_1944                      ; $1955
        rts                             ; $1957

;------------------------------------------------------------------------------
; Put character chr at col,row.
;------------------------------------------------------------------------------
put_char
        jsr row_addr                    ; $1958
        lda chr                         ; $195B

put_cell
        pha                             ; $195D
        lda col                         ; $195E
        and #$0F                        ; $1960
        tay                             ; $1962
        pla                             ; $1963
        sta (ptr_scr),y                 ; $1964
        rts                             ; $1966

put_colour
        pha                             ; $1967  store A in the colour cell at col,row
        jsr row_colour                  ; $1968
        pla                             ; $196B
        jmp put_cell                    ; $196C

row_colour
        jsr row_addr                    ; $196F

to_colour
        lda #$00                        ; $1972  ptr_scr: screen -> colour RAM (+$7800)
        clc                             ; $1974
        adc ptr_scr                     ; $1975
        sta ptr_scr                     ; $1977
        lda #$78                        ; $1979
        adc ptr_scr+1                   ; $197B
        sta ptr_scr+1                   ; $197D
        rts                             ; $197F

row_addr
        lda row                         ; $1980  ptr_scr = start of screen line row
        and #$1F                        ; $1982
        asl a                           ; $1984
        tay                             ; $1985
        lda row_table,y                 ; $1986
        sta ptr_scr                     ; $1989
        iny                             ; $198B
        lda row_table,y                 ; $198C
        sta ptr_scr+1                   ; $198F
        rts                             ; $1991

cell_addr
        jsr row_addr                    ; $1992  ptr_scr = address of col,row
        lda col                         ; $1995
        and #$0F                        ; $1997
        clc                             ; $1999
        adc ptr_scr                     ; $199A
        sta ptr_scr                     ; $199C
        lda #$00                        ; $199E
        adc ptr_scr+1                   ; $19A0
        sta ptr_scr+1                   ; $19A2
        rts                             ; $19A4

;------------------------------------------------------------------------------
; Draw character A in colour at col,row; keeps A, X and Y.
;------------------------------------------------------------------------------
plot
        sta chr                         ; $19A5
        pha                             ; $19A7
        tya                             ; $19A8
        pha                             ; $19A9
        jsr put_char                    ; $19AA
        lda colour                      ; $19AD
        jsr put_colour                  ; $19AF
        pla                             ; $19B2
        tay                             ; $19B3
        pla                             ; $19B4
        rts                             ; $19B5

; Start of each screen line.  Rows 0 and 1 (the status lines) point into ROM at
; $E000, so anything drawn there simply disappears: free clipping.
row_table
        .word $E000,$E000,$1E20,$1E30,$1E40,$1E50,$1E60,$1E70
        .word $1E80,$1E90,$1EA0,$1EB0,$1EC0,$1ED0,$1EE0,$1EF0
        .word $1F00,$1F10,$1F20,$1F30,$1F40,$1F50,$1F60,$1F70
        .word $1F80,$1F90,$1FA0,$1FB0,$1FC0,$1FD0,$1FE0,$1FF0

;------------------------------------------------------------------------------
; RANDOM NUMBER: raster position rotated and XORed into the seed.
;------------------------------------------------------------------------------
random
        lda RASTER                      ; $19F6
        ror a                           ; $19F9
        eor seed                        ; $19FA
        sta seed                        ; $19FC
        rts                             ; $19FE

        .byte $00

;------------------------------------------------------------------------------
; Stored at $1A00-$1ABD, runs / is used at $0320-$03DD
;------------------------------------------------------------------------------
block_0320
        .logical $0320

; Ship, shifted right 0 pixels: 3 columns x 12 lines (last 4 lines are the flame).
ship_f0
        .byte $03,$01,$05,$01,$01,$CE,$FA,$C2,$02,$20,$08,$02
        .byte $00,$00,$40,$00,$00,$CC,$BC,$0C,$00,$20,$80,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Ship, shifted right 2 pixels: 3 columns x 12 lines (last 4 lines are the flame).
ship_f1
        .byte $00,$00,$01,$00,$00,$33,$3E,$30,$00,$04,$02,$00
        .byte $C0,$40,$50,$40,$40,$B3,$AF,$83,$80,$04,$20,$80
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Ship, shifted right 4 pixels: 3 columns x 12 lines (last 4 lines are the flame).
ship_f2
        .byte $00,$00,$00,$00,$00,$0C,$0F,$0C,$00,$02,$00,$00
        .byte $30,$10,$54,$10,$10,$EC,$AB,$20,$20,$02,$88,$20
        .byte $00,$00,$00,$00,$00,$C0,$C0,$C0,$00,$00,$00,$00

; Ship, shifted right 6 pixels: 3 columns x 12 lines (last 4 lines are the flame).
ship_f3
        .byte $00,$00,$00,$00,$00,$03,$03,$03,$00,$00,$00,$00
        .byte $0C,$04,$15,$04,$04,$3B,$EA,$08,$08,$80,$22,$08
        .byte $00,$00,$00,$00,$00,$30,$F0,$30,$00,$40,$00,$00

; Status lines in ROM characters (screen code + $80).
text_status
        .byte $3E,$3E,$3E,$3E,$3E,$3E,$A0,$88,$89,$A0,$B0,$B0,$B0,$B0,$B0,$B0  ; ship icons, " HI 000000"
        .byte $94,$B0,$B0,$8C,$B0,$B0,$A0,$93,$83,$A0,$B0,$B0,$B0,$B0,$B0,$B0  ; "T00L00 SC 000000"

; " PRESS ANY KEY"
text_press
        .byte $A0,$90,$92,$85,$93,$93,$A0,$81,$8E,$99,$A0,$8B,$85,$99
        .here

; Padding.  $1A00-$1ACB is reused for the alien and bomb records after start-up.
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Alien record template for each wave: position, address, direction, counter,
; animation, flags, character, colour, movement routine.
wave_templates
        .byte $00,$00,$00,$E0,$00,$00,$00,$A6,$14,$08
        .word ai_left                                   ; wave 1 darts
        .byte $00,$00,$00,$E0,$00,$00,$00,$A0,$18,$00
        .word ai_jitter                                 ; wave 2 butterflies
        .byte $00,$00,$00,$E0,$00,$00,$00,$A2,$1C,$00
        .word ai_swarm                                  ; wave 3 crawlers
        .byte $00,$00,$00,$E0,$00,$00,$00,$A4,$1E,$00
        .word ai_random                                 ; wave 4 birds
        .byte $00,$00,$00,$E0,$00,$00,$00,$A0,$26,$08
        .word ai_diagonal                               ; wave 5 blocks
        .byte $00,$00,$00,$E0,$06,$00,$00,$A0,$2A,$00
        .word ai_march                                  ; wave 6 squares
        .byte $00,$00,$00,$E0,$04,$04,$00,$A0,$2E,$00
        .word ai_spiral                                 ; wave 7 rings
        .byte $00,$00,$00,$E0,$00,$00,$00,$A6,$32,$08
        .word ai_hunt                                   ; wave 8 arches

; Aliens per wave.
wave_count
        .byte $0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C

; Starting columns.
start_cols
        .byte $0E,$0E,$0E,$0E,$0E,$0E,$0E,$0E,$0E,$0E,$0E,$0E  ; wave 1 darts
        .byte $03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E  ; wave 2 butterflies
        .byte $07,$05,$09,$03,$07,$0B,$05,$09,$07,$07,$05,$05  ; wave 3 crawlers
        .byte $03,$07,$0B,$0F,$02,$06,$0A,$0E,$01,$05,$09,$0D  ; wave 4 birds
        .byte $03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E  ; wave 5 blocks
        .byte $0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C,$0C  ; wave 6 squares
        .byte $03,$07,$0B,$0F,$02,$06,$0A,$0E,$01,$05,$09,$0D  ; wave 7 rings
        .byte $02,$0C,$04,$0A,$06,$08,$08,$06,$0A,$04,$0C,$02  ; wave 8 arches

; Entry delay in rows: an alien appears after this many 8-frame steps.
start_rows
        .byte $01,$03,$05,$07,$09,$0B,$0D,$0F,$11,$13,$15,$17  ; wave 1 darts
        .byte $01,$02,$01,$02,$01,$02,$01,$02,$01,$02,$01,$02  ; wave 2 butterflies
        .byte $09,$07,$07,$05,$05,$05,$03,$03,$01,$07,$01,$0D  ; wave 3 crawlers
        .byte $01,$01,$01,$01,$03,$03,$03,$03,$05,$05,$05,$05  ; wave 4 birds
        .byte $05,$01,$03,$03,$01,$05,$05,$01,$03,$03,$01,$05  ; wave 5 blocks
        .byte $01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C  ; wave 6 squares
        .byte $03,$07,$0B,$0F,$02,$06,$0A,$0E,$01,$05,$09,$0D  ; wave 7 rings
        .byte $02,$02,$04,$04,$06,$06,$08,$08,$0A,$0A,$0C,$0C  ; wave 8 arches

; Grace period per wave (drops by 1 for each active alien, each frame).
wave_grace
        .byte $B8,$10,$B4,$28,$01,$01,$78,$60

        .byte $00,$00,$00,$00

; CHARACTER SET, 64 characters.  Codes $80-$FF show the character ROM.
CHARSET
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $00 blank
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $01 1-9: ship, rewritten every frame
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $02
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $03
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $04
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $05
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $06
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $07
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $08
        .byte $00,$00,$00,$00,$00,$00,$00,$00           ; $09
        .byte $00,$00,$00,$00,$80,$80,$00,$40           ; $0A laser/bomb: lower half, x offset 0
        .byte $80,$80,$00,$40,$00,$00,$00,$00           ; $0B upper half, 0
        .byte $00,$00,$00,$00,$20,$20,$00,$10           ; $0C lower, 2
        .byte $20,$20,$00,$10,$00,$00,$00,$00           ; $0D upper, 2
        .byte $00,$00,$00,$00,$08,$08,$00,$04           ; $0E lower, 4 (also bombs)
        .byte $08,$08,$00,$04,$00,$00,$00,$00           ; $0F upper, 4 (also bombs)
        .byte $00,$00,$00,$00,$02,$02,$00,$01           ; $10 lower, 6
        .byte $02,$02,$00,$01,$00,$00,$00,$00           ; $11 upper, 6
        .byte $00,$42,$18,$24,$24,$18,$42,$00           ; $12 laser burst, small
        .byte $18,$66,$42,$81,$81,$42,$66,$18           ; $13 laser burst, large
        .byte $00,$04,$1C,$AA,$1C,$04,$00,$00           ; $14 dart frame 0 left
        .byte $01,$07,$1C,$A0,$1C,$07,$01,$00           ; $15 right
        .byte $00,$00,$01,$AA,$01,$00,$00,$00           ; $16 dart frame 1 left
        .byte $10,$70,$C0,$AA,$C0,$70,$10,$00           ; $17 right
        .byte $C1,$E1,$73,$7A,$7A,$73,$E1,$C1           ; $18 butterfly 0
        .byte $81,$C3,$E6,$76,$76,$E6,$C3,$81           ; $19 butterfly 1
        .byte $81,$C3,$67,$6E,$6E,$67,$C3,$81           ; $1A butterfly 2
        .byte $83,$87,$CE,$5E,$5E,$CE,$87,$83           ; $1B butterfly 3
        .byte $38,$AA,$AA,$38,$10,$28,$C6,$C6           ; $1C crawler 0
        .byte $10,$AA,$AA,$10,$10,$10,$38,$38           ; $1D crawler 1
        .byte $20,$30,$1C,$07,$01,$01,$00,$00           ; $1E bird frame 0 left
        .byte $04,$0C,$38,$E0,$80,$80,$00,$00           ; $1F right
        .byte $00,$00,$70,$1F,$01,$01,$00,$00           ; $20 bird frame 1 left
        .byte $00,$00,$0E,$F8,$80,$80,$00,$00           ; $21 right
        .byte $00,$00,$0C,$1F,$31,$60,$00,$00           ; $22 bird frame 2 left
        .byte $00,$00,$30,$F8,$8C,$06,$00,$00           ; $23 right
        .byte $00,$00,$00,$03,$0F,$19,$30,$60           ; $24 bird frame 3 left
        .byte $00,$00,$00,$C0,$F0,$98,$0C,$06           ; $25 right
        .byte $82,$82,$3C,$14,$3C,$14,$82,$82           ; $26 block 0
        .byte $00,$00,$14,$3C,$14,$3C,$00,$00           ; $27 block 1
        .byte $28,$28,$BE,$96,$BE,$96,$28,$28           ; $28 block 2
        .byte $00,$00,$14,$3C,$14,$3C,$00,$00           ; $29 block 3
        .byte $0F,$09,$09,$19,$1F,$00,$00,$00           ; $2A square 0
        .byte $00,$00,$00,$18,$1F,$11,$11,$1F           ; $2B square 1
        .byte $00,$00,$00,$F8,$98,$90,$90,$F0           ; $2C square 2
        .byte $F8,$88,$88,$F8,$18,$00,$00,$00           ; $2D square 3
        .byte $7E,$81,$81,$81,$81,$81,$81,$7E           ; $2E ring 0
        .byte $3C,$42,$81,$81,$81,$81,$42,$3C           ; $2F ring 1
        .byte $00,$18,$24,$42,$42,$24,$18,$00           ; $30 ring 2
        .byte $00,$00,$00,$18,$18,$00,$00,$00           ; $31 ring 3
        .byte $02,$08,$15,$3C,$50,$F0,$80,$80           ; $32 arch frame 0 left
        .byte $80,$20,$54,$3C,$05,$0F,$02,$02           ; $33 right
        .byte $02,$08,$15,$3C,$50,$F0,$80,$A0           ; $34 arch frame 1 left
        .byte $80,$20,$54,$3C,$05,$0F,$02,$02           ; $35 right
        .byte $0C,$16,$25,$50,$84,$79,$19,$06           ; $36 wide explosion 0 left
        .byte $04,$CA,$32,$22,$D4,$12,$F2,$0C           ; $37 right
        .byte $00,$06,$09,$15,$24,$3B,$00,$00           ; $38 wide explosion 1 left
        .byte $00,$D8,$24,$04,$B8,$20,$C0,$00           ; $39 right
        .byte $00,$6C,$57,$61,$2F,$32,$2E,$30           ; $3A narrow explosion 0
        .byte $70,$56,$DA,$94,$E6,$42,$5A,$3E           ; $3B narrow explosion 1
        .byte $48,$B6,$A5,$69,$65,$5E,$4A,$30           ; $3C narrow explosion 2
        .byte $00,$38,$28,$6C,$54,$68,$00,$00           ; $3D narrow explosion 3
        .byte $10,$10,$92,$92,$BA,$6C,$92,$00           ; $3E spare-ship icon
        .byte $55,$53,$29,$0D,$0A,$09,$09,$43           ; $3F unused: leftover text "US)",CR,LF,TAB,TAB,"C"

;------------------------------------------------------------------------------
; COLD START
;
; Hardware set-up, then the four low-RAM blocks are copied into place.  Once run,
; this code is overwritten: $1E00-$1FFF becomes the screen.
;------------------------------------------------------------------------------
init
        ldx #$FF                        ; $1E00
        txs                             ; $1E02
        cld                             ; $1E03
        jsr irqs_off                    ; $1E04
        ldx #$00                        ; $1E07
        stx V2_DDRA                     ; $1E09  keyboard rows are inputs
        dex                             ; $1E0C
        stx V2_DDRB                     ; $1E0D  keyboard columns are outputs
        lda #<irq                       ; $1E10
        sta IRQVEC                      ; $1E12
        lda #>irq                       ; $1E15
        sta IRQVEC+1                    ; $1E17
        lda #$40                        ; $1E1A  timer 1 free-running on both VIAs
        sta V1_ACR                      ; $1E1C
        sta V2_ACR                      ; $1E1F
        lda #$00                        ; $1E22
        sta V1_PCR                      ; $1E24
        sta V2_PCR                      ; $1E27
        sta hiscore-1                   ; $1E2A  high score = 0
        sta hiscore                     ; $1E2C
        sta hiscore+1                   ; $1E2E
        sta hiscore+2                   ; $1E30
        ldy #$BE                        ; $1E32
L_1E34
        lda block_0320-1,y              ; $1E34  ship images + text -> $0320
        sta ship_f0-1,y                 ; $1E37
        dey                             ; $1E3A
        bne L_1E34                      ; $1E3B
        ldy #$48                        ; $1E3D
L_1E3F
        lda block_0100-1,y              ; $1E3F  explosion images -> $0100
        sta boom_f0-1,y                 ; $1E42
        dey                             ; $1E45
        bne L_1E3F                      ; $1E46
        ldy #$00                        ; $1E48
L_1E4A
        lda block_0200,y                ; $1E4A  title / score code -> $0200
        sta update_high,y               ; $1E4D
        dey                             ; $1E50
        bne L_1E4A                      ; $1E51
        ldy #$80                        ; $1E53
L_1E55
        lda block_0080-1,y              ; $1E55  sound code -> $0080 (tail is spill-over)
        sta sound_tick-1,y              ; $1E58
        dey                             ; $1E5B
        bne L_1E55                      ; $1E5C
        jmp main                        ; $1E5E

;------------------------------------------------------------------------------
; Stored at $1E61-$1F60, runs / is used at $0200-$02FF
;------------------------------------------------------------------------------
block_0200
        .logical $0200

;------------------------------------------------------------------------------
; If score > high score, copy it (called at the start of the next game).
;------------------------------------------------------------------------------
update_high
        ldy #$03                        ; $0200
        ldx #$00                        ; $0202
L_0204
        lda hiscore,x                   ; $0204
        cmp score,x                     ; $0206
        beq L_020D                      ; $0208
        bcc L_0212                      ; $020A
        rts                             ; $020C
L_020D
        inx                             ; $020D
        dey                             ; $020E
        bne L_0204                      ; $020F
        rts                             ; $0211
L_0212
        ldy #$03                        ; $0212
        ldx #$02                        ; $0214
L_0216
        lda score,x                     ; $0216
        sta hiscore,x                   ; $0218
        dex                             ; $021A
        dey                             ; $021B
        bne L_0216                      ; $021C
        rts                             ; $021E

;------------------------------------------------------------------------------
; DRAW STATUS LINES and award the extra life.
;------------------------------------------------------------------------------
show_status
        ldy #$06                        ; $021F  six cells for spare ships, right-aligned
        lda lives                       ; $0221
        beq L_0233                      ; $0223
        tax                             ; $0225
L_0226
        lda #$3E                        ; $0226
        sta SCREEN-1,y                  ; $0228  ship icon
        dex                             ; $022B
        beq L_0233                      ; $022C  last one is overwritten: shows lives - 1
        dey                             ; $022E
        bne L_0226                      ; $022F
        beq L_023B                      ; $0231
L_0233
        lda #$00                        ; $0233
        sta SCREEN-1,y                  ; $0235
        dey                             ; $0238
        bne L_0233                      ; $0239
L_023B
        ldx #$03                        ; $023B  score, 3 BCD bytes, right to left
        ldy #$05                        ; $023D
        lda #<SCREEN+$1A                ; $023F
        sta ptr_txt                     ; $0241
        lda #>SCREEN+$1A                ; $0243
        sta ptr_txt+1                   ; $0245
L_0247
        lda score-1,x                   ; $0247
        jsr put_bcd                     ; $0249
        dex                             ; $024C
        bne L_0247                      ; $024D
        ldx #$03                        ; $024F  high score
        ldy #$05                        ; $0251
        lda #<SCREEN+$0A                ; $0253
        sta ptr_txt                     ; $0255
        lda #>SCREEN+$0A                ; $0257
        sta ptr_txt+1                   ; $0259
L_025B
        lda hiscore-1,x                 ; $025B
        jsr put_bcd                     ; $025D
        dex                             ; $0260
        bne L_025B                      ; $0261
        lda #<SCREEN+$11                ; $0263  clock
        sta ptr_txt                     ; $0265
        lda #>SCREEN+$11                ; $0267
        sta ptr_txt+1                   ; $0269
        lda clock                       ; $026B
        ldy #$01                        ; $026D
        jsr put_bcd                     ; $026F
        lda #<SCREEN+$14                ; $0272  level
        sta ptr_txt                     ; $0274
        lda #>SCREEN+$14                ; $0276
        sta ptr_txt+1                   ; $0278
        lda level                       ; $027A
        ldy #$01                        ; $027C
        jsr put_bcd                     ; $027E
        lda next_extra                  ; $0281
        cmp level                       ; $0283
        bcs L_0290                      ; $0285
        sed                             ; $0287
        clc                             ; $0288
        adc #$04                        ; $0289  next extra life 4 levels later
        sta next_extra                  ; $028B
        inc lives                       ; $028D  one more ship
        cld                             ; $028F
L_0290
        rts                             ; $0290

;------------------------------------------------------------------------------
; Print BCD byte A at (ptr_txt),Y and Y-1; Y moves left two places.
;------------------------------------------------------------------------------
put_bcd
        pha                             ; $0291
        and #$0F                        ; $0292
        clc                             ; $0294
        adc #$B0                        ; $0295  $B0 = ROM character "0"
        sta (ptr_txt),y                 ; $0297
        dey                             ; $0299
        pla                             ; $029A
        and #$F0                        ; $029B
        lsr a                           ; $029D
        lsr a                           ; $029E
        lsr a                           ; $029F
        lsr a                           ; $02A0
        clc                             ; $02A1
        adc #$B0                        ; $02A2
        sta (ptr_txt),y                 ; $02A4
        dey                             ; $02A6
        rts                             ; $02A7

;------------------------------------------------------------------------------
; Score += level number (BCD).
;------------------------------------------------------------------------------
add_score
        sed                             ; $02A8
        lda level                       ; $02A9
        clc                             ; $02AB
        adc score+2                     ; $02AC
        sta score+2                     ; $02AE
        lda #$00                        ; $02B0
        adc score+1                     ; $02B2
        sta score+1                     ; $02B4
        lda #$00                        ; $02B6
        adc score                       ; $02B8
        sta score                       ; $02BA
        cld                             ; $02BC
        rts                             ; $02BD

;------------------------------------------------------------------------------
; Level clock - 1 (BCD), stops at 0.
;------------------------------------------------------------------------------
tick_clock
        sed                             ; $02BE
        lda clock                       ; $02BF
        beq L_02C8                      ; $02C1
        sec                             ; $02C3
        sbc #$01                        ; $02C4
        sta clock                       ; $02C6
L_02C8
        cld                             ; $02C8
        rts                             ; $02C9

;------------------------------------------------------------------------------
; TITLE SCREEN: status lines plus PRESS ANY KEY; returns on key or joystick fire.
;------------------------------------------------------------------------------
title
        sei                             ; $02CA
        jsr clear_screen                ; $02CB
        jsr show_labels                 ; $02CE
        jsr show_status                 ; $02D1
        ldy #$0E                        ; $02D4
L_02D6
        lda text_press-1,y              ; $02D6
        sta SCREEN+$FF,y                ; $02D9
        dey                             ; $02DC
        bne L_02D6                      ; $02DD
L_02DF
        lda #$00                        ; $02DF  select all keyboard columns
        sta V2_PB                       ; $02E1
        lda V2_PA                       ; $02E4
        eor #$FF                        ; $02E7
        bne L_02F2                      ; $02E9
        lda V1_PA                       ; $02EB  joystick fire?
        and #$20                        ; $02EE
        bne L_02DF                      ; $02F0
L_02F2
        rts                             ; $02F2

show_labels
        ldy #$20                        ; $02F3  copy the two status-line templates
L_02F5
        lda text_status-1,y             ; $02F5
        sta SCREEN-1,y                  ; $02F8
        dey                             ; $02FB
        bne L_02F5                      ; $02FC
        rts                             ; $02FE

        .byte $EA
        .here

;------------------------------------------------------------------------------
; Stored at $1F61-$1FB6, runs / is used at $0080-$00D5
;------------------------------------------------------------------------------
block_0080
        .logical $0080

;------------------------------------------------------------------------------
; SOUND TICK.  Each voice has a countdown timer; while it runs the voice sounds.
;------------------------------------------------------------------------------
sound_tick
        lda VOLUME                      ; $0080  volume 15, keep auxiliary colour
        ora #$0F                        ; $0083
        sta VOLUME                      ; $0085
        jsr snd_thrust                  ; $0088
        jmp L_00A0                      ; $008B

snd_thrust
        lda snd_thr                     ; $008E  noise: thrust
        beq L_009C                      ; $0090
        dec snd_thr                     ; $0092
        rol NOISE                       ; $0094
        lda NOISE                       ; $0097
        ora #$80                        ; $009A
L_009C
        sta NOISE                       ; $009C
        rts                             ; $009F
L_00A0
        lda snd_fire                    ; $00A0  bass: laser fired
        beq L_00A8                      ; $00A2
        dec snd_fire                    ; $00A4
        lda #$90                        ; $00A6
L_00A8
        sta BASS                        ; $00A8
        lda snd_boom                    ; $00AB  soprano: alien exploding (random pitch)
        beq L_00B6                      ; $00AD
        dec snd_boom                    ; $00AF
        jsr random                      ; $00B1
        ora #$80                        ; $00B4
L_00B6
        sta SOPRANO                     ; $00B6
        lda snd_burst                   ; $00B9  alto: laser burst (sweeping pitch)
        beq L_00C5                      ; $00BB
        dec snd_burst                   ; $00BD
        lda ALTO                        ; $00BF
        ror a                           ; $00C2
        ora #$80                        ; $00C3
L_00C5
        sta ALTO                        ; $00C5
        lda snd_death                   ; $00C8  noise: ship exploding, overrides thrust
        beq snd_thrust                  ; $00CA
        dec snd_death                   ; $00CC
        jsr random                      ; $00CE
        ora #$80                        ; $00D1
        bne L_009C                      ; $00D3  always taken
        nop                             ; $00D5  padding
        .here

;------------------------------------------------------------------------------
; Stored at $1FB7-$1FFE, runs / is used at $0100-$0147
;------------------------------------------------------------------------------
block_0100
        .logical $0100

; Ship explosion, 3 columns x 12 lines, lives in the unused bottom of the stack page.
boom_f0
        .byte $00,$03,$28,$11,$B0,$C4,$20,$04,$08,$03,$00,$00
        .byte $B0,$08,$53,$08,$10,$08,$43,$12,$3C,$80,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

boom_f1
        .byte $00,$28,$21,$30,$04,$23,$20,$0C,$03,$00,$00,$00
        .byte $00,$0C,$20,$40,$20,$CC,$04,$D0,$04,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        .here

; Leftover byte.
        .byte $90
