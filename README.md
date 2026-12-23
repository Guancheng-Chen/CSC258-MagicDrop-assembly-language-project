# Magical Drop in MIPS Assembly

A bubble-matching puzzle game written entirely in MIPS assembly for CSC258 (Computer Organization)
at the University of Toronto, by Guancheng Chen and Tianle Duan. The whole game is one file,
[`MagicalDrop.asm`](MagicalDrop.asm) (about 1,800 lines), drawing to a 64 × 64 memory-mapped bitmap
display and reading a memory-mapped keyboard.

| Title screen | Playing | Game over |
|---|---|---|
| ![Title screen](screenshots/title.png) | ![Playing](screenshots/chain.png) | ![Game over](screenshots/gameover.png) |

## How to play

Rows of coloured bubbles hang from the top of the playfield and keep pushing down. You stand at the
bottom, pull bubbles down from a column and throw them back up into another one. Line up three or
more of the same colour vertically and they pop. If the bubbles reach the bottom row, the game is
over.

| Key | Action |
|---|---|
| `1` / `2` / `3` | Start on Easy / Medium / Hard |
| `a` / `d` | Move left / right |
| `s` | Grab the bottom bubble of the column, plus every bubble of the same colour directly above it |
| `w` | Throw the held bubbles back up the column |
| `p` | Pause / resume |
| `m` | Music on / off |
| `r` | Retry (on the game over screen) |
| `q` | Quit |

## Features

### Grab, aim and throw

A flashing dotted line shows the column you are aiming at. Grabbing takes the bottom bubble and all
bubbles of the same colour stacked right above it; the held bubble is shown above the character.

| Aiming | Holding a bubble |
|---|---|
| ![Aiming](screenshots/play.png) | ![Holding a bubble](screenshots/grab.png) |

### Matching, flood fill, gravity and chains

A throw that makes a vertical run of three or more starts a clear. The match then spreads by flood
fill to every connected bubble of the same colour, the matched bubbles flash white, and they are
removed. The bubbles below float up to close the gaps, which can line up new matches — each of
those is one more level of a chain reaction, and the pop sound rises in pitch with the chain.

Score for each clear is `10 × bubbles cleared × chain depth × difficulty`, so long chains on Hard
are worth the most.

![Matched bubbles flashing white](screenshots/flash.png)

### Rows that keep coming

A new row is pushed in from the top on a timer and also after every 10 actions. The timer gets
shorter each time a row arrives, down to a fixed minimum. The **NEXT** panel previews the colours
of the row that is about to arrive.

### Difficulty levels

Easy, Medium and Hard start with progressively shorter row timers, and Hard adds a fifth bubble
colour (purple).

![Hard mode with five colours](screenshots/hard.png)

### Score panel, pause and retry

The side panel shows the score, the best score of the session and the difficulty, all drawn with a
pixel font stored in the data segment. `p` freezes the game and its timers. The game over screen
drops a curtain over the playfield and lets you retry or quit.

![Paused](screenshots/paused.png)

### Sound and music

Sound effects for grabbing, throwing, popping and game over, a start-of-game jingle and looping background music are played
through the simulator's MIDI syscall. `m` turns the music off.

### Flicker-free drawing

The game remembers what each cell and each panel field showed on the previous frame and redraws
only what changed, so the display does not flicker.

## Running it

The game runs in a MIPS simulator with a bitmap display and a memory-mapped keyboard, such as
[Saturn](https://github.com/1whatleytay/saturn) or MARS.

1. Open `MagicalDrop.asm` in the simulator.
2. Set up the bitmap display: unit width 8, unit height 8, display width 512, display height 512,
   base address `0x10008000` (`$gp`).
3. Connect the keyboard (memory-mapped I/O at `0xffff0000`).
4. Assemble and run, then press `1`, `2` or `3` on the title screen.

## Implementation notes

- The playfield is a 14 × 7 byte grid in the data segment (`index = row × 7 + column`, 0 for empty,
  1–5 for a colour); each cell is drawn as a 4 × 4 block of display units.
- `resolve` runs the clear loop: mark vertical runs, flood-fill the marks, flash, delete, apply
  gravity one row at a time, and repeat until nothing matches.
- The main loop is one pass per frame: read input, tick the row timer, redraw what changed, play
  the next music note, then sleep for about 16 ms.
