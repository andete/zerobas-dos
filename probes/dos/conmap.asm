; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; conmap -- M1 slice 4 (cmd_more): the character functions bdosmap.asm leaves out because they wait (rom-surface.md
; "Not measured"), once each through $0005 under Microsoft's MSX-DOS, for bdosmap_probe.py --com conmap.asm. The
; input they wait for is typed ahead into the BIOS's keyboard buffer (KEYBUF $FBF0, PUTPNT $F3F8: MSX2 TH
; appendix 4): "ab", "cd" and CR. Rows (ROW, $B000): 1 raw input 07h, 2 input 08h, 3 BUFIN 0Ah, 4 AUXOUT 04h 'x',
; 5 AUXIN 03h, 6 LSTOUT 05h 'x' -- last, as with no printer it waits for CTRL+STOP. Then ROW = FFh and RET.

ROW     equ 0B000h
PUTPNT  equ 0F3F8h
KEYBUF  equ 0FBF0h
KEYEND  equ 0FC18h

        org 0100h

start:  xor a
        ld (ROW),a
        di
        ld de,keys
        ld hl,(PUTPNT)
put0:   ld a,(de)
        or a
        jr z,put2
        ld (hl),a
        inc de
        inc hl
        ld a,l
        cp KEYEND AND 0FFh
        jr nz,put0
        ld a,h
        cp KEYEND SHR 8
        jr nz,put0
        ld hl,KEYBUF
        jr put0
put2:   ld (PUTPNT),hl
        ei
        ld a,1
        ld (ROW),a
        ld c,07h
        call 0005h
        ld a,2
        ld (ROW),a
        ld c,08h
        call 0005h
        ld a,3
        ld (ROW),a
        ld de,lbuf
        ld c,0Ah
        call 0005h
        ld a,4
        ld (ROW),a
        ld e,'x'
        ld c,04h
        call 0005h
        ld a,5
        ld (ROW),a
        ld c,03h
        call 0005h
        ld a,6
        ld (ROW),a
        ld e,'x'
        ld c,05h
        call 0005h
        ld a,0FFh
        ld (ROW),a
        ret

keys:   db "abcd",13,0
lbuf:   db 10,0
        ds 10
