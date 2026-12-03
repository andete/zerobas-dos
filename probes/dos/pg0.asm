; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; pg0 -- completeness map S5 / S14: what a program gets from page 0's slot routines under MSX-DOS.
;
; Run from the prompt (probes/dos/args_probe.py --asm pg0). Uses only its own memory and published BIOS calls:
;   T1 RDSLT  $000C  A = page 3's slot, HL = OWN1 (holds 5Ah)          -> A (expect 5Ah)
;   T2 WRSLT  $0014  A = page 3's slot, HL = OWN2, E = A5h             -> then OWN2 read directly (expect A5h)
;   T3 CALSLT $001C  IY high = page 3's slot, IX = RT77 (ld a,77h/ret) -> A (expect 77h)
;   T4 CALLF  $0030  RST 30h / slot / RT66 (ld a,66h/ret)              -> A (expect 66h)
;   T5 ENASLT $0024  A = page 3's slot, H = 80h (page 2)               -> page 2 still answers (OWN3 read)
;   T6 CALSLT $001C  IY high = EXPTBL's main-ROM slot, IX = $009C (CHSNS, MSX2 TH appendix 1) -> F (Z: no key)
; After each: A, F, IFF (1 on), port A8h, the secondary register of page 3's primary slot (FFh: not expanded).
; Record at $B000 (its own): "PG0 ", run counter at +4, then 6 rows of 8 bytes from +8:
;   result A, F, IFF, A8h, secondary, -, -, -

REC     equ 0B000h
OWN1    equ 0B0F0h
OWN2    equ 0B0F1h
OWN3    equ 0B0F2h

        org 0100h

start:  ld hl,REC+4
        inc (hl)
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        ; page 3's slot id (with the expanded bit and secondary slot, as RDSLT takes it)
        in a,(0A8h)
        rlca
        rlca
        and 3
        ld c,a
        ld b,0
        ld hl,0FCC1h            ; EXPTBL (MSX2 TH appendix 4)
        add hl,bc
        ld a,(hl)
        and 80h
        jr z,noexp
        ld a,(0FFFFh)
        cpl
        rrca
        rrca
        rrca
        rrca
        and 0Ch                 ; page 3's secondary << 2
        or 80h
noexp:  or c
        ld (slot),a
        ; T1 RDSLT
        ld a,5Ah
        ld (OWN1),a
        ld a,(slot)
        ld hl,OWN1
        call 000Ch
        ld ix,REC+8
        call rec
        ; T2 WRSLT
        xor a
        ld (OWN2),a
        ld a,(slot)
        ld hl,OWN2
        ld e,0A5h
        call 0014h
        ld a,(OWN2)
        ld ix,REC+16
        call rec
        ; T3 CALSLT
        ld a,(slot)
        ld iyh,a
        ld ix,rt77
        xor a
        call 001Ch
        ld ix,REC+24
        call rec
        ; T4 CALLF
        ld a,(slot)
        ld (slot2),a
        xor a
        rst 30h
slot2:  db 0
        dw rt66
        ld ix,REC+32
        call rec
        ; T5 ENASLT page 2
        ld a,0C3h
        ld (OWN3),a
        ld a,(slot)
        ld h,80h
        call 0024h
        ld a,(OWN3)
        ld ix,REC+40
        call rec
        ; T6 CALSLT the BIOS's CHSNS
        ld a,(0FCC1h)
        ld iyh,a
        ld ix,009Ch
        call 001Ch
        ld ix,REC+48
        call rec
        ret

; store A, F, IFF, A8h, the secondary register at (ix+0..4)
rec:    push af
        ld (ix+0),a
        pop bc
        ld (ix+1),c
        ld a,i
        ld a,0
        jp po,r1
        ld a,1
r1:     ld (ix+2),a
        in a,(0A8h)
        ld (ix+3),a
        ld a,(0FFFFh)
        cpl
        ld (ix+4),a
        ret

rt77:   ld a,77h
        ret
rt66:   ld a,66h
        ret

magic:  db "PG0 "
slot:   db 0

        end start
