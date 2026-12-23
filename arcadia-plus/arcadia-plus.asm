; ARCADIA PLUS - VIC-20 (unexpanded)
;
; Imagine Software's Arcadia (1982), restructured to make room for five more
; aliens.  Derived from the disassembly in ../disassembly/arcadia.asm.
;
; Build with:  python build.py            (see README.md)
; build.py defines DEBUG (0/1), START_LEVEL (1-13) and START_ROUND (1 up).

;------------------------------------------------------------------------------
; ZERO PAGE.  $0D-$7C is cleared at the start of every wave.
;------------------------------------------------------------------------------
w_bombs        = $0E                  ; random mask for dropping bombs, $FF = never
round          = $0C                  ; times all the levels have been played, from 0
bomb_step      = $0D                  ; pixels a bomb falls per frame
start_wave     = $00                  ; wave a new game starts on, 0-12
hiscore        = $01                  ; 3 BCD bytes, high first
next_extra     = $04                  ; level (BCD) to pass for the next extra ship
score          = $05                  ; 3 BCD bytes, high first
lives          = $08                  ; ships left, including the one in play
level          = $09                  ; BCD
wave           = $0A                  ; 0-12
clock          = $0B                  ; BCD, 99 down to 0
seed           = $0F                  ; random seed
bombs          = $10                  ; bombs in flight
ship_moved     = $11                  ; 0 = no need to redraw the ship
aliens_left    = $12                  ; alive or waiting
flags          = $13                  ; flags of the current alien
w_type         = $14                  ; type bits of the current wave
ptr_col        = $15                  ; colour RAM pointer (2)
cnt_c          = $17
temp           = $18
key_shoot      = $19                  ; fire pressed
orders         = $1A                  ; flag bits forced onto all aliens
key_dir        = $1B                  ; 0 none, 1 right, 2 left
key_up         = $1C                  ; thrust pressed
col            = $1F                  ; working column (or pixel x)
row            = $20                  ; working row (or pixel y)
ptr_scr        = $21                  ; screen pointer (2)
colour         = $23                  ; colour for put_cell
chr            = $24                  ; character for put_cell, 0 = erase
clock_div      = $25                  ; frames until the next clock tick
ptr_img        = $27                  ; image source (2)
cnt_a          = $29
cnt_b          = $2A
img_dest       = $2B
ship_x         = $2C                  ; pixels, 0-114
ship_y         = $2D                  ; pixels, 16-248
sh_x           = $30                  ; shots, pixel x: 0-1 lasers, 2-13 bombs (14)
sh_y           = $3E                  ; shots, pixel y, 0 = free bomb slot (14)
frame          = $4C
swarm_dir      = $4D                  ; shared direction of the crawlers
swarm_set      = $4E
grace          = $4F                  ; aliens harmless and invulnerable while > 0
dying          = $50                  ; ship explosion counter, 0 = alive
dead           = $51                  ; $FF once the explosion has played
snd_thr        = $52                  ; sound timers
snd_fire       = $53
snd_boom       = $54
snd_burst      = $55
snd_death      = $56
al_col         = $57                  ; ALIENS: 5 bytes each, as arrays of 12
al_row         = $63                  ;   row, or entry delay while waiting
al_flags       = $6F                  ;   0 = slot empty
laser_state    = $7B                  ; 0 free, 1-$1B flying, $1C+ burst (2)
al_dir         = $D6                  ;   direction 0-7
al_cnt         = $E2                  ;   step / explosion counter

; al_flags
ACTIVE         = $80
EXPLODING      = $40
WAITING        = $20
RETREAT        = $10                  ; ship lost: leave upwards
DIVE           = $08                  ; time up: leave downwards
                                      ; bits 0-1: colour (cyan purple green blue)
; w_type
FRAMES1        = 0                    ; bits 0-1: animation frame mask
FRAMES2        = 1
FRAMES4        = 3
WIDE           = $04                  ; two characters wide
TALL           = $08                  ; two characters tall
SLOW           = $20                  ; moves every 16th frame instead of every 8th
MULTI          = $10                  ; multicolour

;------------------------------------------------------------------------------
; HARDWARE AND FIXED ADDRESSES
;------------------------------------------------------------------------------
IRQVEC         = $0314
VIC            = $9000
RASTER         = $9004
BASS           = $900A
ALTO           = $900B
SOPRANO        = $900C
NOISE          = $900D
VOLUME         = $900E
SCRCOL         = $900F
V1_PA          = $9111
V1_ACR         = $911B
V1_PCR         = $911C
V1_IER         = $911E
V2_PB          = $9120
V2_PA          = $9121
V2_DDRB        = $9122
V2_DDRA        = $9123
V2_T1L         = $9124
V2_T1H         = $9125
V2_T2L         = $9128
V2_T2H         = $9129
V2_ACR         = $912B
V2_PCR         = $912C
V2_IFR         = $912D
V2_IER         = $912E
SCREEN         = $1E00
COLRAM         = $9600

NWAVES         = 13
CLOCK_FRAMES   = 12                   ; frames per clock unit (99 units a level)

; character codes
C_SHIP         = $01                  ; 1-9, rewritten every frame
C_SHOT         = $0A                  ; 8 laser / bomb positions
C_BURST        = $12                  ; 2
C_ALIEN        = $14                  ; 8, copied in for each wave
C_BOOMW        = $1C                  ; 4 wide explosion, then 4 narrow
C_BOOMN        = $20
C_LIFE         = $24
C_BOMB         = $25                  ; 2, bomb heights between those of C_SHOT

        * = $1000

start
        jmp init

;------------------------------------------------------------------------------
; MAIN PROGRAM
;------------------------------------------------------------------------------
main
        jsr init_vic
title_loop
        jsr title                       ; wait for a key
        jsr update_high
        ldx #$09                        ; extra-life mark, score, lives, level, wave,
                                        ; clock, round
