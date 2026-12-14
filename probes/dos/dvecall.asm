; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dvecall -- the disk-error handler's message table (2026-12-14). The disk ROM calls the handler $F323 points to
; (through a word holding its address) with A = the drive, B = 1, C = the error code with bit 0 set for a write
; (diskve_20261214.out). An emulated disk gives only 01h and 02h, so this program makes the call itself, as the ROM
; does: DVE cc d calls the handler with C = cc (two hex digits), A = d (one digit, the drive), B = 1, DE = the word
; + 1, HL = the handler, interrupts off. It prints "V cc d:" first and, when the handler returns, " C=.. A=.." (its
; C and A). The handler is entered through the published pointer and treated as a black box: its address is never
; printed, its bytes never read.

        org 0100h

start:  ld hl,0081h
        call skp
        call hex2
        ld (code),a
        call skp
        ld a,(hl)
        sub '0'
        ld (drv),a
        ld de,s_v
        call prt
        ld a,(code)
        call phex
        ld e,' '
        call pch
        ld a,(drv)
        add a,'0'
        ld e,a
        call pch
        ld e,':'
        call pch
        ld hl,(0F323h)              ; the word the pointer names, then the handler it holds
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl                    ; DE = word + 1, HL = handler
        ld (hjp+1),hl
        ld a,(code)
        ld c,a
        ld b,1
        ld a,(drv)
        di
        call hjp
        ld (rc),bc
        ld (ra),a
        ld de,s_c
        call prt
        ld a,(rc)
        call phex
        ld de,s_a
        call prt
        ld a,(ra)
        call phex
        ld de,s_nl
        jp prt

hjp:    jp 0

skp:    ld a,(hl)
        cp ' '
        ret nz
        inc hl
        jr skp

hex2:   call hex1
        rlca
        rlca
        rlca
        rlca
        ld b,a
        call hex1
        or b
        ret
hex1:   ld a,(hl)
        inc hl
        sub '0'
        cp 10
        ret c
        sub 7
        ret

pch:    ld c,2
        jp 0005h
prt:    ld c,9
        jp 0005h
phex:   push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,nib1
        add a,7
nib1:   ld e,a
        jp pch

s_v:    db "V $"
s_c:    db " C=$"
s_a:    db " A=$"
s_nl:   db 13, 10, "$"
code:   db 0
drv:    db 0
rc:     dw 0
ra:     db 0
