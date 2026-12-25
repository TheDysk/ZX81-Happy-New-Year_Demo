; ============================================================
;  HAPPY NEW YEAR  -  ZX81 WRX hi-res firework demo
;
;  Needs: ZX81, 16K RAM that supports WRX hi-res, SLOW mode.
;  Uses:  Chroma 81 colour (attribute mode) when it is found.
;  Keys:  SPACE (BREAK) returns to BASIC.
;
;  Assemble:  pasmo --bin NewYear.asm NewYear.P
; ============================================================

; ---- memory map (everything above the program is made at run time)
DISP	equ $4E00		; generated display code, 192 unrolled lines
YLO	equ $5600		; line address, low byte   (+$C0: dot shapes)
YHI	equ $5700		; line address, high byte
ALO	equ $5800		; attribute address, low byte
AHI	equ $5900		; attribute address, high byte
LBUF	equ $5A00		; 24 line buffers, 64 bytes apart
HFILE	equ $6000		; 6144 byte hi-res screen
SPARKS	equ $7800		; 4 fireworks x 24 sparks x 16 bytes
RECS	equ 24
RECLEN	equ 16
SLOTLEN	equ RECS*RECLEN

TEST	equ 0			; 1 = count steps, for timing
HDELAY	equ 7			; horizontal position of the picture
FRAMES	equ $4034
CHROMA	equ $7FEF		; Chroma 81 control port

	org $4009

; ---- system variables, as saved in a .P file
	defb 0			; VERSN
	defw 2			; E_PPC
	defw DFILE		; D_FILE
	defw DFILE+1		; DF_CC
	defw VARS		; VARS
	defw 0			; DEST
	defw ELINE		; E_LINE
	defw ELINE+4		; CH_ADD
	defw 0			; X_PTR
	defw ELINE+5		; STKBOT
	defw ELINE+5		; STKEND
	defb 0			; BERG
	defw $405D		; MEM
	defb 0
	defb 2			; DF_SZ
	defw 2			; S_TOP
	defw $FFFF		; LAST_K
	defb $FF		; DEBOUNCE
	defb 55			; MARGIN
	defw LINE2		; NXTLIN: run line 2 after loading
	defw 0			; OLDPPC
	defb 0			; FLAGX
	defw 0			; STRLEN
	defw $0C8D		; T_ADDR
	defw 0			; SEED
	defw $FFFF		; FRAMES
	defw 0			; COORDS
	defb $BC		; PR_CC
	defw $1821		; S_POSN
	defb $40		; CDFLAG: SLOW
	defs 32
	defb $76		; PRBUFF
	defs 30			; MEMBOT
	defw 0

; ---- 1 REM (machine code)
LINE1	defb 0,1
	defw LINE2-LINE1-4
	defb $EA

; ============================================================
;  Set up
; ============================================================
START	call $0F2B		; make sure of SLOW mode

	ld hl,(FRAMES)		; seed the random numbers
	ld a,r
	xor l
	ld l,a
	or h
	jr nz,SEEDOK
	inc l
SEEDOK	ld (RSEED),hl

; ---- is there a Chroma 81 with colour switched on?
	xor a
	ld (HASCOL),a
	ld bc,CHROMA
	in a,(c)
	and $20			; bit 5 low = colour available
	jr nz,NOCHR
	ld hl,$5C00		; confirm there is separate RAM at $C000 up
	ld (hl),l		; (and not just an echo of the 16K)
	ld a,$A5
	ld ($DC00),a
	cp (hl)
	jr z,NOCHR
	ld hl,$DC00
	cp (hl)
	jr nz,NOCHR
	ld a,1
	ld (HASCOL),a
NOCHR

; ---- unpack the lettering: 0,n = run of n zeros, each line is
;      then XORed with the line above
	ld hl,PACKED
	ld de,HFILE
UNPACK	ld a,(hl)
	inc hl
	or a
	jr nz,UPONE
	ld b,(hl)
	inc hl
UPZERO	ld (de),a
	inc de
	djnz UPZERO
	jr UPNEXT
UPONE	ld (de),a
	inc de
UPNEXT	ld a,d
	cp HFILE/256+24
	jr nz,UNPACK

	ld hl,HFILE
	ld de,HFILE+32
