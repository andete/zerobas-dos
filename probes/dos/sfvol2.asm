; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfvol2 -- M2 (2026-12-15): what makes an all-'?' SFIRST return a volume label (m2_volume: Microsoft's DIR gets it,
; our all-'?' FCB does not). Microsoft's DIR searches at $005C, whose bytes 16-27 are the second parameter's FCB
; ($006C: a drive byte and 11 blanks). Variants, each SFIRST then A, the attribute (DMA +12), the name's first byte:
;   1 our FCB, the rest 0 (the control)          2 the same with bytes 16-27 = 0, 11 blanks
;   3 our FCB copied to $005C (the rest 0)        4 at $005C, bytes 16-27 = 0, 11 blanks
;   5 bytes 16-36 all blanks                      6 byte 15 (the record count's high byte) = 80h
; Only its own memory, and $005C-$0080 (the program's own FCB area). Run by probes/dos/runs/m2_volume2.sh.

        org 0100h

        ld de,8000h
        ld c,1Ah
        call 5
        ld a,'1'
        call std
        call srch
        ld a,'2'
        call std
        call blnk16
        call srch
        ld a,'3'
        call std
        call to5c
        ld a,'4'
        call std
        call blnk16
        call to5c
        ld a,'5'
        call std
        ld hl,sfcb+16
        ld b,21
v5:     ld (hl),' '
        inc hl
        djnz v5
        call srch
        ld a,'6'
        call std
        ld a,80h
        ld (sfcb+15),a
        call srch
        ret

std:    call pch                ; the variant's digit; sfcb: drive 0, 11 '?', 25 zero bytes
        ld a,':'
        call pch
        ld hl,sfcb
        ld (hl),0
        inc hl
        ld b,11
st1:    ld (hl),'?'
        inc hl
        djnz st1
        ld b,25
st2:    ld (hl),0
        inc hl
        djnz st2
        ret
blnk16: ld hl,sfcb+17
        ld b,11
bl1:    ld (hl),' '
        inc hl
        djnz bl1
        ret
to5c:   ld hl,sfcb
        ld de,005Ch
        ld bc,37
        ldir
        ld de,005Ch
        jr srch2
srch:   ld de,sfcb
srch2:  ld c,11h
        call 5
        call hexa
        ld a,' '
        call pch
        ld a,(800Ch)
        call hexa
        ld a,' '
        call pch
        ld a,(8001h)
        call hexa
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
pch:    ld e,a
        ld c,2
        jp 5
crlf:   ld a,13
        call pch
        ld a,10
        jr pch

sfcb:   ds 37