M01      lda vars_init-1,x
        sta next_extra-1,x
        dex
        bne M01
        .if DEBUG
        jsr set_level
        .endif

new_level
        jsr irqs_off
        lda #$99
        sta clock

new_wave                                ; same wave again: clock keeps running
        ldy #$70
        lda #$00
M02      sta $0C,y
        dey
        bne M02
        jsr clear_screen
        lda #56
        sta ship_x
        lda #16                         ; drops in from the top
        sta ship_y
        jsr show_labels
        jsr show_status
        lda RASTER
        sta seed
        jsr init_wave
        jsr init_vic
        jsr irqs_on

main_loop
        inc seed
        jsr read_controls
        lda dead
        bne ship_lost
        .if DEBUG
        lda #$7F                        ; F7: skip to the next level
        sta V2_PB
        bit V2_PA
        bmi L01
        lda #$00
        sta clock
L01
        .endif
        lda clock
        beq time_up
        lda aliens_left
        beq L02
        jsr show_status
        jmp main_loop
L02      sei
        jmp new_wave

time_up
        lda #DIVE
        sta orders
        jsr all_gone
        bne main_loop
        ldx wave
        inx
        cpx #NWAVES
        bcc L03
        ldx #$00                        ; all levels done: next round
        inc round
L03      stx wave
        sed
        lda level
        clc
        adc #$01
        sta level
        cld
L04      jmp new_level

ship_lost
        lda #RETREAT
        sta orders
        jsr all_gone
        bne main_loop
        sta VOLUME                      ; A = 0
        dec lives
        bne L04
        jmp title_loop

all_gone                                ; Z set when no aliens or bombs remain
        lda aliens_left
        ora bombs
        rts

vars_init
        .byte $04,$00,$00,$00,$06,$01,$00,$00,START_ROUND-1

irqs_off
        lda #$7F
        sta V1_IER
        sta V2_IER
        rts

irqs_on
        lda #$00
        sta V2_T2L
        sta V2_T1L
        lda #$3F
        sta V2_T1H
        sta V2_T2H
        lda #$E0                        ; T1 = game, T2 = sound
        sta V2_IER
        cli
        rts

;------------------------------------------------------------------------------
; IRQ HANDLER
;------------------------------------------------------------------------------
irq
        cld
        lda V2_IFR
        and #$40
        beq L05
        jsr game_frame
        jmp L06
L05      inc seed
        jsr sound_tick
        lda #$3F
        sta V2_T2H
L06      pla
        tay
        pla
        tax
        pla
        rti

;------------------------------------------------------------------------------
; GAME FRAME: ship, lasers, aliens, bombs, fire, clock
;------------------------------------------------------------------------------
game_frame
        lda dying
        beq L07
        jsr dying_step
L07      inc frame
        jsr move_ship
        jsr move_lasers
        lda ship_y
        cmp #$80                        ; wait until the ship has dropped in
        bcc L08
        jsr move_aliens
        jsr move_bombs
L08      lda key_shoot
        beq L09
        jsr fire_laser
L09      lda #$00                        ; consume the controls
        sta key_shoot
        sta key_dir
        sta key_up
        inc clock_div
        lda clock_div
        cmp #CLOCK_FRAMES
        bcc L10
        lda #$00
        sta clock_div
        jsr tick_clock
L10     lda V2_T1L                      ; acknowledge
        rts

dying_step
        inc dying
        lda #$80
        sta snd_death
        lda dying
        cmp #$20
        bcc L11
        lda #$FF
        sta dead
        lda #$01
        sta dying
        lda #$19                        ; white flash, about 50 ms
        sta SCRCOL
        ldx #$20
        ldy #$00
M03      nop
        dey
        bne M03
        dex
        bne M03
        lda #$0A
        sta SCRCOL
L11     lda ship_x
        and #$F8
        sta ship_x
        lda #$00
        sta key_up
        rts

;------------------------------------------------------------------------------
; SHIP: a 3x3 block of characters rewritten every frame
;------------------------------------------------------------------------------
move_ship
        lda dying
        bne L12
        lda ship_y
        cmp #$F8                        ; on the floor?
        beq L12
        lda #$FF
        bne L13
L12     lda #$00
L13     ora key_dir
        ora key_up
        sta ship_moved
        beq draw_ship
        lda ship_x
        pha
        lda ship_y
        pha
        ldx key_dir
        beq L15
        lda ship_x
        dex
        bne L14
        clc                             ; right, limit 114
        adc #$02
        cmp #$73
        bcc L16
        bcs L15
L14     sec                             ; left, limit 0
        sbc #$02
        bmi L15
L16     sta ship_x
L15     lda key_up
        beq L17
        lda #$08
        sta snd_thr
        lda ship_y
        sec                             ; thrust: up 2, ceiling 128
        sbc #$02
        cmp #$80
        bcs L18
L17     lda ship_y
        clc                             ; gravity: down 1, floor 248
        adc #$01
        cmp #$F9
        bcs L19
L18     sta ship_y
L19     ldy #72                         ; blank the ship characters
        lda #$00
M04      sta CHARSET+7,y
        dey
        bne M04
        pla
        tay
        pla
        jsr xy_to_cell
        lda #$00                        ; erase at the old position
        ldy #$03
        jsr ship_cells
draw_ship
        lda ship_x
        ldy ship_y
        jsr xy_to_cell
        ldx #$0E                        ; multicolour blue, yellow with thrust
        lda key_up
        beq L20
        inx
L20     stx colour
        ldy #$03
        lda dying
        beq L21
        dey                             ; explosion is 2 columns wide
L21     lda #C_SHIP
        jsr ship_cells
        lda ship_moved
        ora dying
        bne build_ship
        rts

ship_cells                              ; Y columns of 3 cells, first character A
        sta chr
        sty cnt_a
M05      ldx #$03
M06      jsr cell_addr
        ldy #$00
        jsr put_cell
        inc row
        dex
        bne M06
        lda row
        sec
        sbc #$03
        sta row
        inc col
        dec cnt_a
        bne M05
        rts

