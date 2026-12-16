; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; CN.COM (m3_con.txt): FOPEN "CON" by FCB, prints A, the FCB's date field (bytes 20-21) and time (22-23) in hex;
; then a random block read of 3 records of 1 byte (RDBLK, 27h) into a buffer of 3 '.': prints A, HL and the buffer.
; pasmo m3_con.asm cn.com; the hex is m3_con.txt's F: line (m3_con.sh checks they match).
        org 100h
        ld de,fcb
        ld c,0Fh
        call 5
        call hexa
        ld hl,fcb+20
        ld b,4
dt:     ld a,(hl)
        inc hl
        push hl
        push bc
        call hexa
        pop bc
        pop hl
        djnz dt
        call crlf
        ld de,buf
        ld c,1Ah
        call 5
        ld hl,1
        ld (fcb+14),hl          ; record size 1
        ld hl,0
        ld (fcb+33),hl
        ld (fcb+35),hl
        ld hl,3
        ld de,fcb
        ld c,27h
        call 5
        push hl
        call hexa
        pop hl
        push hl
        ld a,h
        call hexa
        pop hl
        ld a,l
        call hexa
        ld e,' '
        ld c,2
        call 5
        ld hl,buf
        ld b,3
pb:     ld e,(hl)
        inc hl
        push hl
        push bc
        ld c,2
        call 5
        pop bc
        pop hl
        djnz pb
crlf:   ld e,13
        ld c,2
        call 5
        ld e,10
        ld c,2
        jp 5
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
hx1:    ld e,a
        ld c,2
        jp 5
fcb:    db 0,"CON        "
        ds 25,0
buf:    db "..."
