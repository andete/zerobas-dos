; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; KANJIBIO EEAA [EEAA ...]: the extended BIOS's kanji driver (device 17, MSX Datapack volume 3, 7.2), function EE with A = AA, both in hex: the
; registers it gives back. All others go in as markers: BC = 1234h, HL = 5678h. First bit 0 of HOKVLD (7.3). Without a parameter only that and the end
; of the program memory, ($0006). Black box: registers only.
        org 100h
        ld sp,(6)
        ld a,(0FB20h)
        and 1
        call hex
        ld a,(80h)
        or a
        jp z,top
        ld hl,81h
next:   ld a,(hl)
        inc hl
        cp ' '
        jr z,next
        cp 13
        jp z,0
        or a
        jp z,0
        dec hl
        call two
        ld (fn),a
        call two
        ld (av),a
        push hl
        ld a,(0FB20h)
        rrca
        jr nc,none
        ld a,(fn)
        ld e,a
        ld d,17
        ld bc,1234h
        ld hl,5678h
        ld a,(av)
        call 0FFCAh
        push hl
        push de
        push bc
        push af
        ld e,13
        call pchr
        ld e,10
        call pchr
        ld a,(fn)
        call hex
        ld a,(av)
        call hex
        ld b,4
regs:   ld e,' '
        push bc
        call pchr
        pop bc
        pop hl
        push bc
        push hl
        ld a,h
        call hex
        pop hl
        ld a,l
        call hex
        pop bc
        djnz regs
none:   pop hl
        jr next
two:    call dig
        add a,a
        add a,a
        add a,a
        add a,a
        ld b,a
        call dig
        or b
        ret
dig:    ld a,(hl)
        inc hl
        sub '0'
        cp 10
        ret c
        and 0DFh
        sub 7
        ret
hex:    push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 15
        add a,90h
        daa
        adc a,40h
        daa
        ld e,a
pchr:   push hl
        ld c,2
        call 5
        pop hl
        ret
top:    ld a,(7)                ; no parameter: the end of the program memory
        call hex
        ld a,(6)
        call hex
        jp 0
fn:     db 0
av:     db 0
