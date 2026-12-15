; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfdump -- M2 slice 1 (DIR): what SFIRST (11h) puts in the DMA, past the first 13 bytes zerobas measured. Makes a file
; of its own, SFDUMP.DAT (one record, stamped by the clock on a machine with one), closes it, then SFIRSTs it with
; the DMA at $8000 pre-filled with E5h and prints the DMA's first 40 bytes as hex, 8 a row, before (the control) and
; after; then A of SFIRST.
; Only its own file and memory. Run by probes/dos/runs/m2_sfdump.sh.

        org 0100h

        ld de,fcb               ; FMAKE SFDUMP.DAT, one record, FCLOSE
        ld c,16h
        call 5
        ld de,8000h
        ld c,1Ah
        call 5
        ld de,fcb
        ld c,15h
        call 5
        ld de,fcb
        ld c,10h
        call 5
        ld hl,8000h             ; the DMA filled with E5h
        ld de,8001h
        ld bc,63
        ld (hl),0E5h
        ldir
        call dump               ; the DMA before: E5h (the control)
        ld hl,name              ; a fresh FCB for the search
        ld de,sfcb
        ld bc,12
        ldir
        ld de,sfcb
        ld c,11h
        call 5
        ld (sres),a
        call dump
        ld a,(sres)
        call hexa
        jp crlf

dump:   ld hl,8000h
        ld b,5
row:    push bc
        ld b,8
col:    ld a,(hl)
        inc hl
        push hl
        push bc
        call hexa
        pop bc
        pop hl
        djnz col
        push hl
        call crlf               ; (the BDOS call does not keep HL)
        pop hl
        pop bc
        djnz row
        jp crlf

hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,nib2
        add a,7
nib2:   ld e,a
        ld c,2
        jp 5
crlf:   ld e,13
        ld c,2
        call 5
        ld e,10
        ld c,2
        jp 5

name:   db 0, "SFDUMP  DAT"
fcb:    db 0, "SFDUMP  DAT"
        ds 25
sfcb:   ds 37
sres:   db 0