UNXOR	ld a,(de)
	xor (hl)
	ld (de),a
	inc hl
	inc de
	ld a,d
	cp HFILE/256+24
	jr nz,UNXOR

; ---- line address tables
	ld de,HFILE
	ld bc,0			; C = pixel line
MKTAB	ld h,YLO/256
	ld l,c
	ld (hl),e
	inc h
	ld (hl),d
	inc h
	ld a,c			; character row = line / 8
	rrca
	rrca
	rrca
	and 31
	ld b,a
	rrca
	rrca
	and $C0			; row * 64, low byte
	add a,2			; skip the LD R,A at the front
	ld (hl),a
	inc h
	ld a,b
	rrca
	rrca
	and 7
	add a,LBUF/256
	ld (hl),a
	ld hl,32
	add hl,de
	ex de,hl
	inc c
	ld a,c
	cp 192
	jr nz,MKTAB

	ld hl,SHAPES		; dot shapes go in the spare end of the page
	ld de,YLO+$C0
	ld bc,16
	ldir

; ---- line buffers:  LD R,A / 32 x "character" / RET NZ
;      The characters are 0 for colour (paper comes from the
;      attributes) or $80, inverse, for white-on-black without it.
	ld hl,LBUF
	ld c,24
MKLBUF	ld (hl),$ED
	inc hl
	ld (hl),$4F
	inc hl
	ld b,32
	ld a,(HASCOL)
	or a
	jr nz,MKLB1
	ld a,$80
	jr MKLB2
MKLB1	xor a
MKLB2	ld (hl),a
	inc hl
	djnz MKLB2
	ld (hl),$C0
	ld de,30
	add hl,de
	dec c
	jr nz,MKLBUF

; ---- find the cells holding lettering. Bit 0 of the line buffer
;      character is ignored by WRX, so it marks them as protected.
	ld c,0			; C = pixel line at top of row
MKROW	ld b,0			; B = column
MKCELL	ld h,YLO/256
	ld l,c
	ld a,(hl)
	inc h
	ld d,(hl)
	or b
	ld e,a			; DE = screen address
	inc h
	ld a,(hl)
	inc h
	ld h,(hl)
	add a,b
	ld l,a			; HL = cell
	push hl
	push bc
	ld hl,32
	ex de,hl
	ld b,8
	xor a
MKINK	or (hl)
	add hl,de
	djnz MKINK
	pop bc
	pop hl
	ld e,7+8		; empty cells: bright white ink
	or a
	jr z,MKCOL
	set 0,(hl)
	push hl
	ld hl,COLTAB
	ld a,c
	cp SPLIT*8
	jr c,MKTOP
	ld hl,COLTAB+32
MKTOP	ld e,b
	ld d,0
	add hl,de
	ld e,(hl)
	pop hl
MKCOL	ld a,(HASCOL)
	or a
	jr z,MKNEXT
	set 7,h
	ld (hl),e
MKNEXT	inc b
	ld a,b
	cp 32
	jr nz,MKCELL
	ld a,c
	add a,8
	ld c,a
	cp 192
	jr nz,MKROW

; ---- write the display code: 192 copies of
;      LD A,H / LD I,A / LD A,L / CALL buffer+$8000 / ADD HL,DE / delay
	ld hl,DISP
	ld c,0
MKDISP	push bc
	ld de,LINECODE
	ld b,10
MKD1	ld a,(de)
	ld (hl),a
	inc de
	inc hl
	djnz MKD1
	pop bc
	push hl
	ld h,ALO/256
	ld l,c
	ld e,(hl)
	dec e
	dec e
	inc h
	ld d,(hl)
	set 7,d			; run it in the echo so it makes video
	pop hl
	push hl
	dec hl
	dec hl
	dec hl
	dec hl
	ld (hl),d
	dec hl
	ld (hl),e
	pop hl
	inc c
	ld a,c
	cp 192
	jr nz,MKDISP
	ld (hl),$C3
	inc hl
	ld (hl),low HREND
	inc hl
	ld (hl),high HREND

; ---- set up plot routine for colour or not
	ld hl,$18+256*(NOCOL-PCOL-2)	; JR NOCOL
	ld a,(HASCOL)
	or a
	jr z,SETPL
	ld hl,0			; two NOPs
