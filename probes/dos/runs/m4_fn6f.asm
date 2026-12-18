; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; FN6F.COM (m4_fn6f.sh): every register $0005 gives back for a function past MSX-DOS 1's table (6Fh, 31h, FFh) and,
; for comparison, 0Ch VERSION. Entered A = 5Ah, B = 11h, C = the function, DE = 2233h, HL = 4455h, IX = 6677h,
; IY = 8899h; after each call prints "<fn> AF BC DE HL IX IY" in hex. m4_fn6b_20261216.out recorded A, F, B, DE and
; HL only; a corpus program (ae3e761faf) parts from Microsoft's right after 6Fh. Our own program, our own bytes.
        org 100h
        ld a,6Fh
        call try
        ld a,31h
        call try
        ld a,0FFh
        call try
        ld a,0Ch
try:    ld (fn),a
        ld c,a
        ld a,5Ah
        ld b,11h
        ld de,2233h
        ld hl,4455h
        ld ix,6677h
        ld iy,8899h
        call 5
        ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        ld (r_ix),ix
        ld (r_iy),iy
        push af
        pop hl
        ld (r_af),hl
        ld a,(fn)
        call hexa
        ld a,' '
        call chr
        ld hl,r_af
        ld b,6
wl:     push bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ex de,hl
        call hexw
        pop hl
        pop bc
        djnz wl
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
fn:     db 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_ix:   dw 0
r_iy:   dw 0
