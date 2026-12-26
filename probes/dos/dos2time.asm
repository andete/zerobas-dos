; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2time -- D-DOS2SYS: what a function call costs. Each row of a table: a function, how often, and its registers. The
; time in ticks of the machine's clock (JIFFY $FC9E, 50 or 60 a second) goes to $A000 up, one word a row; $A0FE = 5A when done.
JIFFY   equ 0FC9Eh
        org 0100h
        ld hl,rows
        ld ix,0A000h
row:    ld e,(hl)               ; how often
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        or e
        jr z,done
        ld (cnt),de
        ld de,regs
        ld bc,7
        ldir
        push hl
        push ix
        ld hl,(JIFFY)
t0:     ld de,(JIFFY)           ; start on a tick
        or a
        push hl
        sbc hl,de
        pop hl
        jr z,t0
        ld (from),de
lp:     ld bc,(regs)
        ld de,(regs+2)
        ld hl,(regs+4)
        ld a,(regs+6)
        call 5
        ld hl,(cnt)
        dec hl
        ld (cnt),hl
        ld a,h
        or l
        jr nz,lp
        ld hl,(JIFFY)
        ld de,(from)
        or a
        sbc hl,de
        pop ix
        ld (ix+0),l
        ld (ix+1),h
        inc ix
        inc ix
        pop hl
        jr row
done:   ld a,5Ah
        ld (0A0FEh),a
        ld c,0
        jp 5
cnt:    dw 0
from:   dw 0
regs:   ds 7
rows:   dw 2000                 ; count; BC, DE, HL, A
        dw 0019h, 0, 0
        db 0
        dw 1000
        dw 0002h, 000Dh, 0
        db 0
        dw 1000
        dw 0006h, 00FFh, 0
        db 0
        dw 100
        dw 0009h, line, 0
        db 0
        dw 500
        dw 0FF6Bh, 9000h, name
        db 0
        dw 500
        dw 0FF6Bh, 5000h, name1
        db 0
        dw 500
        dw 012Ch, 0, 0
        db 0
        dw 0
line:   ds 0
        db "0123456789012345678901234567890123456789",13,"$"
name:   db "PATH",0
name1   equ 5100h
