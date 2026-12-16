; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; relocate: A = k, the pages MSX-DOS sits below $D606 (non-zero): every byte the file's relocation table lists (the
; high byte of an address of ours, tools/reloc.py) is made k lower, in the file as loaded at $0100. Uses no address of
; ours that moves; the table (reltab, at the file's end): a word, the entries; each 1-255, advance and patch; 0,
; advance 255. Clobbers AF, BC, DE, HL.
relocate:
        ld (relk),a
        ld hl,reltab
        ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        ld de,TPA-1
rel1:   ld a,b
        or c
        ret z
        dec bc
        ld a,(hl)
        inc hl
        or a
        jr z,rel3               ; 0: 255 on, nothing patched
        add a,e
        ld e,a
        jr nc,rel2
        inc d
rel2:   ld a,(relk)
        push hl
        ld h,a
        ld a,(de)
        sub h
        ld (de),a
        pop hl
        jr rel1
rel3:   ld a,e
        add a,255
        ld e,a
        jr nc,rel1
        inc d
        jr rel1
relk:   db 0
