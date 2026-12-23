# Arcadia Plus

Arcadia for the unexpanded VIC-20 with five more waves, based on aliens from the Spectrum
version. Run `arcadia-plus.prg` like the original: load it, then `RUN`.

![The five new waves, with their first artwork](new-waves.png)

The levels, as set in `sprites.json` when this was written:

| Level | Alien | Original level | Movement | Aliens | Bombs in round 1 |
|---|---|---|---|---|---|
| 1 | Darts | 1 | Left, sometimes dropping a row | 12 | yes |
| 2 | Butterflies | 2 | Random jitter, often dropping | 8 | yes |
| 3 | Lunar landers | new | Zigzag, 1 row down per column | 12 | yes |
| 4 | Birds | 4 | Random steps in 8 directions | 8 | no |
| 5 | Squares | 6 | Sideways, 3 rows down at each edge | 12 | yes |
| 6 | Arches | 8 | Wander until above the ship, then dive | 12 | yes |
| 7 | Capsules | new | 45-degree diagonals at half speed, bouncing off the sides | 12 | no |
| 8 | Squid | new | 1-4 cells up, down, left or right, drifting downwards | 12 | yes |
| 9 | Circles | new | Down, then left or right, then down... 1-8 cells each | 12 | yes |
| 10 | Rings | 7 | Straight runs, turning clockwise | 8 | no |
| 11 | Blocks | 5 | Diagonally down | 12 | no |
| 12 | Pins | new | Zigzag, 2 rows down per column | 12 | no |
| 13 | Crawlers | 3 | All together in one random direction, always sinking | 8 | no |

To slow another alien to half speed, set its `SPEED_` line in `arcadia-plus.asm` to `SLOW`.

After level 13 the levels start again and the next round begins:

| Round | Levels | Levels with bombs | Levels without bombs | Bomb speed |
|---|---|---|---|---|
| 1 | 1-13 | 1 in 128 | none | half |
| 2 | 14-26 | 1 in 64 | 1 in 128 | half |
| 3 | 27-39 | 1 in 32 | 1 in 64 | half |
| 4 and later | 40 on | 1 in 32 | 1 in 32 | full, as in the original |

The rates are the chance of a bomb each time an alien moves. "With" and "without" are as set
for round 1 in the table above.

In the original every wave had 12 aliens and dropped bombs at 1 in 32, at full speed.

## Starting on any level

- **Title screen:** left / right (joystick or bottom-row keys) picks the level shown after
  `L`. Any other key or fire starts. The choice is kept for the next game.
- **During play:** F7 skips to the next level.
- **From the command line:** `python build.py --level 10` makes level 10 the default.
- `python build.py --round 4` starts in round 4, to try the later bombs. It can be combined with
  `--level`, and `run.bat` takes the same options.
- `python build.py --release` leaves all of this out.

Starting on a later level also gives the extra ships earned on the way (one each for levels
5, 9 and 13).

## Alien editor

Open `editor.html` in Chrome or Edge. The first time, it asks for this folder (`arcadia-plus`)
and for permission to save there. It remembers the folder, though the browser may ask you to
allow it again. It shows all 13 aliens whole, as they appear in the game, with an animated
preview in the game's colours.

- **Save** writes `sprites.json`. Then `run.bat` builds the game and starts it in VICE, or
  `build.bat` just builds it. Both take options: `run.bat --level 10` starts on level 10.
- Unsaved changes are kept in the browser. **Reload** goes back to the file.
- Other browsers can't open folders: there, Save downloads a copy to put here yourself.
- Any alien, original or new, can be 8 or 16 pixels wide and high, with 1, 2 or 4 frames. The
  game has room for 8 characters per wave, so 16x16 aliens can have 2 frames and all smaller
  sizes can have 4.
- **Multicolour** gives black, red, orange and the alien's own colour, with pixels twice as
  wide. Switching it on or off converts the drawing and loses some detail.
- **Aliens in wave** is 1 to 12. Fewer makes a level easier, especially where the aliens ram
  you more than they bomb you.
- Drag an alien up or down the list on the left to change the order of the levels (with a
  mouse; touch scrolls the list).
- **Bombs in round 1** is the chance of dropping a bomb each time an alien moves in the first
  round. Each round goes up a step: none, 1 in 128, 1 in 64, 1 in 32. No more than 12 bombs
  can be on screen at once.
- Keys: 1-4 pick a colour, arrows shift the frame, Ctrl+C / Ctrl+V copy and paste a frame,
  Ctrl+Z / Ctrl+Y undo and redo, Ctrl+S saves.

The whole game must also fit in memory when packed. The build says how many bytes are left
(about 200 now), and tells you if it is too big. Large, detailed aliens use the most.

`sprites.json` can be edited by hand too: `.` and `#` are off and on, and multicolour aliens
use `.` black, `r` red, `#` alien colour, `o` orange. `python build.py --sprites FILE` builds
from another file. The order of the aliens in the file is the order of the levels.

## Changing things

The aliens' looks, order, numbers and bombs are set in the editor. For anything else, edit
`arcadia-plus.asm`, then run `python build.py`. It needs only Python 3.

| To change | Look for |
|---|---|
| Start positions and entry delays | `START_...` and `starts` |
| How long aliens are harmless at first | `GRACE_...` |
| Which movement an alien uses | `AI_...` |
| Zigzag width | `ZIG_LEN` (pins and landers share it) |
| Length of circle and squid moves | the `and #$07` / `and #$03` near the end of `ai_circle` / `ai_squid` |
| How often squid go up, down or sideways | `squid_dirs` |
| Level length | `CLOCK_FRAMES` (12 is about 17 seconds) |

## How room was made

| Before | Now |
|---|---|
| 12 bytes per alien at `$1A00` | 5 bytes (column, row, direction, counter, flags) in zero page |
| 38 bytes of tables per wave | 8 bytes, plus shared 12-byte lists of start positions |
| All alien images in the character set | 8 characters refilled for each wave; the freed space stores images |
| Separate code and records for lasers and bombs | One shared table and drawing routine |
| Four stored ship images | One stored, three made at start-up |
| Table of screen line addresses | Calculated |

About 270 bytes are still free in the main area (`build.py` prints the figure).

## Differences from the original game's eight waves

- The clock now runs at a fixed rate, about 17 seconds a level. It used to depend on how busy
  the processor was (11 to 22 seconds in my tests).
- Animation frames are staggered by position instead of randomly.
- The order, bombs and wave sizes have changed, as listed at the top.
- Arches have one frame. The original's second frame differed by a single flashing pixel.
- Rings start by moving down 1-8 rows, where they used to move down 3.
- The timing of random numbers has shifted. In short test runs aliens dropped somewhat more
  bombs than before (155 against 123 over all eight waves), which may only be chance.

Movement, controls and lives are otherwise the same. An alien still scores its level number.

## Testing

Tested in my own emulator. In VICE I have only checked that it loads and reaches the title
screen; it has not been tried on a real VIC-20:

- The eight original waves were compared with the original game for direction and rate of movement.
- All 64 keys and the joystick give the same result as in the original.
- Every level was run to its end and through a lost ship; also clearing a wave, game over,
  level select, F7 and the release build.
- Laser hits were checked against every alien size.
- Changed aliens (every size, 1, 2 and 4 frames, both colour modes, six bomb rates) were
  built and played on nine levels. With the busiest settings some frames take longer than
  one screen refresh, so the game can slow down slightly.

`unpacker.asm` is the original game's own unpacker. `pack.py` is a new compressor for it.
The lettering in the picture is a stand-in for the Commodore character ROM.