build_ship
        ldx #>boom_f0
        lda dying
        beq L22
        and #$10                        ; two explosion images, 16 frames each
        beq L23
        lda #<boom_f1
        bne L23
L22     ldx #>ship_f0
        lda ship_x                      ; four images, 2 pixels apart
        and #$06
        lsr a
        tay
        lda ship_lo,y
L23     sta ptr_img
        stx ptr_img+1
        lda ship_y
        and #$07
        sta img_dest
        lda #$03
        sta cnt_b
M07      ldx img_dest
        ldy #$00
        lda #$08                        ; 8 lines, 12 with the flame
        sta cnt_a
        lda key_up
        beq M08
        lda #$0C
        sta cnt_a
M08      lda (ptr_img),y
        sta CHARSET+8,x
        inx
        iny
        cpy cnt_a
        bne M08
        lda ptr_img
        clc
        adc #$0C
        sta ptr_img
        lda img_dest
        adc #$18
        sta img_dest
        dec cnt_b
        bne M07
        rts

ship_lo .byte <ship_f0,<ship_f1,<ship_f2,<ship_f3

;------------------------------------------------------------------------------
; SHOTS.  Lasers and bombs share one table and most of the drawing; X = slot.
;------------------------------------------------------------------------------
fire_laser
        lda ship_y
        cmp #$80
        bcc L26
        ldx #$00                        ; left wing tip, then right
        lda laser_state
        beq L25
        inx
        lda laser_state+1
        bne L26
        lda #$0C
L25     clc
        adc ship_x
        sta sh_x,x
        lda ship_y
        sta sh_y,x
        inc laser_state,x
        lda #$10
        sta snd_fire
L26     rts

move_lasers
        ldx #$01
M09      lda laser_state,x
        beq L30
        jsr erase_shot
        lda laser_state,x
        inc laser_state,x
        cmp #$1C
        bcs L27
        lda sh_y,x                      ; flying: up 4 (carry is clear)
        sbc #$03
        sta sh_y,x
        lda #$0B
        jsr draw_shot
        jmp L30
L27     bne L28
        ldy #$08
        sty snd_burst
L28     cmp #$21
        bcc L29
        lda #$00
        sta laser_state,x
        beq L30
L29     lsr a                           ; burst, two sizes
        lda #C_BURST
        adc #$00
        sta chr
        lda #$01
        sta colour
        jsr put_shot
L30     dex
        bpl M09
        rts

move_bombs
        ldx #$0D
M10     lda sh_y,x
        beq L32
        jsr erase_shot
        lda sh_x,x
        sta col
        lda sh_y,x
        clc
        adc bomb_step
        bcs L31                         ; off the bottom
        sta sh_y,x
        sta row
        jsr hit_ship
        bcs L31
        lda #$0D
        sta colour
        lda sh_y,x                      ; four heights within a cell
        lsr a
        and #$03
        tay
        lda bomb_chr,y
        sta chr
        jsr put_shot
        jmp L32
L31     lda #$00
        sta sh_y,x
        dec bombs
L32     dex
        cpx #$01
        bne M10
        rts

bomb_chr                                ; bomb 0, 2, 4, 6 pixels down (always at x offset 4)
        .byte C_SHOT+5,C_BOMB,C_SHOT+4,C_BOMB+1

draw_shot                               ; A = colour
        sta colour
        lda sh_y,x
        and #$04
        eor #$04
        lsr a
        lsr a
        sta chr                         ; 0 lower half, 1 upper half
        lda sh_x,x
        and #$06
        ora chr
        adc #C_SHOT                     ; carry is clear after the shifts
        sta chr
        bne put_shot
erase_shot
        lda #$00
        sta chr
put_shot
        lda sh_x,x
        ldy sh_y,x
        jsr xy_to_cell
        jsr cell_addr
        ldy #$00
        jmp put_cell

drop_bomb                               ; a chance of 1 in w_bombs+1 per call
        lda w_bombs
        bmi L33                         ; $FF = never
        lda flags
        and #RETREAT+DIVE
        bne L33
        ldy bombs
        cpy #12
        bcs L33
        lda row
        cmp #$02
        bcc L33
        jsr random
        and w_bombs
        bne L33
        ldy #$0E
M11     dey
        lda sh_y,y
        bne M11
        lda w_type
        and #TALL                       ; = 8: tall aliens drop from the lower half
        sta temp
        lda row
        asl a
        asl a
        asl a
        adc temp
        bcs L33                         ; that half is off the screen
        sta sh_y,y
        lda col
        asl a
        asl a
        asl a
        ora #$04
        sta sh_x,y
        inc bombs
L33     rts

;------------------------------------------------------------------------------
; CELLS
;------------------------------------------------------------------------------
xy_to_cell                              ; pixel A,Y -> col,row
        lsr a
        lsr a
        lsr a
        sta col
        tya
        lsr a
        lsr a
        lsr a
        sta row
        rts

cell_addr                               ; ptr_scr, ptr_col = address of col,row
        lda row
        and #$1F
        tay
        asl a
        asl a
        asl a
        asl a
        sta ptr_scr
        lda #>SCREEN
        adc #$00
        cpy #$02
        bcs L34
        lda #$E0                        ; status lines: point at ROM = clipped
L34     sta ptr_scr+1
        clc
        adc #>(COLRAM-SCREEN)
        sta ptr_col+1
        lda col
        and #$0F
        ora ptr_scr
        sta ptr_scr
        sta ptr_col
        rts

put_cell                                ; chr at (ptr),y; chr + 1 unless erasing
        lda chr
        sta (ptr_scr),y
        beq L35
        inc chr
        lda colour
        sta (ptr_col),y
L35     rts

