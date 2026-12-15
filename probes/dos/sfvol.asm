; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfvol -- M2 (2026-12-15): which FCB bytes make an all-'?' SFIRST return the disk's volume label. Microsoft's bare
; DIR's SFIRST returns an entry before LIST that it does not show; on the test disk directory slot 0 is a volume label
; (host-side: m2_sfall.sh's note), and an all-'?' search with the extent 0 and the drive 0 skips it (m2_sfall).
; For each (drive byte, byte 12, byte 13, byte 14) in the table: SFIRST, then A, the attribute (DMA +12) and the
; size's low byte (DMA +29) -- no name, no other byte. Run by probes/dos/runs/m2_sfvol.sh.

        org 0100h

        ld de,8000h
        ld c,1Ah
        call 5
        ld hl,tab
one:    ld a,(hl)
        cp 0AAh
        ret z
        ld (sfcb),a
        inc hl
        ld de,sfcb+12
        ld bc,3
        ldir
        push hl
        ld hl,sfcb+15           ; the rest of the FCB zero
        ld b,22
z1:     ld (hl),0
        inc hl
        djnz z1
        ld hl,sfcb
        ld a,(hl)
        call hexa
        ld a,(sfcb+12)
        call hexa
        ld a,(sfcb+13)
        call hexa
        ld a,(sfcb+14)
        call hexa
        ld a,':'
        call pch
        ld de,sfcb
        ld c,11h
        call 5
        call hexa
        ld a,' '
        call pch
        ld a,(800Ch)
        call hexa
        ld a,' '
        call pch
        ld a,(801Dh)
        call hexa
        call crlf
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
pch:    ld e,a
        ld c,2
        jp 5
crlf:   ld a,13
        call pch
        ld a,10
        jr pch

tab:    db 0, 0, 0, 0
        db 1, 0, 0, 0
        db 0, 8, 0, 0
        db 0, 28h, 0, 0
        db 0, 0FFh, 0, 0
        db 0, 0, 3Fh, 0
        db 0, 0, 0, 3Fh
        db 0, 0, 20h, 20h
        db 0, 20h, 0, 0
        db 0AAh
sfcb:   db 0, "???????????"
        ds 25
