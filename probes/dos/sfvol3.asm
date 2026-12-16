; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfvol3 -- M2 (2026-12-15): SFIRST on the FCB COMMAND.COM parsed for this program, as handed over ($005C, its
; input: program-environment.md), untouched. Prints SFIRST's A, the entry's name byte and attribute (DMA +1, +12),
; then the 36 bytes $005C-$007F as they were before the call (its own copy). Only its own memory and its own
; page-0 input. Run by probes/dos/runs/m2_volume3.sh.

        org 0100h

        ld hl,005Ch
        ld de,save
        ld bc,36
        ldir
        ld de,8000h
        ld c,1Ah
        call 5
        ld de,005Ch
        ld c,11h
        call 5
        call hexa
        ld a,' '
        call pch
        ld a,(8001h)
        call pch
        ld a,(800Ch)
        call hexa
        call crlf
        ld hl,save
        ld b,36
dmp:    ld a,(hl)
        inc hl
        push hl
        push bc
        call hexa
        pop bc
        pop hl
        ld a,b
        cp 19
        call z,crlf
        djnz dmp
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
        jr c,pch
        add a,7
pch:    push bc
        push hl
        ld e,a
        ld c,2
        call 5
        pop hl
        pop bc
        ret
crlf:   ld a,13
        call pch
        ld a,10
        jr pch

save:   ds 36
