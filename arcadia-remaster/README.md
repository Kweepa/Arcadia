# Arcadia Remaster

Arcadia for the unexpanded VIC-20 with five more waves, based on aliens from the Spectrum
version. Run `arcadia-remaster.prg` like the original: load it, then `RUN`.

![The five new waves, with their first artwork](new-waves.png)

The levels, as set in `sprites.json` when this was written:

| Level | Alien | Original level | Movement | Aliens | Bombs in round 1 |
|---|---|---|---|---|---|
| 1 | Darts | 1 | Left, sometimes dropping a row | 12 | 1 in 128 |
| 2 | Butterflies | 2 | Random jitter, often dropping | 8 | 1 in 128 |
| 3 | Lunar landers | new | Zigzag, 1 row down per column; half set off to the left, half to the right; 1 in 8 chance of turning early | 12 | 1 in 128 |
| 4 | Birds | 4 | Random steps in 8 directions | 8 | none |
| 5 | Squares | 6 | Sideways, 3 rows down at each edge | 12 | 1 in 32 |
| 6 | Arches | 8 | Wander and drift down until above the ship, then dive | 12 | 1 in 32 |
| 7 | Capsules | new | 45-degree diagonals at half speed, wrapping round the sides; sometimes an extra row down | 12 | 1 in 64 |
| 8 | Squid | new | 1-4 cells up, down, left or right, drifting downwards | 12 | 1 in 128 |
| 9 | Circles | new | Down, then left or right, then down... 1-8 cells each | 12 | 1 in 32 |
| 10 | Rings | 7 | Straight runs, turning clockwise | 8 | none |
| 11 | Blocks | 5 | Diagonally down | 9 | none |
| 12 | Pins | new | Zigzag, 2 rows down per column | 12 | none |
| 13 | Crawlers | 3 | All together in one random direction, always sinking | 8 | none |

After level 13 the levels start again and the next round begins:

| Round | Levels | Bombs per alien move | Bomb speed |
|---|---|---|---|
| 1 | 1-13 | as in the table above | half |
| 2 | 14-26 | one step up | half |
| 3 | 27-39 | two steps up | half |
| 4 and later | 40 on | 1 in 32 | full, as in the original |

The steps are none, 1 in 128, 1 in 64, 1 in 32, and stop there. So every alien is at 1 in 32
by round 4. The rates are the chance of a bomb each time an alien moves.

In the original every wave had 12 aliens and dropped bombs at 1 in 32, at full speed.

## Controls

The ship fires all the time, so there is no fire control.

| Action | Joystick | Keys |
|---|---|---|
| Thrust | Fire button | Upper row: W E R T Y U I O P @ * up-arrow CTRL, also 1, F3, CRSR-DOWN, left-arrow |
| Left | Left | C= left-SHIFT X V N , / |
| Right | Right | SPACE Z C B M . right-SHIFT |

Joystick up and the original's thrust keys (the middle row, Q, STOP and F1) do nothing.

## Starting on any level

This needs a debug build: `run.bat --debug` (or `build.bat --debug`, or `python build.py --debug`).

- **Title screen:** left / right (joystick or bottom-row keys) picks the level shown after
  `L`. Fire or any other key starts, once you have let go of it from the last game. The choice
  is kept for the next game.
- **During play:** F7 skips to the next level.
- **From the command line:** `python build.py --level 10` makes a debug build with level 10 as the default.
- `python build.py --round 4` starts in round 4, to try the later bombs. It can be combined with
  `--level`, and `run.bat` takes the same options.
- Without these options you get the normal build, which leaves all of this out and has the logo
  and credits on the title screen. The debug build shows only the score lines there, which
  makes room for the level select and F7. The normal build has less room in memory.

Starting on a later level also gives the extra ships earned on the way (one each for levels
5, 9 and 13).

## Sprite editor

Open `editor.html` in Chrome or Edge. The first time, it asks for this folder (`arcadia-remaster`)
and for permission to save there. It remembers the folder, though the browser may ask you to
allow it again. It shows the player's images and all 13 aliens whole, as they appear in the
game, with an animated preview in the game's colours.

- **Save** writes `sprites.json`. Then `run.bat` builds the game and starts it in VICE, or
  `build.bat` just builds it. Both take options: `run.bat --level 10` starts on level 10.
- **Ship** is 8 rows of ship and 4 rows of jets. The jets are drawn only while you thrust,
  when the ship colour turns from blue to yellow. There are two jet frames, which change as
  the ship moves sideways; the ship itself is the same in both.
- **Explosion** is four 16x24 frames, played once in the order 1 2 1 2 1 2 3 4. **Spare ship** is the 8x8 image at the top
  left. The player's images can't change size or number of frames.
- Unsaved changes are kept in the browser. **Reload** goes back to the file.
- Other browsers can't open folders: there, Save downloads a copy to put here yourself.
- Any alien, original or new, can be 8 or 16 pixels wide and high, with 1, 2 or 4 frames. The
  game has room for 8 characters per wave, so 16x16 aliens can have 2 frames and all smaller
  sizes can have 4.