SETPL	ld (PCOL),hl

; ---- four fireworks, staggered starts
	ld hl,SPARKS
	ld de,SPARKS+1
	ld bc,4*SLOTLEN-1
	ld (hl),0
	ldir
	ld hl,SLOTINI
	ld de,SLOT0
	ld bc,32
	ldir

; ---- switch the hi-res display on just after a frame
	call SYNC
	ld ix,HR
	ld a,(HASCOL)
	or a
	jr z,GO
	ld bc,CHROMA
	ld a,$30		; colour on, attribute mode, black border
	out (c),a
GO	ld a,(FRAMES)
	ld (LASTF),a

; ============================================================
;  Main loop
; ============================================================
MAIN
	if TEST
	ld hl,(STEPS)
	inc hl
	ld (STEPS),hl
	endif
	ld hl,SLOT0
	call STEP
	ld hl,SLOT1
	call STEP
	ld hl,SLOT2
	call STEP
	ld hl,SLOT3
	call STEP
WAIT	ld a,(FRAMES)		; no faster than one step per 2 frames
	ld b,a
	ld a,(LASTF)
	sub b
	cp 2
	jr c,WAIT
	ld a,b
	ld (LASTF),a
	call $0F46		; ROM: carry clear if BREAK pressed
	jr c,MAIN

; ---- back to BASIC
	call SYNC
	ld ix,$0281		; normal ROM display
	ld a,$1E
	ld i,a
	ld a,(HASCOL)
	or a
	jr z,QUIT
	ld bc,CHROMA
	ld a,$0F		; colour off, white border
	out (c),a
QUIT	jp $0A2A		; CLS and return

SYNC	ld hl,FRAMES
	ld a,(hl)
SYNC1	cp (hl)
	jr z,SYNC1
	ret

; ============================================================
;  WRX display, entered through IX in place of the ROM's
; ============================================================
HR	ld b,HDELAY		; line up with the TV line
HR1	djnz HR1
	or $FF			; gives NZ for the RET NZ in the buffers
	ld hl,HFILE
	ld de,32
	jp DISP
HREND	call $0292		; bottom border, back to the main program
	call $0220		; keyboard, frame sync, top border
	ld ix,HR
	jp $02A4

LINECODE ld a,h			; 4   one line = 207 T-states
	ld i,a			; 9
	ld a,l			; 4
	call 0			; 17 + 148 in the buffer
	add hl,de		; 11
	ld a,(de)		; 7   padding
	ld a,(de)		; 7

; ============================================================
;  One step of one firework. HL = its 8 byte state
; ============================================================
STEP	push hl
	ld de,STATE
	ld bc,8
	ldir
	call DOSTEP
	pop de
	ld hl,STATE
	ld bc,8
	ldir
	ret

DOSTEP	ld a,(STATE)
	or a
	jr z,IDLE
	dec a
	jp z,ROCKET
	jp BURST

; ---- waiting on the ground
IDLE	ld hl,TIME
	dec (hl)
	ret nz
	inc a
	ld (STATE),a		; launch, TIME is 0
	ld hl,(BASE)		; nothing drawn yet: 2 blank notes a record
	ld de,HFILE
	ld b,RECS*4
CLRREC	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),0
	inc hl
	ld (hl),0
	inc hl
	djnz CLRREC
	call RND		; start at x = 48..206
	and 127
	add a,48
	ld b,a
	call RND
	and 31
	add a,b
	ld b,a
	call RND		; drift 0..31/256, towards the middle
	and 31
	ld e,a
	ld d,0
	ld a,b
	cp 128
	jr c,DRIFT
	ld a,e
	cpl
	ld e,a
	dec d
DRIFT	ld a,b
	ld hl,(BASE)
	ld bc,8
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),0
	inc hl
	ld (hl),a
	inc hl
	push hl
	call RND		; climb speed 3.6 to 4.6 dots a step
	ld e,a
	ld d,0
	ld hl,-1178
	add hl,de
	ex de,hl
	pop hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),0
	inc hl
	ld (hl),190
	ret

