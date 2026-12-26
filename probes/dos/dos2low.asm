; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2low_probe.py: LOW xxxx (hexadecimal) takes the memory from there up to the kernel's, as a resident program does: $F349 and
; HIMEM lowered. Without a parameter: where MSX-DOS is.
KRNLOW  equ 0F349h
HIMEM   equ 0FC4Ah
        org 100h
        ld a,(80h)
        or a
        jr z,show
        ld hl,82h
        call nib
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        call nib
        or c
        ld d,a
        call nib
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        call nib
        or c
        ld e,a
        ex de,hl
        ld (KRNLOW),hl
        ld (HIMEM),hl
        ret
nib:    ld a,(hl)
        inc hl
        and 5Fh
        sub 10h
        cp 10
        ret c
        sub 31h-10
        ret
show:   ld hl,(6)
        ld de,t1
        call pr
        ld hl,(1)
        ld de,t2
        call pr
        ld hl,0
        add hl,sp
        ld de,t3
        call pr
        ld hl,(KRNLOW)
        ld de,t4
        call pr
        ld hl,(HIMEM)
        ld de,t5
        call pr
        ret
pr:     push hl
        ld c,9
        call 5
        pop hl
        ld a,h
        push hl
        call hex
        pop hl
        ld a,l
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
        ld e,a
        ld c,2
        jp 5
t1:     db "(6)=$"
t2:     db " (1)=$"
t3:     db " SP=$"
t4:     db " F349=$"
t5:     db " HIMEM=$"
