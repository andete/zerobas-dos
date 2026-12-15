; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfall -- M2 (2026-12-15): which entries an all-'?' search returns first, and whether the FCB's extent byte (+12)
; changes that. Microsoft's COMMAND.COM's bare DIR /W and DIR /P do SFIRST and then SNEXT before printing the first
; name (LIST); ours, searching with the extent 0, gets LIST from SFIRST. Third: SFIRST with a blank name, then the
; name filled with '?' and SNEXT (Microsoft's FCB is $005C, parsed from "/W"). For extent 0 and extent '?': SFIRST
; then SNEXT up to 4 entries, each printed as A, the attribute byte (DMA +12) and the size's low byte (DMA +29) --
; no name, no other byte of the disk. Run by probes/dos/runs/m2_sfall.sh.

        org 0100h

        ld de,8000h
        ld c,1Ah
        call 5
        xor a
        call pass
        ld a,'?'
        call pass
        ld a,'B'                ; a blank name: SFIRST, then the name filled with '?' and SNEXT (the third pass)
        call pch
        call crlf
        ld hl,sfcb+1
        ld b,11
bl1:    ld (hl),' '
        inc hl
        djnz bl1
        xor a
        ld (sfcb+12),a
        ld de,sfcb
        ld c,11h
        call 5
        call hexa
        call crlf
        ld hl,sfcb+1
        ld b,11
bl2:    ld (hl),'?'
        inc hl
        djnz bl2
        ld de,sfcb
        ld c,12h
        ld b,3
        call nxt
        ld a,'D'                ; the fourth: the drive byte '?', the name '?' (all entries, the deleted too?)
        call pch
        call crlf
        ld a,'?'
        ld (sfcb),a
        xor a
        ld (sfcb+12),a
        ld de,sfcb
        ld c,11h
        ld b,4
        jr nxt
pass:   ld (sfcb+12),a
        ld a,'E'
        call pch
        ld a,(sfcb+12)
        call hexa
        call crlf
        ld de,sfcb
        ld c,11h
        ld b,4
nxt:    push bc
        call 5
        push af
        call hexa
        ld a,' '
        call pch
        ld a,(800Ch)
        call hexa
        ld a,' '
        call pch
        ld a,(801Dh)
        call hexa
        ld a,' '
        call pch
        ld a,(8001h)            ; the name's first byte: E5h for a deleted entry
        call hexa
        call crlf
        pop af
        pop bc
        inc a
        ret z
        ld de,sfcb
        ld c,12h
        djnz nxt
        ret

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

sfcb:   db 0, "???????????"
        ds 25
