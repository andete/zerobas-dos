; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfattr -- M2 (2026-12-16): what bit 7 of the FCB's drive byte does to SFIRST / SNEXT. Microsoft's DIR searches
; with the drive byte 80h (m2_volfcb) and gets the volume label; with 00h no search of ours does (m2_volume2-5).
; For each drive byte of the table: SFIRST, then SNEXT until none (FCB all '?', the rest 0), each entry as its first
; 40 bytes at the DMA (33 written, the rest left from before: the DMA is $8000, its own memory). Only its own memory. Run by probes/dos/runs/m2_sfattr.sh.

        org 0100h

        ld hl,8000h             ; the DMA area filled with EEh first: which bytes the ROM writes
        ld de,8001h
        ld bc,63
        ld (hl),0EEh
        ldir
        ld de,8000h
        ld c,1Ah
        call 5
        ld hl,tab
one:    ld a,(hl)
        cp 0AAh
        ret z
        inc hl
        push hl
        ld (sfcb),a
        call hexa
        ld a,':'
        call pch
        ld de,sfcb
        ld c,11h
nxt:    call 5
        inc a
        jr z,done
        call crlf
        ld a,' '
        call pch
        ld hl,8000h
        ld b,40
dm:     ld a,(hl)
        inc hl
        call hexa
        djnz dm
        ld de,sfcb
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

tab:    db 0, 80h, 81h, 0AAh
sfcb:   db 0, "???????????"
        ds 25