;------------------------------------------------------------------------------
; Is pixel (col,row) inside the ship?  Carry set if so, and the ship starts to
; explode unless the aliens are still in their grace period.
;------------------------------------------------------------------------------
hit_ship
        lda col
        cmp ship_x
        bcc L37
        lda ship_x
        clc
        adc #$0E
        cmp col
        bcc L37
        lda row
        cmp ship_y
        bcc L37
        lda ship_y
        clc
        adc #$07
        cmp row
        bcc L37
        lda dying
        ora grace
        bne L36
        inc dying
L36     sec
L37     rts

;------------------------------------------------------------------------------
; ALIENS
;------------------------------------------------------------------------------
move_aliens
        ldx #$00
        stx swarm_set
        ldx #$0B
al_loop
        lda al_flags,x
        bne L38
        jmp al_next
L38     ora orders
        sta flags
        lda grace
        beq L39
        dec grace
        bne L40
L39     lda flags
        and #WAITING
        bne L40
        ldy #$01
        jsr laser_hits
        dey
        jsr laser_hits
        jsr alien_hits_ship
L40     lda al_col,x
        sta col
        lda al_row,x
        sta row
        lda flags
        and #WAITING
        tay
        lda frame
        and #$07                        ; move every 8th frame
        beq L41
        tya
        beq al_draw
al_wait jmp al_save
L41     tya
        beq L42
        dec row                         ; waiting: row counts down
        bne al_wait
        eor flags
        sta flags
L42     lda #$00
        sta chr
        jsr put_alien                   ; erase
        lda grace
        beq L43
        lda #$04                        ; grace period: straight down
        jsr step_dir
        jmp al_draw
L43     bit flags
        bvc L44
        dec al_cnt,x                    ; exploding
        bne al_draw
        beq al_kill
L44     lda flags
        and #RETREAT
        beq L45
        dec row                         ; up 2
        lda #$00
        beq L46
L45     lda flags
        and #DIVE
        beq L47
        inc row                         ; down 2
        lda #$04
L46     jsr step_dir
        lda row
        cmp #$03
        bcs L47
al_kill
        lda #$00
        sta al_flags,x
        dec aliens_left
        jmp al_next
L47     lda frame                       ; slow aliens miss every other move
        and #$08
        beq L114
        lda w_type
        and #SLOW
        bne al_draw
L114    jsr drop_bomb
ai_call jsr ai_left                     ; operand set by init_wave

al_draw
        lda frame
        lsr a
        lsr a
        lsr a
        sta temp
        lda w_type
        bit flags
        bvc L48
        ora #$01                        ; explosions have at least 2 frames...
        tay
        and #TALL
        beq L110
        ldy #$01                        ; ...and exactly 2 if tall
L110    tya
L48
        and #$03
        sta cnt_c
        txa
        clc
        adc temp
        and cnt_c
        sta chr                         ; animation frame
        lda w_type
        and #WIDE
        beq L49
        asl chr
L49     lda w_type
        and #TALL
        beq L50
        asl chr
L50     bit flags
        bvs L52
        lda w_type                      ; colour 3-6, + 8 if multicolour
        and #MULTI
        lsr a
        sta colour
        lda flags
        and #$03
        clc
        adc #$03
        ora colour
        ldy #C_ALIEN
        bne L54
L52     ldy #C_BOOMN
        lda w_type
        and #WIDE
        beq L53
        ldy #C_BOOMW
L53     lda #$01
L54     sta colour
        tya
        clc
        adc chr
        sta chr
        jsr put_alien
al_save
        lda col
        sta al_col,x
        lda row
        sta al_row,x
        lda flags
        sta al_flags,x
al_next
        dex
        bmi L55
        jmp al_loop
L55     rts

put_alien                               ; 1x1, 2x1, 1x2 or 2x2 cells
        jsr cell_addr
        ldy #$00
        lda w_type
        and #TALL
        beq L56
        jsr L56
        ldy #$10
L56     jsr put_cell
        lda w_type
        and #WIDE
        beq L57
        iny
        jmp put_cell
L57     rts

laser_hits                              ; laser Y against alien X, by cell
        lda laser_state,y
        beq L57
        cmp #$1C
        bcs L57
        lda sh_x,y
        lsr a
        lsr a
        lsr a
        sec
        sbc al_col,x
        beq L58
        cmp #$01
        bne L57
        lda w_type
        and #WIDE
        beq L57
L58     lda sh_y,y
        lsr a
        lsr a
        lsr a
        sec
        sbc al_row,x
        beq L59
        cmp #$01
        bne L57
        lda w_type
        and #TALL
        beq L57
L59     lda #$1C
        sta laser_state,y
alien_hit
        bit flags
        bvs L57
        lda #$30
        sta snd_boom
        lda #$08
        sta al_cnt,x
        lda flags
        ora #EXPLODING
        sta flags
        jmp add_score

alien_hits_ship                         ; two points, 8 pixels apart
        lda w_type
        and #TALL
        beq L60
        lda al_row,x                    ; tall: use the lower half
        cmp #$1F
        bcs L61
        adc #$01
        bne L61
L60     lda al_row,x
L61     asl a
        asl a
        asl a
        sta row
        lda al_col,x
        asl a
        asl a
        asl a
        sta col
        jsr hit_ship
        bcs alien_hit
        lda col
        adc #$08
        sta col
        jsr hit_ship
        bcs alien_hit
        rts

;------------------------------------------------------------------------------
; SET UP THE WAVE
;------------------------------------------------------------------------------
init_wave
        ldx wave
        lda wv_grace,x
        sta grace
        lda wv_type,x
        sta w_type
        ldy #$02                        ; bombs fall 2 pixels a frame...
        lda round
        cmp #$03
        bcc L111
        ldy #$04                        ; ...and 4 from round 4
L111    sty bomb_step
        tay
        lda wv_bombs,x                  ; twice as many bombs each round:
L112    dey
        bmi L113
        cmp #$20                        ; none ($FF), 1 in 128, 64, 32
        bcc L113
        lsr a
        bpl L112
