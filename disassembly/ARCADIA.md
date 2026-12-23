# Arcadia (VIC-20, unexpanded): how it works

Imagine Software, 1982. Written by David H. Lawson, credited in the loader as "D.H.L.".

This describes the game as found in `Arcadia.prg` and `Arcadia-pic.prg`. Label names,
wave names and comments are my reconstruction; no original source was available.

## Files

| File | What it is |
|---|---|
| [arcadia.asm](arcadia.asm) | Annotated source of the game itself, `$1000-$1FFF` |
| [arcadia-unpacker.asm](arcadia-unpacker.asm) | Annotated source of the self-extracting wrapper in `Arcadia.prg` |
| [arcadia-unpacked.prg](arcadia-unpacked.prg) | The unpacked 4096-byte memory image (reference only, see below) |
| [asm6502.py](asm6502.py) | Small assembler that rebuilds both sources |
| [graphics.png](graphics.png) | The 64 characters, 4 ship images and 2 ship explosions |
| [waves.png](waves.png) | The eight waves, rendered from an emulated run |

Rebuild and compare, from this folder:

```powershell
python asm6502.py arcadia.asm rebuilt-game.prg arcadia-unpacked.prg
```

```powershell
python asm6502.py arcadia-unpacker.asm rebuilt.prg ../Arcadia.prg
```

Both report "identical". The syntax follows 64tass, but I have only run it through `asm6502.py`.

To *play* the game, use the packed `Arcadia.prg`. The unpacked image can't simply be loaded
and started from BASIC: its start-up code sits at `$1E00`, which is the BASIC screen, so
anything printed there would damage it.

## The two programs

**`Arcadia-pic.prg`** is a BASIC title page. It disables VIA 1 interrupts (which disables
RESTORE), prints the credits, and waits for a key. After the BASIC program there are 53 bytes
nothing calls: 3 filler bytes, then a routine meant to copy itself to `$0140`, load
`ZZARCADI` from device 8 and jump to `$1003`. Its addresses are off by `$7B` bytes, so it
belonged to an earlier, longer version of this loader and would not work here.

**`Arcadia.prg`** is `239 SYS4109` plus compressed data. The unpacker moves itself to
`$00F7-$01B9` and `$0200-$024B`, moves the data to the top of RAM (with the last 9 bytes at
`$4B`), unpacks 4096 bytes to `$1000` and jumps to `$1003`. The format matches Pucrunch, a
packer from the late 1990s, so this file looks like a later repack rather than the 1982 tape.

## Playing the game

- Each level is a 99-unit countdown. **Surviving until it reaches 0 wins the level**; shooting
  all 12 aliens just sends the same wave again with the clock still running.
- When time runs out the remaining aliens dive off the screen, then the next wave starts.
- You start with 6 ships (5 spares shown). Losing one restarts the wave with a full clock.
- Each alien scores the current level number: 1 point on level 1, 12 on level 12.
- An extra ship arrives at levels 5, 9, 13 and so on.
- The eight waves repeat for ever. Later rounds are no faster or harder.
- The high score is only updated when the next game starts, so it lags on the title screen.

### Controls

| Action | Joystick | Keys |
|---|---|---|
| Left | left | C= left-SHIFT X V N , / |
| Right | right | SPACE Z C B M . right-SHIFT |
| Thrust | up | A S D F G H J K L : ; = STOP, also Q and F1 |
| Fire | fire | W E R T Y U I O P @ * up-arrow CTRL, also 1, F3, CRSR-DOWN |

Left-arrow both fires and thrusts. The layout is by row: middle row thrusts, upper row fires,
and neighbouring keys on the bottom row alternate between right and left.

### The waves

| Level | Aliens | Movement |
|---|---|---|
| 1 | Darts | Left 1-2 columns per step, wrapping round, 1 in 4 chance of dropping a row |
| 2 | Butterflies | Random left/right jitter, two 1 in 4 chances to drop |
| 3 | Crawlers | Whole swarm shares one random direction per step, and always sinks |
| 4 | Birds | Each takes a random step in 8 directions, 1 in 4 chance of an extra drop |
| 5 | Blocks | Odd ones go diagonally down-right, even ones down-left |
| 6 | Squares | March sideways and drop 3 rows at each edge |
| 7 | Rings | Hold a direction for up to 7 steps, then turn 90 degrees clockwise; the step on which it turns goes in a random direction (see Quirks) |
| 8 | Arches | Wander sideways until above the ship, then dive 1-16 rows |

The 12 aliens of a wave are created together; a per-alien delay staggers their entry.

## Structure

Two VIA 2 timers, each about 69 times a second on PAL (63 on NTSC), do the real work:

```
timer 1  game_frame   ship -> lasers -> aliens -> bombs -> fire
timer 2  sound_tick   four voices, each with a countdown timer
main_loop             read controls, run the clock, detect level / life / game over
```

The main loop tells the aliens what to do through one byte, `orders`, which is ORed into every
alien's flags: `$08` makes them all dive (time up), `$10` makes them all retreat (ship lost).

