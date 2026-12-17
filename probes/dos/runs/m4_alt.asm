; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; ALT.COM (m4_alt.sh): what a program finds at entry beyond the main registers -- prints
; "M AF BC DE HL" (the main set) and "X AF' BC' DE' HL' I i" (i = IFF2: 1 interrupts on): registers at the crossing only (never the bytes above SP:
; COMMAND.COM's memory). Our own program, our own bytes.
        org 100h
        ld (m_hl),hl            ; the main set as it came, first
        push af
        pop hl
        ld (m_af),hl
        ld (m_bc),bc
        ld (m_de),de
        push af                 ; IFF2 first: nothing has changed it yet
        ld a,i
        ld a,'0'
        jp po,i0
        inc a
i0:     ld (r_i),a
        ld a,i
        ld (r_ireg),a
        pop af
        exx
        ex af,af'
        ld (r_bc),bc
        ld (r_de),de
        ld (r_hl),hl
        push af
        pop hl
        ld (r_af),hl
        ld a,'M'
        call chr
        ld hl,(m_af)
        call hexw
        ld hl,(m_bc)
        call hexw
        ld hl,(m_de)
        call hexw
        ld hl,(m_hl)
        call hexw
        ld a,13
        call chr
        ld a,10
        call chr
        ld a,'X'
        call chr
        ld hl,(r_af)
        call hexw
        ld hl,(r_bc)
        call hexw
        ld hl,(r_de)
        call hexw
        ld hl,(r_hl)
        call hexw
        ld a,' '
        call chr
        ld a,(r_ireg)
        call hexa
        ld a,' '
        call chr
        ld a,(r_i)
        call chr
        ld a,13
        call chr
        ld a,10
chr:    ld e,a
        ld c,2
        jp 5
hexw:   ld a,' '
        push hl
        call chr
        pop hl
        push hl
        ld a,h
        call hexa
        pop hl
        ld a,l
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
m_af:   dw 0
m_bc:   dw 0
m_de:   dw 0
m_hl:   dw 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_i:    db 0
r_ireg: db 0
