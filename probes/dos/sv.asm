; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; sv -- M2 (2026-12-16): the screen-width cells of the BIOS's system area, for what MODE changes: LINL40 ($F3AE),
; LINL32 ($F3AF), LINLEN ($F3B0), CRTCNT ($F3B1), SCRMOD ($FCAF) (MSX2 Technical Handbook appendix 4), in hex on
; one line. Reads only those published cells. Run by probes/dos/runs/m2_slice4.sh.

        org 0100h

        ld hl,0F3AEh
        call hb
        ld hl,0F3AFh
        call hb
        ld hl,0F3B0h
        call hb
        ld hl,0F3B1h
        call hb
        ld hl,0FCAFh
hb:     ld a,(hl)
        push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
        call nib
        ld e,' '
        ld c,2
        jp 5
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,pch
        add a,7
pch:    ld e,a
        ld c,2
        jp 5