; ---- climbing. The first 6 records are a ring of trail blobs
ROCKET	ld a,(TIME)
	inc a
	cp 6
	jr c,RK1
	xor a
RK1	ld (TIME),a
	call RECADR
	push hl
	call ERASE		; oldest trail blob goes
	ld a,16
	ld (GRAV+1),a
	ld hl,(BASE)
	ld de,8
	add hl,de
	call MOVE
	ld a,$C0		; 2x2 blobs
	ld (MASKOF+1),a
	ld a,$FE
	ld (YALIGN+1),a
	ld a,$FF
	ld (ROW2+1),a
	ld a,6+8		; bright yellow trail
	ld (PINK+1),a
	ld a,d
	pop hl
	call PLOT
	ld hl,(BASE)		; slow enough yet?
	ld de,12
	add hl,de
	ld a,(hl)
	inc hl
	ld b,(hl)
	inc b
	jr z,RK2
	ret m			; still quick
	jr EXPLODE
RK2	cp $80
	ret c

; ---- bang
EXPLODE	ld b,6
	call ERASEB
	ld a,2
	ld (STATE),a
	xor a
	ld (TIME),a
	call RND		; two colours
	call PICKCOL
	ld (COL1),a
	call RND
	call PICKCOL
	ld (COL2),a
	call RND		; and one of 8 shapes
	and 7
	ld hl,PATTERNS
	ld de,48
	jr z,EX2
	ld b,a
EX1	add hl,de
	djnz EX1
EX2	ld (PATPTR),hl
	ld hl,(BASE)
	ld de,11
	add hl,de
	ld a,(hl)
	ld (BURSTX+1),a
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	ld (BURSTY+1),a
	ld hl,(BASE)
	ld b,RECS
EX3	push bc
	ld bc,8
	add hl,bc
	call GETVEL
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),$80
	inc hl
BURSTX	ld (hl),0
	inc hl
	call GETVEL
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),$80
	inc hl
BURSTY	ld (hl),0
	inc hl
	pop bc
	djnz EX3
	ret

GETVEL	push hl			; DE = next pattern byte * 8
	ld hl,(PATPTR)
	ld a,(hl)
	inc hl
	ld (PATPTR),hl
	ld l,a
	add a,a
	sbc a,a
	ld h,a
	add hl,hl
	add hl,hl
	add hl,hl
	ex de,hl
	pop hl
	ret

PICKCOL	and 7			; random byte -> offset in the fade table
	cp 6
	jr c,PC1
	sub 5
PC1	add a,a
	add a,a
	ret

; ---- sparks flying
BURST	ld hl,TIME
	inc (hl)
	ld a,(hl)
	cp ENDTIME
	jr c,BU1
	ld b,RECS		; all gone out
	call ERASEB
	xor a
	ld (STATE),a
	call RND
	and 31
	add a,3
	ld (TIME),a		; short pause before the next
	ret
BU1	ld c,a
	and 1			; swap notes each step, so every spark
	add a,a			; shows its last two positions as a tail
	add a,a
	ld (GENOFF+1),a
	ld hl,PHASES-4		; find the current stage of the fade
	ld de,4
BU2	add hl,de
	ld a,(hl)
	cp c
	jr c,BU2
	inc hl
	ld a,(hl)
	ld (MASKOF+1),a
	ld b,$FF
	and 8			; single dots: no second line
	jr z,BU3
	inc b
BU3	ld a,b
	ld (ROW2+1),a
	and 1
	xor $FF			; blobs sit on even lines
	ld (YALIGN+1),a
	inc hl
	ld a,(hl)
	ld (CHANCE+1),a
	inc a
	ld a,SPDRAW-GATE-2	; jump past the random test
	jr z,BU4
	xor a
BU4	ld (GATE+1),a
	inc hl
	ld a,(hl)
	ld (STAGE),a
	ld a,10
	ld (GRAV+1),a

	ld a,c			; air drag, every 4th step
	and 3
	call z,DRAG

	ld hl,(BASE)
	ld a,(COL1)
	call HALF
	ld a,(COL2)
HALF	push hl			; 12 sparks in one colour
	ld hl,(STAGE)
	add a,l
	ld e,a
	ld d,0
	ld hl,FADE
	add hl,de
	ld a,(hl)
	ld (PINK+1),a
	pop hl
	ld b,RECS/2