The clock drops once every 32 passes of the main loop, not once per fixed time. It therefore
runs slower when more is happening on screen. In my emulation a level lasted roughly 11 to 22
seconds.

### Speeds and limits

| Object | Movement | Limit |
|---|---|---|
| Ship | 2 px sideways, 2 px up, falls 1 px, per frame | x 0-114, y 128-248 |
| Lasers | 4 px up per frame, alternate wing tips | 2 at once, 108 px range |
| Bombs | 4 px down per frame | 12 at once |
| Aliens | 1 step every 8 frames | 12 at once |

From the floor, lasers reach only about halfway up the screen. Hitting aliens near the top
means thrusting up to the ceiling first.

## Memory map

| Address | Contents |
|---|---|
| `$01-$56` | Variables (full list at the top of `arcadia.asm`) |
| `$80-$D5` | Sound routine |
| `$0100-$0147` | Ship explosion images, in the unused bottom of the stack page |
| `$0200-$02FF` | Score, status line and title routines |
| `$0320-$03AF` | Four pre-shifted ship images |
| `$03B0-$03DD` | Status line text and "PRESS ANY KEY" |
| `$1000-$19FE` | Main code and tables |
| `$1A00-$1A8F` | 12 alien records of 12 bytes |
| `$1A90-$1ACB` | 12 bomb records of 5 bytes |
| `$1ACC-$1BFB` | Wave templates, start positions, grace periods |
| `$1C00-$1DFF` | 64 custom characters |
| `$1E00-$1FFF` | Screen, 16 x 32 characters |
| `$9600-$97FF` | Colour RAM |

The game never returns to BASIC and uses the KERNAL only for its interrupt entry.

### Alien record

| Byte | Use |
|---|---|
| 0, 1 | Column, row (row is the entry delay while waiting) |
| 2, 3 | Screen address where it is drawn |
| 4, 5 | Direction and step counter for the movement routine; byte 5 also times the explosion |
| 6 | Animation counter |
| 7 | Flags: `$80` in use, `$40` exploding, `$20` waiting, `$10` retreating, `$08` diving, `$04` two cells wide, `$02` two frames instead of four |
| 8, 9 | First character, colour |
| 10, 11 | Address of the movement routine |

## Tricks worth noticing

- **Start-up code under the screen.** `$1E00-$1FFF` holds the initialisation and several
  routines. They are copied to low RAM, then the screen overwrites them.
- **Records over old graphics.** The ship images and text are stored at `$1A00`, copied to
  `$0320`, and the space becomes the alien and bomb tables.
- **Software sprite.** The ship is a 3x3 block of characters whose bitmaps are rewritten every
  frame. Pre-shifted images give 2-pixel horizontal movement.
- **Free clipping.** The address table points screen rows 0 and 1 at ROM, so anything that
  strays into the status lines is written nowhere.
- **ROM font and custom graphics together.** With characters at `$1C00`, codes from `$80` up
  wrap round to the character ROM, so letters and digits cost no RAM.

## Quirks

- The "PRESS ANY KEY" screen and the joystick fire button both work, but only fire is read
  from the joystick there.
- At `$1409` a test picks between two bomb characters, but the value is always a multiple of
  8, so one branch can never run.
- `$1000` holds a `JMP $0500` that nothing uses and that leads nowhere.
- Character `$3F` is not a picture. Its bytes read `US)`, CR, LF, TAB, TAB, `C`, which looks
  like a scrap of assembler source left in memory.
- When a ring turns, `$1810-$181B` picks a random step count and then uses that same number
  as the direction for one step. It looks like a slip: a reload of the direction is missing.
- After the ship explodes, the explosion and white flash repeat until all aliens and bombs
  have gone. Aliens that touch the wreck are still destroyed and still score.

## To change things

| Change | Where |
|---|---|
| Starting ships, level, wave | `vars_init` (bytes 5, 6 and 7) |
| Length of a level | `new_level`, the `lda #$99` |
| Order, look or movement of waves | `wave_templates` |
| Alien entry positions and delays | `start_cols`, `start_rows` |
| Gravity and thrust | `move_ship` |
| Laser range | the `cmp #$1C` tests in `move_laser` and `laser_hits`, and the `sbc #$1C` in `laser_burst` |

## How this was checked

- Both sources reassemble to files identical to the originals.
- I ran the game in a purpose-built 6502 / VIC-20 emulator: all eight waves, clearing a wave,
  level changes, extra ships, losing ships, game over, and all 64 keys plus the joystick.
- To reach every wave quickly, some runs set the wave number directly, blocked ship deaths or
  removed the aliens by hand. Losing ships and game over were seen in an unmodified run.
- Together the runs executed every instruction except six, which are padding, dead code or
  rarely taken paths.
- Not checked: real hardware or VICE, and what the sounds are actually like. The digits and
  letters in `waves.png` are a stand-in font, since the Commodore character ROM isn't included.