- **Multicolour** gives black, red, orange and the alien's own colour, with pixels twice as
  wide. Switching it on or off converts the drawing and loses some detail.
- **Speed** is normal or half. A half-speed alien moves half as often, so it also gets half as
  many chances to drop a bomb. It enters, explodes and leaves at the normal speed.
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
(about 23 now, or 102 in the debug build), and tells you if it is too big. Large, detailed aliens use the most.

`sprites.json` can be edited by hand too: `.` and `#` are off and on, and multicolour aliens
use `.` black, `r` red, `#` alien colour, `o` orange. `python build.py --sprites FILE` builds
from another file. A file without a `player` part gets the standard ship and explosion. The order of the aliens in the file is the order of the levels.

## Changing things

The aliens' looks, order, numbers, speed and bombs are set in the editor. For anything else, edit
`arcadia-remaster.asm`, then run `python build.py`. It needs only Python 3.

| To change | Look for |
|---|---|
| Start positions and entry delays | `START_...` and `starts` |
| How long aliens are harmless at first | `GRACE_...` |
| Which movement an alien uses | `AI_...` |
| Zigzag width | `ZIG_LEN` (pins and landers share it) |
| Length of circle and squid moves | the `and #$07` / `and #$03` near the end of `ai_circle` / `ai_squid` |
| How often squid go up, down or sideways | `squid_dirs` |
| How long aliens explode | `BOOM_STEPS` (4 is about half a second) |
| Order of the explosion frames | `boom_lo` and `boom_hi` (change both) |
| Title screen words | `title_text` |
| Bonus for clearing a wave | `CLEAR_BONUS` |
| Level length | `CLOCK_FRAMES` (12 is about 17 seconds) |

## How room was made

| Before | Now |
|---|---|
| 12 bytes per alien at `$1A00` | 5 bytes (column, row, direction, counter, flags) in zero page |
| 38 bytes of tables per wave | 8 bytes, plus shared 12-byte lists of start positions |
| All alien images in the character set | 8 characters refilled for each wave; the freed space stores images |
| Separate code and records for lasers and bombs | One shared table and drawing routine |
| Four stored ship images | Two stored (one per jet frame), shifted at start-up |
| 340 bytes of unpacker in the program | About 230, with a tighter packed format |
| Table of screen line addresses | Calculated |

About 2 bytes are still free in the main area, or 120 in the debug build (`build.py` prints the figure).

## Differences from the original game's eight waves

- The clock now runs at a fixed rate, about 17 seconds a level. It used to depend on how busy
  the processor was (11 to 22 seconds in my tests).
- Animation frames are staggered by position instead of randomly.
- The order, bombs and wave sizes have changed, as listed at the top.
- Arches have one frame. The original's second frame differed by a single flashing pixel.
- The high score rises with your score once you pass it. The original updated it only after the game.
- The ship explodes once, in eight steps using four larger frames, with one flash at the start. The original
  repeated two frames and the flash until the aliens had left.
- The screen shakes while the ship explodes.
- Clearing a wave scores as much as ten more of its aliens. The original gave nothing.
- Earning an extra ship makes a sound.
- Your ship's explosion is drawn on top of the aliens and their explosions.
- Aliens explode for about half a second, half as long as before.
- Your shots pass through aliens that are already exploding, and can hit what is behind them.
- The title screen (release build) has a logo, credits and a black border. The original only said PRESS ANY KEY there.
- An exploding ship is always lost. In the original it was saved if the last alien went, or the
  clock ran out, before the explosion ended.
- Arches start across the whole width and drift down as they wander. In the original they waited
  out of sight at the top until they were above the ship, so they all appeared there.
- The ship does not flicker. It is redrawn only while the TV beam is elsewhere (the timing is for
  PAL), and your shots no longer erase a wing tip as they leave. A bomb can still hide part of
  the ship just before it hits.
- Waiting for the beam slows the busiest moments by about 2%.
- Thrust and movement are no longer missed for a frame when the screen is busy.
- Rings start by moving down 1-8 rows, where they used to move down 3.
- The timing of random numbers has shifted. In short test runs aliens dropped somewhat more
  bombs than before (155 against 123 over all eight waves), which may only be chance.

- The ship fires all the time and the fire button thrusts. Up does nothing.

Movement and lives are otherwise the same. An alien still scores its level number.

## Testing

Tested in my own emulator. In VICE I have only checked that it loads and reaches the title
screen; it has not been tried on a real VIC-20:

- The eight original waves were compared with the original game for direction and rate of movement.
- All 64 keys and the joystick were compared with the original: left and right match, the
  original's fire controls now thrust, and its thrust controls do nothing.
- Every level was run to its end and through a lost ship; also clearing a wave, game over,
  level select, F7 and the release build.
- Laser hits were checked against every alien size.
- Changed aliens (every size, 1, 2 and 4 frames, both colour modes, six bomb rates) were
  built and played on nine levels. With the busiest settings some frames take longer than
  one screen refresh, so the game can slow down slightly.

`unpacker.asm` and `pack.py` are new, and use a format like ZX0.
The lettering in the picture is a stand-in for the Commodore character ROM.