SPARK	push bc
	ld a,l			; records are 16-aligned
GENOFF	or 0			; use the older of the two notes
	ld l,a
	push hl
	call ERASE
	ld a,l
	dec a
	and $F0
	or 8
	ld l,a			; HL = speeds and position
	call MOVE
GATE	jr SPDRAW		; displacement changed above
	ld a,(RSEED2)		; twinkle out at random
	ld h,a
	add a,a
	add a,a
	add a,h
	add a,57
	ld (RSEED2),a
CHANCE	cp 0
	jr c,SPDRAW
	ld d,255		; not drawn
SPDRAW	ld a,d
	pop hl
	call PLOT
	ld a,l
	or 15
	ld l,a
	inc hl			; next record
	pop bc
	djnz SPARK
	ret

; ---- slow every spark by a quarter
DRAG	ld hl,(BASE)
	ld b,RECS
DR1	push bc
	ld bc,8
	add hl,bc
	call DRAG1		; x speed
	ld bc,4
	add hl,bc
	call DRAG1		; y speed
	ld bc,4
	add hl,bc
	pop bc
	djnz DR1
	ret
DRAG1	ld e,(hl)
	inc hl
	ld d,(hl)
	ld b,d
	ld c,e
	sra d
	rr e
	sra d
	rr e
	ld a,c
	sub e
	ld c,a
	ld a,b
	sbc a,d
	ld (hl),a
	dec hl
	ld (hl),c
	ret

; ============================================================
;  Spark routines. A record is
;   0 note A: screen address, dots drawn on line 1, on line 2
;   4 note B: the same for the step before
;   8 x speed  10 x  12 y speed  14 y      (all 8.8 fixed point)
; ============================================================
RECADR	ld hl,(BASE)		; HL = record A
	or a
	ret z
	ld b,a
	ld de,RECLEN
RA1	add hl,de
	djnz RA1
	ret

; ---- move a spark. HL = record+8, returns E = x, D = A = y,
;      HL = next record
MOVE	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ld a,(hl)
	add a,c
	ld (hl),a
	inc hl
	ld a,(hl)
	adc a,b
	ld (hl),a
	ld e,a
	inc hl
	ld a,(hl)
GRAV	add a,0
	ld (hl),a
	ld c,a
	inc hl
	ld a,(hl)
	adc a,0
	ld (hl),a
	ld b,a
	inc hl
	ld a,(hl)
	add a,c
	ld (hl),a
	inc hl
	ld a,(hl)
	adc a,b
	ld (hl),a
	ld d,a
	inc hl
	ret

; ---- remove only the dots noted as drawn. HL = note,
;      returns HL = note+4
ERASE	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ld a,(bc)
	xor (hl)
	ld (bc),a
	inc hl
	ld a,(hl)
	or a
	jr z,ER1
	ld a,c
	add a,32
	ld c,a
	jr nc,ER2
	inc b
ER2	ld a,(bc)
	xor (hl)
	ld (bc),a
ER1	inc hl
	ret

ERASEB	ld hl,(BASE)		; erase B records and forget them
EB1	push bc
	push hl
	call EB2
	call EB2
	pop hl
	ld bc,RECLEN
	add hl,bc
	pop bc
	djnz EB1
	ret
EB2	call ERASE
	dec hl
	ld (hl),0
	dec hl
	ld (hl),0
	inc hl
	inc hl
	ret

; ---- draw a spark. E = x, A = y, HL = note.
;      Only dots that are still blank are set, and only those are
;      noted, so the lettering is never touched.
PLOT	cp 192
	jr nc,PLOFF
YALIGN	and $FE
	push hl
	ld l,a
	ld h,YLO/256
	ld c,(hl)
	inc h
	ld b,(hl)
	ld a,e
	rrca
	rrca
	rrca
	and 31
	ld d,a			; D = column
	or c
	ld c,a			; BC = screen address
PCOL	jr NOCOL		; becomes NOPs with a Chroma 81
	inc h
	ld a,(hl)
	add a,d
	inc h
	ld h,(hl)
	ld l,a
	bit 0,(hl)		; lettering keeps its own colour
	jr nz,NOCOL
	set 7,h
