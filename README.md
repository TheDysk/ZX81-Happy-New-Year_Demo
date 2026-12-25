# Happy New Year: a ZX81 hi-res firework demo

A machine code demo for the Sinclair ZX81. It shows "Happy" above "New Year!" in
256x192 WRX hi-res graphics while random fireworks climb, burst and fade behind
the words. If a Chroma 81 interface is found, it runs in colour.

## Files

| File | What it is |
|---|---|
| `NewYear.P` | The program, ready to load |
| `NewYear.asm` | Full commented Z80 source |
| `NewYear_preview.gif` | Preview of the colour version, captured from an emulator |

## What you need

- A ZX81, or an emulator with WRX support
- 16K of RAM at $4000-$7FFF that supports WRX hi-res
- Optional: a Chroma 81 interface for colour

### Chroma 81 switches

| Switch | Setting |
|---|---|
| 6 (colour) | On, for colour |
| 2 (WRX) | On, if Chroma 81 is supplying the RAM |

In an emulator, turn on WRX hi-res and 16K RAM, plus Chroma 81 if you want colour.

## Running it

```
LOAD "NEWYEAR"
```

Use whatever command your loader needs. The program starts by itself after
loading, with a short pause while it sets up the screen.

| Key | Action |
|---|---|
| SPACE (BREAK) | Return to BASIC |

To start it again from BASIC, enter `RUN 2` or `RAND USR 16514`.

## Colour and black and white

| | With Chroma 81 | Without |
|---|---|---|
| Words | A colour for each letter | White |
| Fireworks | Flash white, then fade through dimmer colours | White |
| Background | Black | Black |
| Border | Black | White (a plain ZX81 cannot change it) |

Fireworks fade in both versions by shrinking, twinkling and going out.

## Building from source

The source assembles with [pasmo](https://pasmo.speccy.org/) and needs no other files:

```
pasmo --bin NewYear.asm NewYear.P
```

The output is a complete `.P` file, including the system variables and the BASIC
line that starts the code.

### Things to change

| Where | What it does |
|---|---|
| `HDELAY` | Horizontal picture position. Each step is about 26 dots |
| `PHASES` | How sparks shrink, twinkle and dim over time |
| `ENDTIME` | How long a burst lasts, in animation steps |
| `FADE` | Firework colours |
| `SLOTINI` | Delay before each of the four fireworks first launches |
| `PATTERNS` | The eight burst shapes: 24 pairs of signed x, y speeds each |
| `COLTAB` | Letter colours, one byte per character column, for each line of text |

The lettering is stored as a compressed picture (`PACKED`), so the words cannot be
changed by editing text in the source.

## How it works

- **Display:** a WRX driver replaces the ROM's display routine through the IX
  register. It is 192 unrolled lines of exactly 207 T-states, each showing 32 bytes
  of the hi-res screen.
- **Finding Chroma 81:** the program reads port $7FEF, where bit 5 is low if colour
  is available. It then checks that there is separate RAM at $C000 and above before
  using it.
- **Colour:** Chroma's attribute mode gives one ink and paper colour to each 8x8
  cell. Cells containing lettering are marked, and fireworks never recolour them.
- **Protecting the words:** a spark lights only dots that are blank and notes which
  ones it lit. Only those dots are erased later, so the lettering is never touched.
- **Fireworks:** up to four at once, with 24 sparks each. Movement uses 8.8 fixed
  point numbers with gravity and air drag.

### Memory map

| Address | Use |
|---|---|
| $4009 | System variables, program and data |
| $4E00 | Generated display code |
| $5600 | Screen and attribute address tables |
| $5A00 | Line buffers |
| $6000 | Hi-res screen (6144 bytes) |
| $7800 | Spark records |
| $7E00-$7FFF | Machine stack |
| $DA00 | Colour attributes (Chroma 81 only) |

## Testing

Tested in the ZEsarUX emulator with and without Chroma 81. It has not been tested
on a real ZX81.

The animation runs at about 18 updates a second on a 50Hz machine. A 60Hz machine
will be slower, because it has less time between frames.

## Credits

The lettering is drawn from the Poppins Bold typeface (SIL Open Font License).
