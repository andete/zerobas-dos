; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; altregs -- M1 slice 4 (room for COMMAND.COM's batch area): which registers the page-0 slot routines keep.
; With AF' BC' DE' HL' = 4444h 1111h 2222h 3333h, IX = 5555h, IY = 6666h (but where a call takes IY) and
; BC DE HL = 7777h 8888h 9999h, it calls
;   R  RDSLT  ($000C): the main ROM's slot, address $0000
;   C  CALSLT ($001C): the main ROM's KILBUF ($0156), IY high = its slot
;   F  CALLF  ($0030): RST 30h, the same routine
; and prints after each the letter, then AF' BC' DE' HL' IX, and on a row "+": IY BC DE HL, as they came back (hex). Registers at an
; interface crossing, ours to record. Run: probes/dos/runs/m1_altregs.sh

EXPTBL  equ 0FCC1h

        org 0100h

        ld a,'R'
        call setup
        ld a,(EXPTBL)
        ld hl,0
        call 000Ch
        call show
        ld a,'C'
        call setup
        ld a,(EXPTBL)
        ld iyh,a
        ld ix,0156h
        call 001Ch
        call show
        ld a,'F'
        call setup
        rst 30h
slotb:  db 0                    ; patched below with the main ROM's slot
        dw 0156h
        call show
        ret

; setup: A = the letter, kept in `let`; the alternates and IX / IY / BC / DE / HL to their marks
setup:  ld (let),a
        ld a,(EXPTBL)
        ld (slotb),a
        ld hl,4444h
        push hl
        pop af
        ld bc,1111h
        ld de,2222h
        ld hl,3333h
        ex af,af'
        exx
        ld ix,5555h
        ld iy,6666h
        ld bc,7777h
        ld de,8888h
        ld hl,9999h
        ret

show:   ld (s_bc),bc
        ld (s_de),de
        ld (s_hl),hl
        ld (s_ix),ix
        ld (s_iy),iy
        ex af,af'
        exx
        ld (s_hl2),hl
        ld (s_bc2),bc
        ld (s_de2),de
        push af
        pop hl
        ld (s_af2),hl
        ld a,(let)
        call chr
        ld hl,s_af2
        ld b,9
sh1:    push bc
        ld a,b
        cp 4                    ; after five words a second row, "+" (a 40-column screen)
        jr nz,sh2
        push hl
        ld a,13
        call chr
        ld a,10
        call chr
        ld a,'+'
        call chr
        pop hl
sh2:    push hl
        ld a,' '
        call chr
        pop hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ex de,hl
        call pw
        pop hl
        pop bc
        djnz sh1
        ld a,13
        call chr
        ld a,10
        jp chr

pw:     ld a,h
        call phex
        ld a,l
phex:   push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,chr
        add a,7
chr:    push hl
        ld e,a
        ld c,2
        call 0005h
        pop hl
        ret

let:    db 0
s_af2:  dw 0
s_bc2:  dw 0
s_de2:  dw 0
s_hl2:  dw 0
s_ix:   dw 0
s_iy:   dw 0
s_bc:   dw 0
s_de:   dw 0
s_hl:   dw 0
        end