PINK	ld (hl),0
NOCOL	ld a,e
	and 7
MASKOF	or $C0
	ld l,a
	ld h,YLO/256
	ld e,(hl)		; E = dots wanted
	ld a,(bc)
	ld l,a
	cpl
	and e
	ld d,a			; D = the ones that are blank now
	xor l
	ld (bc),a
	pop hl
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),d
	inc hl
ROW2	ld a,$FF		; second line, or 0 for none
	and e
	ld (hl),a
	ret z
	ld e,a
	ld a,c
	add a,32
	ld c,a
	jr nc,PL1
	inc b
PL1	ld a,(bc)
	ld d,a
	cpl
	and e
	ld (hl),a
	xor d
	ld (bc),a
	ret
PLOFF	inc hl
	inc hl
	ld (hl),0
	inc hl
	ld (hl),0
	ret

; ---- 16 bit xorshift, result in A. Uses HL
RND	ld hl,(RSEED)
	ld a,h
	rra
	ld a,l
	rra
	xor h
	ld h,a
	ld a,l
	rra
	ld a,h
	rra
	xor l
	ld l,a
	xor h
	ld h,a
	ld (RSEED),hl
	ret

; ============================================================
;  Data
; ============================================================
; shapes: 2-dot blobs for x&7, then single dots
SHAPES	defb $C0,$C0,$30,$30,$0C,$0C,$03,$03
	defb $80,$40,$20,$10,$08,$04,$02,$01

; stages: last step, shape, chance of being drawn, colour stage
PHASES	defb 3,$C0,255,0
	defb 24,$C0,255,1
	defb 30,$C0,210,1
	defb 38,$C8,255,2
	defb 44,$C8,190,2
	defb 50,$C8,130,3
	defb 56,$C8,60,3
	defb 255,$C8,25,3
ENDTIME	equ 60

; colours: flash, bright, normal, last glow (GRB, +8 = bright)
FADE	defb 15,8+6,6,2		; gold
	defb 15,8+2,2,2		; red
	defb 15,8+4,4,4		; green
	defb 15,8+5,5,1		; cyan
	defb 15,8+3,3,1		; magenta
	defb 15,8+7,7,5		; silver

SLOTINI	defb 0,2,0,0
	defw SPARKS
	defb 0,0
	defb 0,30,0,0
	defw SPARKS+SLOTLEN
	defb 0,0
	defb 0,62,0,0
	defw SPARKS+2*SLOTLEN
	defb 0,0
	defb 0,90,0,0
	defw SPARKS+3*SLOTLEN
	defb 0,0

