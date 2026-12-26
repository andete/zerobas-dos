; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; F37D.COM (d2_f37d.txt): what a program gets that calls $F37D instead of $0005. Prints whether $F37D jumps where $0005 does,
; the six bytes below that entry (published: Program Interface 2.3), LOAD_FLAG ($0037, 3.5), and for both entries what comes back from: 6Fh; 19h with
; IX, IY and the alternate set filled; 59h into page 1; 1Ch.
        org 100h
        ld a,(37h)              ; LOAD_FLAG, before any call
        ld (flag),a
        ld hl,(6)
        ld de,(0F37Eh)
        or a
        sbc hl,de
        ld a,'='
        jr z,same
        ld a,'#'
same:   call pc
        ld hl,(6)
        ld de,-6
        add hl,de
        ld b,6
six:    push bc
        ld a,(hl)
        push hl
        call hex
        pop hl
        inc hl
        pop bc
        djnz six
        call nl
        ld a,(flag)
        call hex
        call nl
        ld hl,5
        call all
        ld hl,0F37Dh
        call all
        ret
all:    ld (go+1),hl
        ld c,6Fh
        call regs
        ld c,19h
        call regs
        ld c,1Ch
        call regs
        ld de,4100h             ; 59h: the current directory of the default drive to $4100
        ld a,55h
        ld (de),a
        ld b,0
        ld c,59h
        call regs
        ld a,(4100h)            ; not 55h if it came there
        call hex
        jp nl
regs:   ld ix,1234h
        ld iy,5678h
        exx
        ld hl,9ABCh
        exx
        ld hl,0
        push bc
        pop bc
go:     call 5
        ld (rhl),hl
        ld (rde),de
        ld (rbc),bc
        ld (rix),ix
        ld (riy),iy
        exx
        ld (ral),hl
        exx
        push af
        pop hl
        ld (raf),hl
        ld hl,raf
        ld b,7
r1:     push bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ld a,d
        push de
        call hex
        pop de
        ld a,e
        call hex
        ld a,' '
        call pc
        pop hl
        pop bc
        djnz r1
nl:     ld a,13
        call pc
        ld a,10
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
flag:   db 0
raf:    dw 0
rbc:    dw 0
rde:    dw 0
rhl:    dw 0
rix:    dw 0
riy:    dw 0
ral:    dw 0