L113    sta w_bombs
        lda wv_ailo,x
        sta ai_call+1
        lda wv_aihi,x
        sta ai_call+2
        ldy #$03                        ; image address = $1800 + 8 * wv_image
        sty ptr_img+1
        lda wv_image,x
M12     asl a
        rol ptr_img+1
        dey
        bne M12
        sta ptr_img
        ldy #$3F
M13     lda (ptr_img),y
        sta CHARSET+8*C_ALIEN,y
        dey
        bpl M13
        ldy wv_start,x
        lda wv_count,x                  ; aliens in this wave, 1-12
        sta aliens_left
        tax
        dex
M14     lda starts,y
        lsr a
        lsr a
        lsr a
        lsr a
        sta al_col,x
        lda starts,y
        and #$0F
        sta al_row,x
        lda wave
        cmp #WAVE_DART
        bne L62
        asl al_row,x                    ; darts arrive at half the rate
L62     lda #$00
        sta al_cnt,x
        lda #$02
        sta al_dir,x
        jsr random
        and #$03
        ora #ACTIVE+WAITING
        sta al_flags,x
        iny
        dex
        bpl M14
        rts

;------------------------------------------------------------------------------
; MOVEMENT.  Each routine moves (col,row) of alien X by one step.
; Directions: 0 up, then clockwise in 45-degree steps.  New aliens start with
; al_dir = 2 and al_cnt = 0.
;------------------------------------------------------------------------------
ai_left                                 ; DARTS: left 1-2, sometimes down
        dec col
        jsr random
        and #$01
        beq maybe_down
        dec col
        jmp maybe_down

ai_jitter                               ; BUTTERFLIES: random left/right
        jsr random
        and #$01
        beq L63
        inc col
        bne L64
L63     dec col
L64     jsr maybe_down
        jmp maybe_down

ai_swarm                                ; CRAWLERS: one direction for all, and sink
        lda swarm_set
        bne L65
        inc swarm_set
        jsr random
        and #$07
        sta swarm_dir
L65     inc row
        lda swarm_dir
        jmp step_dir

ai_random                               ; BIRDS: any direction
        jsr random
        and #$07
        jsr step_dir
maybe_down                              ; 1 chance in 4
        jsr random
        and #$03
        bne wrap_cell
        inc row
        bne wrap_cell

ai_diagonal                             ; BLOCKS: down-right / down-left
        txa
        lsr a
        lda #$05
        bcs step_dir
        lda #$03
step_dir                                ; one step in direction A
        tay
        lda col
        clc
        adc dir_dx,y
        sta col
        lda row
        clc
        adc dir_dy,y
        sta row
wrap_cell
        lda col
        and #$0F
        sta col
        lda row
        and #$1F
        sta row
        rts

ai_march                                ; SQUARES: sideways, 3 down at each edge
        lda al_cnt,x
        beq L66
        dec al_cnt,x
        inc row
        bne wrap_cell
L66     lda al_dir,x
        cmp #$02
        bne L68
        lda col                         ; 2 = left
        beq L67
        dec col
        bpl wrap_cell
L67     lda #$06
        bne L69
L68     lda col                         ; 6 = right
        cmp #$0F
        beq L70
        inc col
        bne wrap_cell
L70     lda #$02
L69     sta al_dir,x
        lda #$03
        sta al_cnt,x
        bne wrap_cell

ai_spiral                               ; RINGS: 0-7 steps, then turn right
        lda al_cnt,x
        bne L71
        lda al_dir,x
        clc
        adc #$02
        and #$07
        sta al_dir,x
        jsr random                      ; as in the original, the step on which a
        and #$07                        ; ring turns goes in a random direction
        sta al_cnt,x
        jmp step_dir
L71     dec al_cnt,x
ai_go   lda al_dir,x
        jmp step_dir

ai_hunt                                 ; ARCHES: wander until above the ship, dive
        lda al_cnt,x
        bne L75
        lda ship_x
        lsr a
        lsr a
        lsr a
        sec
        sbc col
        beq L74
        cmp #$FF
        beq L74
        jsr random
        and #$01
        beq L73
        inc col
        bne wrap_cell
L73     dec col
        jmp wrap_cell
L74     jsr random
        and #$0F
        sta al_cnt,x
        beq L107
L75     dec al_cnt,x
L107    inc row
        jmp wrap_cell

ai_pin                                  ; PINS: steep zigzag, 2 down per 1 across
        lda orders
        bne ai_go                       ; (would never leave while retreating)
        inc row
ai_lander                               ; LANDERS: zigzag, 1 down per 1 across
        dec al_cnt,x
        bmi zig_turn
        bpl zig_edge
ai_capsule                              ; CAPSULES: diagonal, bounce at the sides
        lda al_dir,x
        lsr a
        bcs zig_edge
        txa                             ; first move: half go each way
        lsr a
        lda #$03
        bcc L76
        lda #$05
L76     sta al_dir,x
zig_edge
        jsr at_edge
        bcc ai_go
zig_turn
        lda al_dir,x                    ; 3 <-> 5 (and 2 -> 5 on the first move)
        eor #$06
        ora #$01
        sta al_dir,x
        lda #ZIG_LEN-1
        sta al_cnt,x
        bne ai_go
ZIG_LEN = 5

ai_circle                               ; CIRCLES: down, sideways, down...
        jsr at_edge
        bcs L77
        dec al_cnt,x
        bpl ai_go
L77     lda al_dir,x
        cmp #$04
        beq L78
        lda #$04
        sta al_dir,x
        bne L80
L78     jsr random
        and #$04
        ora #$02                        ; 2 or 6
        sta al_dir,x
        jsr at_edge
        bcs L78
L80     jsr random
        and #$07
        sta al_cnt,x
        jmp ai_go

ai_squid                                ; SQUID: short random moves on the axes
        lda al_dir,x
        ora row
        and #$1E
        beq L81                         ; going up and near the top: turn
        jsr at_edge
        bcs L81
        dec al_cnt,x
        bpl L108