PACKED:
	defb 0,255,0,255,0,255,0,255,0,255,0,231,1,255,128,0
	defb 1,63,224,0,30,64,16,0,255,0,2,15,252,31,252,15
	defb 252,15,248,0,1,1,255,129,255,0,2,255,240,0,1,31
	defb 252,0,12,48,3,0,4,48,7,0,3,6,0,1,224,0
	defb 18,192,0,1,128,0,3,192,0,1,128,0,2,24,0,1
	defb 16,0,1,128,0,2,32,0,12,1,0,2,64,0,2,1
	defb 0,2,64,0,2,32,0,1,8,0,2,8,0,2,4,0
	defb 11,2,0,2,32,0,2,2,0,2,32,0,2,64,0,1
	defb 4,0,1,64,0,15,4,0,8,16,0,4,2,0,2,4
	defb 0,1,64,8,0,11,8,0,8,8,0,4,1,0,1,32
	defb 0,35,16,0,7,127,255,128,0,1,16,0,8,4,0,5
	defb 128,0,1,2,0,1,128,0,14,254,0,4,63,128,0,3
	defb 7,240,0,2,16,0,16,1,1,128,0,3,64,64,2,0
	defb 2,8,8,0,1,64,0,4,32,0,11,32,2,0,1,64
	defb 0,3,128,32,0,3,16,4,0,2,8,1,1,0,14,4
	defb 0,4,1,0,1,16,0,3,32,2,0,6,64,0,14,32
	defb 0,12,4,0,1,2,0,19,2,0,1,8,0,3,64,1
	defb 0,4,128,0,1,128,0,12,8,0,7,1,0,5,32,0
	defb 32,2,0,1,68,0,9,127,255,128,0,20,1,0,28,1
	defb 0,16,8,0,16,40,2,0,18,2,0,1,8,1,0,2
	defb 64,1,0,1,32,0,19,32,0,13,128,16,0,14,4,0
	defb 4,1,0,1,16,0,3,32,2,0,5,4,0,12,32,2
	defb 0,1,64,0,13,64,0,15,1,0,1,128,0,3,192,96
	defb 2,0,2,24,12,0,1,64,0,3,8,0,14,231,0,4
	defb 49,128,0,3,6,48,0,3,32,0,14,16,0,1,24,0
	defb 4,14,0,4,1,192,0,5,16,0,21,4,0,5,128,0
	defb 16,8,0,8,8,0,4,1,0,2,16,0,14,4,0,18
	defb 32,0,12,2,0,2,32,0,2,2,0,2,16,0,2,64
	defb 0,1,2,0,2,8,0,14,1,0,2,64,0,2,1,0
	defb 2,32,0,2,32,0,1,4,0,4,64,0,13,128,0,1
	defb 128,0,3,128,0,1,192,0,2,16,0,1,24,0,2,4
	defb 0,15,96,3,0,4,96,3,0,3,12,0,1,96,0,4
	defb 128,0,6,1,255,128,0,1,127,240,0,1,30,28,31,252
	defb 0,2,30,28,0,3,3,195,128,0,2,4,0,15,1,224
	defb 0,4,1,224,0,4,60,0,35,8,1,0,62,16,2,0
	defb 62,32,4,0,94,64,8,0,62,128,16,0,61,1,0,1
	defb 32,0,61,2,0,20,15,252,0,3,1,255,128,0,3,3
	defb 255,192,0,255,0,66,31,192,0,4,1,248,0,1,252,0
	defb 9,3,248,1,252,0,15,2,4,0,13,2,0,30,4,0
	defb 1,4,0,16,2,0,11,2,0,1,4,0,17,1,0,12
	defb 2,0,1,8,0,20,15,0,7,1,0,4,30,0,15,128
	defb 0,2,112,224,15,224,127,1,248,0,2,1,8,16,0,1
	defb 225,192,0,1,127,207,224,254,60,0,8,64,0,1,1,128
	defb 24,8,0,2,130,8,0,2,128,0,2,3,0,1,48,0
	defb 1,128,32,0,2,192,0,10,2,0,1,4,0,8,16,32
	defb 4,0,1,8,1,0,1,16,0,11,32,0,1,4,0,4
	defb 128,0,4,64,128,64,8,0,2,2,0,3,1,0,9,16
	defb 0,1,8,0,1,2,0,1,16,0,5,32,32,0,1,16
	defb 0,1,4,4,0,6,64,0,9,31,1,4,0,3,16,0
	defb 3,64,128,0,1,62,2,0,1,3,128,0,10,4,8,0
	defb 2,32,128,0,3,68,0,3,16,0,3,65,0,2,12,96
	defb 0,2,4,0,7,2,4,0,1,16,0,1,64,0,1,1
	defb 0,6,1,0,1,32,0,1,128,8,16,0,3,248,0,11
	defb 63,192,2,0,1,8,0,1,32,0,2,8,0,3,127,128
	defb 0,2,16,0,1,1,0,1,16,0,6,1,2,0,5,8
	defb 0,6,2,0,18,129,0,7,32,0,3,4,0,25,2,20
	defb 8,0,4,4,0,18,64,0,2,63,255,1,0,3,64,0
	defb 6,127,254,0,6,15,128,0,6,32,0,18,16,16,0,13
	defb 16,0,1,127,0,1,4,0,1,16,0,6,32,0,1,254
	defb 8,0,1,32,0,3,7,0,7,16,0,2,48,129,0,2
	defb 34,0,8,97,2,0,1,12,192,0,3,24,192,0,6,8
	defb 0,1,8,15,0,2,128,0,2,128,0,5,16,30,0,1
	defb 4,3,0,16,2,0,12,4,0,14,4,0,1,4,0,1
	defb 4,0,10,8,0,1,8,2,0,13,2,0,1,3,0,1
	defb 8,0,1,64,65,1,0,6,6,0,1,16,1,0,1,16
	defb 0,14,192,48,0,10,1,128,96,0,1,192,96,0,3,16
	defb 64,0,4,3,248,1,252,0,1,63,192,0,1,63,128,254
	defb 0,3,3,248,0,2,127,128,0,1,63,143,224,254,0,1
	defb 15,128,0,255,0,255,0,255,0,255,0,255,0,231
