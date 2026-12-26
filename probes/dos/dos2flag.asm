; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; FLAG.COM (dos2f37d_probe.py --flag): LOAD_FLAG, $0037, at the start and after each of a program's calls: the function's number
; and the flag, $55 put there before each call. 00 is the start.
        org 100h
        ld a,(37h)
        ld (list),a
        ld hl,fns
        ld ix,list+1
next:   ld c,(hl)
        inc c
        jr z,done
        dec c
        push hl
        push ix
        ld a,55h
        ld (37h),a
        ld de,2100h             ; (59h writes 64 bytes there)
        ld hl,16
        ld a,c
        cp 43h
        jr nz,nn
        ld de,name
nn:     cp 48h
        jr nz,go
        ld de,2000h
        ld a,(hand)
        ld b,a
go:     cp 45h
        jr nz,go2
        ld a,(hand)
        ld b,a
go2:    xor a
        push bc
        call 5
        ld a,b
        pop bc
        ld b,a
        ld a,c
        cp 43h
        ld a,b
        jr nz,nh
        ld (hand),a
nh:     ld a,(37h)
        pop ix
        pop hl
        ld (ix+0),a
        inc ix
        inc hl
        jr next
done:   ld a,(list)
        ld b,0
        call two
        ld hl,fns
        ld ix,list+1
show:   ld a,(hl)
        cp 0FFh
        ret z
        ld b,a
        ld a,(ix+0)
        push hl
        push ix
        call two
        pop ix
        pop hl
        inc hl
        inc ix
        jr show
two:    push af
        ld a,b
        call hex
        ld a,'='
        call pc
        pop af
        call hex
        ld a,' '
pc:     ld e,a
        ld c,2
        jp 5
hex:    push af
        rrca
        rrca
        rrca
        rrca
        call dig
        pop af
dig:    and 15
        add a,90h
        daa
        adc a,40h
        daa
        jr pc
fns:    db 0Bh,19h,1Ah,2Ah,43h,48h,45h,59h,6Fh,0FFh
name:   db "FLAG.COM",0
hand:   db 0
list:   ds 16
