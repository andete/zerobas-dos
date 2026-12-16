; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sfvol5 -- M2 (2026-12-15): SFIRST, then SNEXT until none, all-'?' FCB, drive 0, the rest 0, with the DMA at
; $8003, $D403, $C003 (Microsoft's DIR's is $D403: m2_volume2), and last at $8003 after SELDSK E = FFh as the
; prompt does (the line's 81). Per line: the DMA's high byte, then per entry its first 16 bytes. Only its own memory (the program's TPA). Prints SFIRST's A, the entry's name byte and attribute (DMA +1, +12),
; then the 36 bytes $005C-$007F as they were before the call (its own copy). Only its own memory and its own
; page-0 input. Run by probes/dos/runs/m2_volume3.sh.

        org 0100h

        ld hl,atab
one:    ld a,(hl)
        cp 0AAh
        ret z
        inc hl
        push hl
        cp 81h                  ; 81h: the DMA at $8003 after a SELDSK E = FFh
        jr nz,o2
        push af
        ld e,0FFh
        ld c,0Eh
        call 5
        pop af
        push af
        ld a,80h
        ld (dma+1),a
        pop af
        jr o3
o2:     ld (dma+1),a
o3:
        call hexa
        ld de,(dma)
        ld c,1Ah
        call 5
        ld a,':'
        call pch
        ld de,xfcb
        ld c,11h
nxt:    call 5
        inc a
        jr z,done
        ld a,' '
        call pch
        ld hl,(dma)
        ld b,16
dm:     ld a,(hl)
        inc hl
        push bc
        push hl
        call hexa
        pop hl
        pop bc
        djnz dm
        ld de,xfcb
        ld c,12h
        jr nxt
done:   call crlf
        pop hl
        jr one

hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,pch
        add a,7
pch:    push bc
        push hl
        ld e,a
        ld c,2
        call 5
        pop hl
        pop bc
        ret
crlf:   ld a,13
        call pch
        ld a,10
        jr pch

atab:   db 80h, 0D4h, 0C0h, 81h, 0AAh
dma:    dw 0003h
xfcb:   db 0, "???????????"
        ds 25
