; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; FN.COM (m4_fn6b.txt): calls $0005 with C = 31h (the first past MSX-DOS 1's table), 6Bh, 6Ch, 6Fh (MSX-DOS 2
; functions) and FFh, A = 5Ah, B = 11h, DE = 2233h, HL = 4455h, with the stack in the TPA ("T"); then 6Bh, 6Ch with
; SP = $DB95 (where a corpus program keeps its stack,
; D-P0CORPUS: "S"); after each call prints the line "<T|S> <C> AF B DE HL" in hex. Our own program, our own bytes.
        org 100h
        ld c,31h
        call tryt
        ld c,6Bh
        call tryt
        ld c,6Ch
        call tryt
        ld c,6Fh
        call tryt
        ld c,0FFh
        call tryt
        ld c,6Bh
        call trys
        ld c,6Ch
        jp trys
tryt:   ld a,'T'
        ld (tag),a
        ld a,c
        ld (fn),a
        call setr
        call 5
        call save
        jp show
trys:   ld a,'S'
        ld (tag),a
        ld a,c
        ld (fn),a
        ld (savesp),sp
        ld sp,0DB95h
        call setr
        call 5
        call save
        ld sp,(savesp)
        jp show
setr:   ld a,(fn)
        ld c,a
        ld a,5Ah
        ld b,11h
        ld de,2233h
        ld hl,4455h
        ret
save:   ld (r_hl),hl
        ld (r_de),de
        push af
        pop hl
        ld (r_af),hl            ; A and F as returned
        ld a,b
        ld (r_b),a
        ret
show:   ld a,(tag)
        call chr
        ld a,' '
        call chr
        ld a,(fn)
        call hexa
        ld a,' '
        call chr
        ld hl,(r_af)
        call hexw
        ld a,(r_b)
        call hexa
        ld a,' '
        call chr
        ld hl,(r_de)
        call hexw
        ld hl,(r_hl)
        call hexw
        ld a,13
        call chr
        ld a,10
chr:    ld e,a
        ld c,2
        jp 5
hexw:   push hl
        ld a,h
        call hexa
        pop hl
        ld a,l
        call hexa
        ld a,' '
        jp chr
hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call hexn
        pop af
hexn:   and 0Fh
        add a,'0'
        cp '9'+1
        jr c,hx1
        add a,7
hx1:    jp chr
tag:    db 0
fn:     db 0
savesp: dw 0
r_af:   dw 0
r_b:    db 0
r_de:   dw 0
r_hl:   dw 0