L81     jsr random
        and #$07
        tay
        lda squid_dirs,y
        sta al_dir,x
        jsr at_edge
        bcs L81
        jsr random
        and #$03
        sta al_cnt,x
L108    jmp ai_go

at_edge                                 ; carry set if al_dir leads off the side
        ldy al_dir,x
        cpy #$04
        beq L83
        lda col
        bcs L82
        lda w_type                      ; heading right: last column depends on width
        and #WIDE
        lsr a
        lsr a
        adc col
        cmp #$0F
        rts
L82     bne L83                         ; heading left
        rts                             ; (carry still set)
L83     clc
        rts

squid_dirs
        .byte 0,2,4,6,2,4,6,4
dir_dx  .byte 0,1,1,1,0,$FF,$FF,$FF
dir_dy  .byte $FF,$FF,0,1,1,1,0,$FF

;------------------------------------------------------------------------------
; WAVES.  build.py makes the tables wv_type, wv_bombs, wv_count, wv_grace, wv_start,
; wv_image, wv_ailo and wv_aihi, one entry per level, in the order of sprites.json.
; Size, frames, bombs and number of aliens also come from there; the rest is here:
;   GRACE_  how long the aliens are harmless at first (drops by 1 per alien per frame)
;   SPEED_  0 = normal, SLOW = half speed
;   START_  list of start positions     AI_  movement routine
;------------------------------------------------------------------------------
GRACE_DART     = $B8
START_DART     = st_dart-starts
AI_DART        = ai_left
SPEED_DART     = 0
GRACE_BUTTERFLY= $10
START_BUTTERFLY= st_line-starts
AI_BUTTERFLY   = ai_jitter
SPEED_BUTTERFLY = 0
GRACE_CRAWLER  = $B4
START_CRAWLER  = st_crawl-starts
AI_CRAWLER     = ai_swarm
SPEED_CRAWLER  = 0
GRACE_BIRD     = $28
START_BIRD     = st_bird-starts
AI_BIRD        = ai_random
SPEED_BIRD     = 0
GRACE_BLOCK    = $01
START_BLOCK    = st_block-starts
AI_BLOCK       = ai_diagonal
SPEED_BLOCK    = 0
GRACE_SQUARE   = $01
START_SQUARE   = st_square-starts
AI_SQUARE      = ai_march
SPEED_SQUARE   = 0
GRACE_RING     = $78
START_RING     = st_ring-starts
AI_RING        = ai_spiral
SPEED_RING     = 0
GRACE_ARCH     = $60
START_ARCH     = st_arch-starts
AI_ARCH        = ai_hunt
SPEED_ARCH     = 0
GRACE_PIN      = $01
START_PIN      = st_ring-starts
AI_PIN         = ai_pin
SPEED_PIN      = 0
GRACE_LANDER   = $01
START_LANDER   = st_arch-starts
AI_LANDER      = ai_lander
SPEED_LANDER   = 0
GRACE_CAPSULE  = $01
START_CAPSULE  = st_arch-starts
AI_CAPSULE     = ai_capsule
SPEED_CAPSULE  = SLOW
GRACE_CIRCLE   = $01
START_CIRCLE   = st_arch-starts
AI_CIRCLE      = ai_circle
SPEED_CIRCLE   = 0
GRACE_SQUID    = $01
START_SQUID    = st_crawl-starts
AI_SQUID       = ai_squid
SPEED_SQUID    = 0

        .include "wave_tables"

; Start positions: high digit = column, low digit = entry delay (1-15 steps).
starts
st_dart   .byte $E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC
st_line   .byte $31,$42,$51,$62,$71,$82,$91,$A2,$B1,$C2,$D1,$E2
st_crawl  .byte $79,$57,$97,$35,$75,$B5,$53,$93,$71,$77,$51,$5D
st_bird   .byte $31,$71,$B1,$F1,$23,$63,$A3,$E3,$15,$55,$95,$D5
st_block  .byte $35,$41,$53,$63,$71,$85,$95,$A1,$B3,$C3,$D1,$E5
st_square .byte $C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$CB,$CC
st_ring   .byte $33,$77,$BB,$FF,$22,$66,$AA,$EE,$11,$55,$99,$DD
st_arch   .byte $22,$C2,$44,$A4,$66,$86,$88,$68,$AA,$4A,$CC,$2C

;------------------------------------------------------------------------------
; CONTROLS
;------------------------------------------------------------------------------
read_controls
        lda dying
        bne L89
        ldx #tab_left-keytab+7
        jsr scan_keys
        bcs L84
        lda V1_PA
        and #$10
        bne L85
L84     lda #$02
        bne L87
L85     ldx #tab_right-keytab+7
        jsr scan_keys
        bcs L86
        ldx #$00                        ; joystick right shares a keyboard line
        stx V2_DDRB
        lda V2_PB
        dex
        stx V2_DDRB
        and #$80
        bne L88
L86     lda #$01
L87     sta key_dir
L88     ldx #tab_fire-keytab+7
        jsr scan_keys
        bcs L90
        lda V1_PA
        and #$20
        bne L91
L90     lda #$FF
        sta key_shoot
L91     ldx #tab_thrust-keytab+7
        jsr scan_keys
        bcs L92
        lda V1_PA
        and #$04
        bne L89
L92     lda #$FF
        sta key_up
L89     rts

scan_keys                               ; carry set if a key of the 8-byte mask is down
        lda #$FE                        ; column 0 first
M15     sta V2_PB
        sec
        rol a
        tay
        lda V2_PA
        eor #$FF
        and keytab,x
        bne L93
        dex
        tya
        bcs M15
        rts
L93     sec
        rts

keytab                                  ; row masks for columns 7 to 0
tab_thrust .byte $00,$01,$7E,$80,$01,$7E,$01,$00
tab_fire   .byte $00,$7E,$80,$00,$80,$01,$7F,$01
tab_right  .byte $00,$00,$00,$7F,$00,$00,$00,$00
tab_left   .byte $00,$00,$01,$00,$7E,$00,$00,$00

