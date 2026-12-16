; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfvol4 -- M2 (2026-12-15): SFIRST, then SNEXT until none, on an extended FCB as MS-DOS documents one: FFh, five
; bytes 0, the attribute, then the FCB (drive 0, 11 '?'). For attributes 00h, 08h, 02h, 04h, 16h each line: the
; attribute, then per entry its name byte and attribute (DMA +1, +12) -- and the same with the entry read at DMA +8. Prints SFIRST's A, the entry's name byte and attribute (DMA +1, +12),
; then the 36 bytes $005C-$007F as they were before the call (its own copy). Only its own memory and its own
; page-0 input. Run by probes/dos/runs/m2_volume3.sh.

        org 0100h

        ld de,8000h
        ld c,1Ah
        call 5
        ld hl,atab
one:    ld a,(hl)
        cp 0AAh
        ret z
        inc hl
        push hl
        ld (xfcb+6),a
        call hexa
        ld a,':'
        call pch
        ld de,xfcb
        ld c,11h
nxt:    call 5
        inc a
        jr z,done
        ld a,' '
        call pch
        ld hl,8000h
        ld b,16
dm:     ld a,(hl)
        inc hl
        push bc
        push hl
        call hexa
        pop hl
        pop bc
        djnz dm
        ld de,xfcb
        ld c,12h
        jr nxt
done:   call crlf
        pop hl
        jr one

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

atab:   db 0, 8, 2, 16h, 0AAh
xfcb:   db 0FFh, 0, 0, 0, 0, 0, 0, 0, "???????????"
        ds 25
