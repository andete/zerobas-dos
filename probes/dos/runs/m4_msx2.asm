; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; M2X.COM -- a check of session_probe's ZB_MSX2 flag (m4_msx2flag.sh): it uses what only an MSX2 has, through
; published entries only. CHGMOD ($005F) with A = 5 through CALSLT on the main ROM's slot (EXPTBL $FCC1): SCREEN;
; then it reads EXBRSA ($FAF8): EXB; the version byte $002D by RDSLT ($000C): VER; two bytes to the V9938's palette
; port $9A (palette entry 0 black, whatever entry the pointer is at; nothing there on an MSX1): VDP; then CHGMOD with
; A = 0 again and back to COMMAND.COM. SUB is not checked: EXTROM wants a sub-ROM routine to call.
        org 0100h
        ld a,5
        call chg
        ld a,(0FAF8h)
        ld a,(0FCC1h)
        ld hl,002Dh
        call 000Ch              ; RDSLT
        xor a
        out (09Ah),a
        out (09Ah),a
        xor a
        call chg
        ret
chg:    ld iy,(0FCC0h)          ; IY's high byte = EXPTBL's first entry, the main ROM's slot
        ld ix,005Fh             ; CHGMOD
        jp 001Ch                ; CALSLT, back to our caller
        end