;------------------------------------------------------------------------------
; MISCELLANEOUS
;------------------------------------------------------------------------------
clear_screen
        ldx #$00
M16     lda #$01
        sta COLRAM,x
        sta COLRAM+$100,x
        lda #$00
        sta SCREEN,x
        sta SCREEN+$100,x
        dex
        bne M16
        rts

random
        lda RASTER
        ror a
        eor seed
        sta seed
        rts

init_vic
        ldx #$10
M17     lda vic_init-1,x
        sta VIC-1,x
        dex
        bne M17
        rts
vic_init
        .byte $14,$16,$90,$C0,$00,$FF,$00,$00
        .byte $FF,$FF,$00,$00,$00,$00,$80,$0A

        .if DEBUG
set_level                               ; wave and level from start_wave
        lda start_wave
        sta wave
        clc
        adc #$01
        cmp #$0A
        bcc L94
        adc #$05                        ; to BCD
L94     sta level
        rts
        .endif

add_score                               ; score += level
        sed
        lda level
        clc
        adc score+2
        sta score+2
        lda #$00
        adc score+1
        sta score+1
        lda #$00
        adc score
        sta score
        cld
        rts

tick_clock
        lda clock
        beq L100
        sed
        sec
        sbc #$01
        sta clock
        cld
L100    rts

        .if DEBUG
pick_level
        ldx start_wave
        lsr a
        bcs L101
        dex
        bpl L102
        ldx #NWAVES-1
        bne L102
L101    inx
        cpx #NWAVES
        bcc L102
        ldx #$00
L102    stx start_wave
        jsr set_level
        jsr show_level
        ldx #$A0                        ; about 0.2 s between steps
        ldy #$00
M33     dey
        bne M33
        dex
        bne M33
        jmp M32
        .endif
end_main
spare_main = images-end_main
        .cerror end_main > images, main code overlaps the alien images
        .fill images-end_main

;------------------------------------------------------------------------------
; ALIEN IMAGES.  Only the current wave's image is in the character set; init_wave
; copies 64 bytes from here.  The art is in sprites.json (edit it with editor.html);
; build.py turns it into the two include files and N_LOW, HIGH_PAD and SHAPE_*.
; 2x2 images are stored top-left, top-right,
; bottom-left, bottom-right.
;------------------------------------------------------------------------------
images = $1C00-8*N_LOW
        .include "images_low"
CHARSET_CHECK
        .cerror CHARSET_CHECK != $1C00, images are not aligned

;------------------------------------------------------------------------------
; CHARACTER SET.  Characters 1-9 and $14-$1B are filled at run time, so until then
; their space carries data that init moves elsewhere.
;------------------------------------------------------------------------------
CHARSET
        .fill 8
block_boom                              ; -> $0100
        .logical $0100
boom_f0
        .byte $00,$03,$28,$11,$B0,$C4,$20,$04,$08,$03,$00,$00
        .byte $B0,$08,$53,$08,$10,$08,$43,$12,$3C,$80,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
boom_f1
        .byte $00,$28,$21,$30,$04,$23,$20,$0C,$03,$00,$00,$00
        .byte $00,$0C,$20,$40,$20,$CC,$04,$D0,$04,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        .here
; $0A-$11 laser and bomb: lower / upper half at x offset 0, 2, 4, 6
        .byte $00,$00,$00,$00,$80,$80,$00,$40
        .byte $80,$80,$00,$40,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$20,$20,$00,$10
        .byte $20,$20,$00,$10,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$08,$08,$00,$04
        .byte $08,$08,$00,$04,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$02,$02,$00,$01
        .byte $02,$02,$00,$01,$00,$00,$00,$00
; $12-$13 laser burst
        .byte $00,$42,$18,$24,$24,$18,$42,$00
        .byte $18,$66,$42,$81,$81,$42,$66,$18
block_text                              ; -> $0320, text then ship image 0
ship_f0 = $0320+46                    ; image 0 is copied, 1-3 are made by init
ship_f1 = ship_f0+36
ship_f2 = ship_f1+36
ship_f3 = ship_f2+36
TEXT_LEN = text_end-text_status
        .logical $0320
text_status
        .byte $3E,$3E,$3E,$3E,$3E,$3E,$A0,$88,$89,$A0,$B0,$B0,$B0,$B0,$B0,$B0   ; "      HI 000000"
        .byte $94,$B0,$B0,$8C,$B0,$B0,$A0,$93,$83,$A0,$B0,$B0,$B0,$B0,$B0,$B0   ; "T00L00 SC 000000"
text_press
        .byte $A0,$90,$92,$85,$93,$93,$A0,$81,$8E,$99,$A0,$8B,$85,$99   ; " PRESS ANY KEY"
text_end
        .fill 64-46
        .here
; $1C-$23 alien explosions, $24 spare ship
        .byte $0C,$16,$25,$50,$84,$79,$19,$06
        .byte $04,$CA,$32,$22,$D4,$12,$F2,$0C
        .byte $00,$06,$09,$15,$24,$3B,$00,$00
        .byte $00,$D8,$24,$04,$B8,$20,$C0,$00
        .byte $00,$6C,$57,$61,$2F,$32,$2E,$30
        .byte $70,$56,$DA,$94,$E6,$42,$5A,$3E
        .byte $48,$B6,$A5,$69,$65,$5E,$4A,$30
        .byte $00,$38,$28,$6C,$54,$68,$00,$00
        .byte $10,$10,$92,$92,$BA,$6C,$92,$00
; $25-$26 bomb 2 and 6 pixels down (the second squeezed to stay within one cell)
        .byte $00,$00,$08,$08,$00,$04,$00,$00
        .byte $00,$00,$00,$00,$00,$08,$08,$04
        .include "images_high"
        .fill HIGH_PAD
SCREEN_CHECK
        .cerror SCREEN_CHECK != $1E00, character set area is the wrong size

