; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; RST.COM (m4_rst.sh): "RST d" calls $0008 + 8 * (d - 1) (d = 1-5: what RST 08h, 10h, 18h, 20h, 28h do -- page 0's
; restarts that no published MSX-DOS entry names), or RDSLT $000C, WRSLT $0014, ENASLT $0024 (d = 6, 7, 8), with A = 5Ah, B = 10h, C = 0Ch, DE = 2233h, HL = 4455h, followed by four INC B: B
; afterwards tells where control came back (14h: the byte after the RST; 13h: one byte skipped ...). Then prints
; "R <address> AF BC DE HL SP" in hex. No line: control did not come back. Our own program, our own bytes.
        org 100h
        ld a,(82h)              ; the digit after "RST "
        sub '1'
        ld e,a
        ld d,0
        ld hl,targ
        add hl,de
        ld a,(hl)               ; $0008 + 8 * (d - 1), or $000C / $0014 / $0024 (d = 6 / 7 / 8)
        ld (site+1),a
        ld (op),a
        ld (savesp),sp
        ld a,5Ah
        ld bc,100Ch
        ld de,2233h
        ld hl,4455h
site:   call 0                  ; patched above (a CALL of $0008 does what RST 08h does)
        inc b
        inc b
        inc b
        inc b
        ld (r_sp),sp
        ld sp,(savesp)
        ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        push af
        pop hl
        ld (r_af),hl
        ld a,'R'
        call chr
        ld a,' '
        call chr
        ld a,(op)
        call hexa
        ld a,' '
        call chr
        ld hl,(r_af)
        call hexw
        ld hl,(r_bc)
        call hexw
        ld hl,(r_de)
        call hexw
        ld hl,(r_hl)
        call hexw
        ld hl,(r_sp)
        call hexw
        ld a,13
        call chr
        ld a,10
chr:    ld e,a
        ld c,2
        jp 5
hexw:   push hl
        ld a,h
        call hexa
        pop hl
        ld a,l
        call hexa
        ld a,' '
        jp chr
hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call hexn
        pop af
hexn:   and 0Fh
        add a,'0'
        cp '9'+1
        jr c,hx1
        add a,7
hx1:    jp chr
targ:   db 08h, 10h, 18h, 20h, 28h, 0Ch, 14h, 24h
op:     db 0
savesp: dw 0
r_sp:   dw 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
