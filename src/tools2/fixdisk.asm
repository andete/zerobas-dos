; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; FIXDISK [d:] [/S]: the disk's parameters put right in its boot sector; /S: the whole MSX-DOS 2 boot sector, with a volume id
; (docs/command2/utilities.md). The kernel writes it: _FORMAT with A = FEh or FFh [P Function Specification, 3.83].

        include "../inc/tools2.inc"
SMALL   equ 0
        org 100h
        call tail
        jr z,f1
        cp '/'
        jr z,f1
        call drive
        jp c,bad
        ld (drv),a
f1:     call skpsep
        jr z,f2
        cp '/'
        jp nz,bad
        inc hl
        ld a,(hl)
        call upper
        cp 'S'
        jp nz,bad
        inc hl
        ld a,0FFh
        ld (how),a
        call skpsep
        ld a,E_INP
        jp nz,err
f2:     ld a,(drv)
        or a
        call z,curdrv
        ld (drv),a
        ld b,a                  ; a drive that cannot be formatted is not to be touched
        xor a
        dos 67h
        or a
        jp nz,err
        call prt
        db "Disk in drive ",0
        ld a,(drv)
        add a,'A'-1
        call putc
        call prt
        db ": will only be able to boot MSX-DOS",13,10,0
        call anykey
        ld a,(drv)
        ld b,a
        ld a,(how)
        dos 67h
        jp err
bad:    ld a,E_IPARM
        jp err

        include "lib.asm"

drv:    db 0
how:    db 0FEh
XEND:
NBUF    equ XEND
XBUF    equ NBUF+12