;------------------------------------------------------------------------------
; COLD START.  Everything from here on is overwritten by the screen.
;------------------------------------------------------------------------------
init
        ldx #$FF
        txs
        cld
        jsr irqs_off
        lda #$00
        sta V2_DDRA
        sta V1_PCR
        sta V2_PCR
        tax
M18     sta $00,x                       ; clear $00-$0C (score, high score...)
        inx
        cpx #$0D
        bne M18
        .if DEBUG
        lda #START_LEVEL-1
        sta start_wave
        .endif
        lda #$FF
        sta V2_DDRB
        lda #<irq
        sta IRQVEC
        lda #>irq
        sta IRQVEC+1
        lda #$40
        sta V1_ACR
        sta V2_ACR
        ldx #block_200_end-block_200
M19     lda block_200-1,x
        sta $01FF,x
        dex
        bne M19
        ldx #block_80_end-block_80
M20     lda block_80-1,x
        sta $7F,x
        dex
        bne M20
        ldx #72
M21     lda block_boom-1,x
        sta @w boom_f0-1,x              ; @w: must not wrap inside zero page
        dex
        bne M21
        ldx #TEXT_LEN
M22     lda block_text-1,x
        sta $031F,x
        dex
        bne M22
        ldx #36
M22b    lda block_ship-1,x
        sta ship_f0-1,x
        dex
        bne M22b
; make ship images 1-3, each 2 pixels further right (X = 0 here)
M23     ldy #$0C
M24     lda ship_f0,x
        lsr a
        sta ship_f1,x
        lda ship_f0+12,x
        ror a
        sta ship_f1+12,x
        lda ship_f0+24,x
        ror a
        sta ship_f1+24,x
        lsr ship_f1,x
        ror ship_f1+12,x
        ror ship_f1+24,x
        inx
        dey
        bne M24
        txa
        clc
        adc #24
        tax
        cpx #108
        bcc M23
        lsr ship_f1+9                   ; the flame flickers in images 1 and 3
        lsr ship_f1+21
        lsr ship_f3+33
        jmp main

block_200
        .logical $0200
update_high
        ldx #$00
M25     lda hiscore,x
        cmp score,x
        bcc L95
        bne L96
        inx
        cpx #$03
        bne M25
L96     rts
L95     ldx #$02
M26     lda score,x
        sta hiscore,x
        dex
        bpl M26
        rts

show_status
        ldx lives                       ; spare ships, right-aligned
        ldy #$05
M27     lda #$00
        dex
        bmi L97
        beq L97
        lda #C_LIFE
        bne L98
L97     ldx #$00
        lda #$00
L98     sta SCREEN,y
        dey
        bpl M27
        ldy #$1F
        ldx #$02
M28     lda score,x
        jsr put_bcd
        dex
        bpl M28
        ldy #$0F
        ldx #$02
M29     lda hiscore,x
        jsr put_bcd
        dex
        bpl M29
        ldy #$12
        lda clock
        jsr put_bcd
        lda next_extra
        cmp level
        bcs show_level
        sed
        adc #$04
        sta next_extra
        cld
        inc lives
show_level
        ldy #$15
        lda level
put_bcd                                 ; print A at SCREEN+Y-1, SCREEN+Y
        pha
        jsr L99
        pla
        lsr a
        lsr a
        lsr a
        lsr a
L99     and #$0F
        ora #$B0
        sta SCREEN,y
        dey
        rts

show_labels
        ldy #$1F
M30     lda text_status,y
        sta SCREEN,y
        dey
        bpl M30
        rts

title
        sei
        jsr clear_screen
        jsr show_labels
        .if DEBUG
        jsr set_level
        lda #$00
        sta dying
        .endif
        jsr show_status
        ldy #$0D
M31     lda text_press,y
        sta SCREEN+$100,y
        dey
        bpl M31
M32     lda #$00                        ; any key, or fire
        sta V2_PB
        .if DEBUG
        sta key_dir
        .endif
        lda V1_PA
        and #$20
        eor #$20
        sta cnt_c
        lda V2_PA
        eor #$FF
        ora cnt_c
        .if DEBUG
        sta cnt_c
        jsr read_controls               ; left / right choose the level
        lda key_dir
        beq L109
        jmp pick_level
L109    lda cnt_c
        .endif
        beq M32
        rts
end_200
        .cerror end_200 > IRQVEC, low-RAM code reaches the IRQ vector
        .here
block_200_end
        .cerror block_200_end-block_200 > 255, low-RAM block too long

block_80
        .logical $0080
sound_tick
        lda VOLUME                      ; volume 15, keep auxiliary colour
        ora #$0F
        sta VOLUME
        jsr snd_thrust
        jmp L103
snd_thrust
        lda snd_thr                     ; noise: thrust
        beq snd_noise
        dec snd_thr
        rol NOISE
        lda NOISE
        ora #$80
snd_noise
        sta NOISE
        rts
L103    lda snd_fire                    ; bass: laser
        beq L104
        dec snd_fire
        lda #$90
L104    sta BASS
        lda snd_boom                    ; soprano: alien explosion
        beq L105
        dec snd_boom
        jsr random
        ora #$80
L105    sta SOPRANO
        lda snd_burst                   ; alto: laser burst
        beq L106
        dec snd_burst
        lda ALTO
        ror a
        ora #$80
L106    sta ALTO
        lda snd_death                   ; noise: ship exploding
        beq snd_thrust
        dec snd_death
        jsr random
        ora #$80
        bne snd_noise
end_80
        .cerror end_80 > $D6, sound code reaches al_dir
        .here
block_80_end
block_ship
        .logical ship_f0
        .byte $03,$01,$05,$01,$01,$CE,$FA,$C2,$02,$20,$08,$02
        .byte $00,$00,$40,$00,$00,$CC,$BC,$0C,$00,$20,$80,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        .here

end_init
spare_init = $2000-end_init
        .cerror end_init > $2000, image is too big
        .fill $2000-end_init
