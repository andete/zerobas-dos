; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; regshell -- D-P0SURFACE, contract D: register OUR resident block the way COMMAND.COM registers its own.
;
; COMMAND.COM writes MSXDOS.SYS's cells $D613/14 (start of the checksummed area), $D615/16 (its length) and $D617/18
; (the checksum); after a program's RET, MSXDOS.SYS checks the area and re-enters COMMAND.COM, or reloads it
; (docs/phase0-surface.md, measured by effect). This program copies a small resident routine of ours to $B000,
; registers it with a checksum computed by algorithm ALG (regshell_v.inc), and returns. If MSXDOS.SYS accepts it,
; where it re-enters shows: the routine at $B000 prints "R" and spins; any other entry is recorded by the tracer.
;   ALG 1: 16-bit sum of the bytes   2: 8-bit sum (high byte 0)   3: 16-bit sum of little-endian words
;   ALG 4: XOR of the bytes (high byte 0)   5: the 16-bit sum, negated
;   ALG 6: the word sum + 1 (only the low byte wrong)   7: the word sum + 100h (only the high byte wrong) -- which
;   bytes of the sum MSXDOS.SYS compares (review pass 1, 2026-12-14)

        include "regshell_v.inc"

    ifdef RESAT
RESADR  equ RESAT               ; regshell_v.inc may set RESAT (the block's address) and PADB (bytes of padding, even)
    else
RESADR  equ 0B000h
    endif
    ifndef PADB
PADB    equ 0
    endif
    ifndef PADFILL
PADFILL equ 0E5h               ; the padding's byte
    endif

        org 0100h

start:  ld hl,resblk
        ld de,RESADR
        ld bc,reslen
        ldir
        ld hl,RESADR
        ld bc,reslen
        ld de,0
    if ALG EQ 3 OR ALG EQ 6 OR ALG EQ 7
wsum:   ld a,(hl)
        add a,e
        ld e,a
        inc hl
        ld a,(hl)
        adc a,d
        ld d,a
        inc hl
        dec bc
        dec bc
        ld a,b
        or c
        jr nz,wsum
    else
bsum:   ld a,(hl)
      if ALG EQ 4
        xor e
        ld e,a
      else
        add a,e
        ld e,a
        if ALG NE 2
        jr nc,bsum1
        inc d
        endif
      endif
bsum1:  inc hl
        dec bc
        ld a,b
        or c
        jr nz,bsum
    endif
    if ALG EQ 6
        inc de
    endif
    if ALG EQ 7
        inc d
    endif
    if ALG EQ 5
        xor a
        sub e
        ld e,a
        ld a,0
        sbc a,d
        ld d,a
    endif
        ld (0D617h),de
        ld hl,RESADR
        ld (0D613h),hl
        ld hl,reslen/2          ; the length cell counts WORDS: 14 registered made MSXDOS.SYS read 28 bytes (run 1)
        ld (0D615h),hl
        ret

; the resident routine, run at $B000 if MSXDOS.SYS enters there: print "R", then stay
resblk: ld e,'R'
        ld c,2
        call 0005h
        jr $
        db "OURS!"              ; pads the block to an even length (14 bytes: the word sum steps by 2)
        ds PADB, PADFILL
    ifdef PADW
        dw PADW                 ; one extra word: moves the sum without changing the length much
    endif
reslen  equ $ - resblk

        end start
