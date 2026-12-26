; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2rd -- D-DOS2SIZE: file data into page 1. Reads our DATA.BIN (byte n = low(n) xor high(n)) to $3000-$AFFF, first by
; handle (48h), then by FCB (27h, random block read, the transfer address in page 1), and says whether it is right.

        org 0100h
        ld de,name
        xor a
        ld c,43h
        call 5
        ld a,b
        ld (hnd),a
        ld de,3000h
        ld hl,8000h
        ld c,48h
        call 5
        call check
        ld de,m48
        call say
        ld a,(hnd)
        ld b,a
        ld c,45h
        call 5
        ld de,fcb
        ld c,0Fh
        call 5
        ld hl,1
        ld (fcb+14),hl
        ld de,3000h
        ld c,1Ah
        call 5
        ld hl,8000h
        ld de,fcb
        ld c,27h
        call 5
        call check
        ld de,m27
say:    ld a,(rslt)
        push af
        ld c,9
        call 5
        pop af
        or a
        ld de,ok
        jr z,s1
        ld de,bad
s1:     ld c,9
        jp 5
; compare, then clear the area for the next pass
check:  ld hl,3000h
        ld de,0
        ld c,0
c1:     ld a,d
        xor e
        cp (hl)
        jr z,c2
        ld c,1
c2:     ld (hl),0E5h
        inc hl
        inc de
        bit 7,d
        jr z,c1
        ld a,c
        ld (rslt),a
        ret
name:   db "DATA.BIN",0
fcb:    db 0,"DATA    BIN"
        ds 25
hnd:    db 0
rslt:   db 0
m48:    db "HANDLE $"
m27:    db "FCB $"
ok:     db "OK",13,10,"$"
bad:    db "WRONG",13,10,"$"
