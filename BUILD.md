# What build.py does

*ZX81 WRX Christmas Tree Demo: the build script and the display driver*

`build.py` is the project's build script. One run turns `core.asm` (the
hand-written Z80 code) into the finished `xmas.p` you load into the ZX81. It
does four jobs in turn.

```
python3 build.py
```

## 1. Works out the layout and colours

At the top of `build.py` are the numbers that shape the picture:

- **Tree shape:** the centre (x = 128), where the spiral starts and stops
  (y = 50 to 136), its widest radius (78 pixels), six turns, and 2,048
  drawing steps.
- **Spiral speeds:** from those, it works out how far the angle, height and
  radius move on each step.
- **Colours:** it builds the Chroma 81 colour bytes. Blue paper, with green for
  the front of the tree, dim green for the back, a yellow star, a red tub, and
  the bauble, light and text colours.
- **Positions:** it measures the text and sprites so it can centre "Merry" at
  the top, "Christmas" at the bottom, the star above the tree and the tub below
  it.

All of these become `NAME equ value` lines at the top of the generated source,
so the Z80 code refers to names like `CX` and `ATTR_STAR` rather than raw
numbers.

## 2. Makes the graphics data

- **Text:** "Merry" and "Christmas" are drawn with the Lora Bold Italic font,
  then turned into black-and-white pixel bitmaps.
- **Sprites:** the star, its twinkle, the tub, the baubles, and the lights' on
  and off shapes are written in the script as little `#` and `.` pictures. The
  script converts them to bytes.
- **Tables:** a 256-entry sine table for the spiral maths, a bit-mask table for
  plotting single pixels, and the colour pattern for the rainbow text.

## 3. Generates the display driver

The script writes the display driver as Z80 source (`gen_driver()`) rather
than storing it ready-made in `core.asm`. That's because it's very repetitive:
the same small pieces of code 24 times, once for each 8-pixel-high row of text
cells. The script writes three things for each row.

### The row code

`row00` to `row23` live in normal memory. Each copy is identical except for its
row number:

```asm
row05:  ld a,HBUF/256+5    ; this row's memory page
        ld i,a             ; WRX: I = high byte of the line address
        ld hl,bk05         ; where the line buffer should jump back to
        ld a,e             ; low byte of the line address
        jp lb05+0x8000     ; run the line buffer as display
bk05:   ld a,e
        add a,c            ; next line (+32 bytes)
        ld e,a
        nop                ; pads the line to exactly 207 T-states
        jp nc,row05        ; 8 lines done when E wraps past 255
```

### The line buffers

`lb00` to `lb23` are each `ld r,a`, then 32 zero bytes, then `jp (hl)`. The
program jumps into them at their address plus `$8000`, and then the ZX81's
video chip takes over:

- It sees each zero byte as a "character" to display and feeds the CPU a
  do-nothing instruction (NOP) instead.
- Each of those 32 NOPs puts the value of I and R on the address bus while the
  CPU refreshes memory. A WRX-capable RAM pack responds with a byte of the
  picture, and the video chip shifts its 8 pixels onto the screen.
- That's the WRX trick: 32 NOPs display 32 bytes, or 256 pixels.

### Two address tables

- `lbufadr` lists where each buffer's 32 display bytes start. In mono mode the
  program fills them with `$80` at start-up, which flips the picture to white
  on black.
- `attrrow` holds the same addresses plus `$8000`. That's where the Chroma 81
  looks for each row's colours, because it takes a byte's colour from the
  address it was run at. Giving each row its own buffer gives the picture one
  colour per 8×8 cell.

### Why the timing matters

- **Every line takes exactly 207 T-states.** That's 40 for the row code, 141
  for the buffer and 26 for the step to the next line. 207 is the length of one
  TV scan line on the ZX81. Lose or gain a single T-state and the picture
  slants.
- **Moving to the next row costs nothing extra.** When the low byte of the line
  address wraps from 224 back to 0, the jump back isn't taken and the program
  runs straight on into the next row's code. That takes exactly as long as the
  jump would have, so the line after a row change is still 207 T-states.
- **The start-up delay is tuned.** It makes the first pixel appear 174
  T-states after the ROM hands over, which centres the picture on the screen.
- **Each buffer ends with `jp (hl)`.** A normal jump would read its target
  address from memory above `$C000`. On a Chroma 81 that memory is its colour
  RAM, so the jump would go wrong.

| Part of each line | Instructions                                                          | T-states |
|-------------------|-----------------------------------------------------------------------|---------:|
| Row code          | `ld a,page` 7, `ld i,a` 9, `ld hl,bkNN` 10, `ld a,e` 4, `jp lbNN+$8000` 10 | 40 |
| Line buffer       | `ld r,a` 9, 32 display bytes 128, `jp (hl)` 4                         | 141 |
| Step to next line | `ld a,e` 4, `add a,c` 4, `ld e,a` 4, `nop` 4, `jp nc,rowNN` 10        | 26 |
| **Total**         |                                                                       | **207** |

`drvtime.py` checks all of this in the test harness. It should report 174
T-states to the first pixel, 207 per line and 4 per byte:

```
python3 drvtime.py            # mono
python3 drvtime.py --chroma   # Chroma 81
```

## 4. Assembles and packages

`build.py` writes the generated source to `xmas.asm` in this order:

1. the layout constants
2. the whole of `core.asm`
3. the graphics data
4. the generated driver
5. the 256-byte-aligned tables

It then runs `zasm.py` to assemble everything at address 16514, which produces
`xmas.bin`, the listing `xmas.lst` and the symbol table `xmas.sym`.

Finally `make_p()` builds the ZX81 program file:

- **Line 1:** a REM line holding all the machine code, so the code starts at
  16514.
- **Line 10:** the copyright REM.
- **Line 20:** `RAND USR VAL "16514"`, which starts the code.
- **System variables:** set so that the program runs as soon as it has loaded.

The result is saved as `xmas.p`.
