; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; absk -- phase0-f37d rule 18 under OUR MSXDOS.SYS: absolute sectors from a program, through $0005 and through
; $F37D, with the buffer in page 2 ($8000), page 0 ($2000) and page 3 ($C000, below COMMAND.COM's resident part at
; $C300; a first run put it at $C400, inside it, which spoiled the Microsoft control). Per case RDABS of sector 1, then WRABS of the same bytes back; after each call a
; line "<route><page> R=xx W=xx" (A after each). A hang shows as a missing line. Sector 1 is a FAT sector of the
; session's disk copy, written back unchanged.

BDOS    equ 0005h
F37D    equ 0F37Dh

        org 0100h

        ld ix,cases
next:   ld a,(ix+0)
        or a
        ret z                   ; done: back to COMMAND.COM
        ld (route),a
        ld e,(ix+1)
        ld d,(ix+2)
        ld (buf),de
        ld c,1Ah                ; SETDTA buf
        call os
        ld c,2Fh                ; RDABS sector 1, one sector, drive A
        call abs
        ld (ra),a
        ld c,30h                ; WRABS the same back
        call abs
        ld (wa),a
        ld a,(ix+0)
        ld (line),a
        ld a,(ix+3)
        ld (line+1),a
        ld a,(ra)
        ld hl,line+5
        call hex
        ld a,(wa)
        ld hl,line+10
        call hex
        ld de,line
        ld c,9
        push ix
        call BDOS               ; the report always through $0005
        pop ix
        ld de,4
        add ix,de
        jr next

abs:    ld de,1
        ld hl,0100h             ; H = 1 sector, L = drive A
        jr os

os:     push ix                 ; IX is not kept by every route (a first run lost the case pointer)
        call os1
        pop ix
        ret
os1:    ld a,(route)            ; through $0005 ('K') or $F37D ('F'), with DE / HL / C as set
        cp 'F'
        jp z,F37D
        jp BDOS

hex:    push af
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
nib1:   ld (hl),a
        inc hl
        ret

cases:  db 'K'
        dw 8000h
        db '2'
        db 'K'
        dw 2000h
        db '0'
        db 'K'
        dw 0C000h
        db '3'
        db 'F'
        dw 8000h
        db '2'
        db 'F'
        dw 2000h
        db '0'
        db 'F'
        dw 0C000h
        db '3'
        db 0

route:  db 0
ra:     db 0
wa:     db 0
buf:    dw 0
line:   db "xx R=.. W=..", 13, 10, "$"
