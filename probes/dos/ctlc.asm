; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; ctlc -- review pass 1 (build-design section 6): how a Ctrl-C at a program's console input reaches MSXDOS.SYS.
; Puts 03h into the BIOS's keyboard buffer (KEYBUF $FBF0, PUTPNT $F3F8: MSX2 TH appendix 4), as a typed Ctrl-C would,
; then calls CONIN (01h) through $0005 with ROW ($B000) = 1, so bdosmap_probe.py --com records that row. If CONIN
; returns, ROW = 2 and "R" is printed; then ROW = FFh and RET.

ROW     equ 0B000h
PUTPNT  equ 0F3F8h
KEYBUF  equ 0FBF0h
KEYEND  equ 0FC18h

        org 0100h

start:  xor a
        ld (ROW),a
        di
        ld hl,(PUTPNT)
        ld (hl),3
        inc hl
        ld a,l
        cp KEYEND AND 0FFh
        jr nz,put1
        ld a,h
        cp KEYEND SHR 8
        jr nz,put1
        ld hl,KEYBUF
put1:   ld (PUTPNT),hl
        ei
        ld a,1
        ld (ROW),a
        ld c,1
        call 0005h
        ld a,2
        ld (ROW),a
        ld e,'R'
        ld c,2
        call 0005h
        ld a,0FFh
        ld (ROW),a
        ret

        end start