COLTAB:
	defb 15,15,10,10,10,10,10,10,14,14,14,14,14,12,12,12
	defb 12,12,13,13,13,13,13,13,11,11,11,11,11,15,15,15
	defb 15,15,14,14,14,14,12,12,12,13,13,13,13,13,15,11
	defb 11,11,11,10,10,10,14,14,14,14,12,12,15,15,15,15
PATTERNS:
	defb 96,0,83,48,48,83,0,96,208,83,173,48,160,0,173,208
	defb 208,173,0,160,48,173,83,208,48,13,35,35,13,48,243,48
	defb 221,35,208,13,208,243,221,221,243,208,13,208,35,221,48,243
	defb 90,0,78,45,45,78,0,90,211,78,178,45,166,0,178,211
	defb 211,178,0,166,45,178,78,211,87,23,64,64,23,87,233,87
	defb 192,64,169,23,169,233,192,192,233,169,23,169,64,192,87,233
	defb 77,11,64,48,41,80,238,74,197,57,191,28,185,253,207,216
	defb 232,189,29,166,52,185,72,238,26,7,22,17,9,39,244,46
	defb 237,26,206,18,209,255,240,243,243,229,14,207,14,233,23,245
	defb 85,10,82,48,37,70,245,90,211,52,177,45,190,237,192,216
	defb 235,165,5,181,42,212,84,231,45,5,22,19,18,46,251,38
	defb 219,35,228,6,206,250,235,237,243,219,18,201,29,220,22,244
	defb 89,7,69,49,21,65,255,66,198,76,186,20,190,239,206,209
	defb 215,179,19,185,48,195,55,227,53,17,29,26,5,23,246,42
	defb 227,43,213,17,226,254,217,230,246,233,5,221,20,238,21,250
	defb 0,164,22,225,87,228,36,12,54,74,0,38,202,74,220,12
	defb 169,228,234,225,11,195,55,226,62,248,45,43,27,56,229,56
	defb 211,43,194,248,201,226,245,195,16,0,248,14,248,242,16,0
	defb 0,229,1,222,11,206,31,193,56,194,78,210,86,234,78,5
	defb 56,30,31,52,11,72,1,86,0,92,255,86,245,72,225,52
	defb 200,30,178,5,170,234,178,210,200,194,225,193,245,206,255,222
	defb 96,0,48,83,208,83,160,0,208,173,48,173,72,0,36,62
	defb 220,62,184,0,220,194,36,194,48,0,24,42,232,42,208,0
	defb 232,214,24,214,24,0,12,21,244,21,232,0,244,235,12,235
SPLIT	equ 14

; ---- variables
	if TEST
STEPS	defw 0
	endif
HASCOL	defb 0
LASTF	defb 0
RSEED	defw 1
RSEED2	defb 1
PATPTR	defw 0
STAGE	defb 0,0
SLOT0	defs 8
SLOT1	defs 8
SLOT2	defs 8
SLOT3	defs 8
; working copy of a firework: 0 waiting, 1 climbing, 2 exploded
STATE	defb 0
TIME	defb 0
COL1	defb 0
COL2	defb 0
BASE	defw 0
	defw 0
	defb $76


; ---- 2 RAND USR 16514
LINE2	defb 0,2
	defw LINE2E-LINE2-4
	defb $F9,$D4,$1D,$22,$21,$1D,$20
	defb $7E,$8F,$01,$04,$00,$00
	defb $76
LINE2E
DFILE	defb $76,$76,$76,$76,$76,$76,$76,$76,$76,$76,$76,$76,$76
	defb $76,$76,$76,$76,$76,$76,$76,$76,$76,$76,$76,$76
VARS	defb $80
ELINE
	end
