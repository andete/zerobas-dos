; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; buftpl -- review pass 1 (build-design section 6): where BUFIN's (0Ah) template lives. Five BUFIN calls, each after
; a marker "n?"; the session script answers each with keys, and the program prints "n=" + what it got + "!".
;   1 buffer A (fresh)   2 buffer A   3 buffer A   4 buffer B (fresh)   5 buffer B
; The script types COPYALL (1Fh) + Return for 1, 3, 4 and 5 and "HELLO" for 2: a template held by the ROM shows
; HELLO at 4 as well; a template read from the caller's buffer shows nothing there.

BUFA    equ 8000h
BUFB    equ 8100h

        org 0100h

start:  ld hl,BUFA              ; both buffers: max 40, count 0, text zero
        ld (hl),40
        inc hl
        ld b,80
clra:   ld (hl),0
        inc hl
        djnz clra
        ld hl,BUFB
        ld (hl),40
        inc hl
        ld b,80
clrb:   ld (hl),0
        inc hl
        djnz clrb
        ld a,'1'
        ld de,BUFA
        call one
        ld a,'2'
        ld de,BUFA
        call one
        ld a,'3'
        ld de,BUFA
        call one
        ld a,'4'
        ld de,BUFB
        call one
        ld a,'5'
        ld de,BUFB
        call one
        ret

; A = the marker digit, DE = the buffer: "n?", BUFIN, CR LF, "n=" text "!" CR LF
one:    ld (digit),a
        push de
        ld e,a
        ld c,2
        call 0005h
        ld e,'?'
        ld c,2
        call 0005h
        pop de
        push de
        ld c,0Ah
        call 0005h
        ld de,crlf
        ld c,9
        call 0005h
        ld a,(digit)
        ld e,a
        ld c,2
        call 0005h
        ld e,'='
        ld c,2
        call 0005h
        pop hl
        inc hl
        ld b,(hl)               ; the count
        inc b
        jr show1
show:   inc hl
        ld e,(hl)
        push hl
        push bc
        ld c,2
        call 0005h
        pop bc
        pop hl
show1:  djnz show
        ld e,'!'
        ld c,2
        call 0005h
        ld de,crlf
        ld c,9
        jp 0005h

digit:  db 0
crlf:   db 13,10,'$'

        end start
