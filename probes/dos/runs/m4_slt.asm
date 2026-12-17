; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; SLT.COM (m4_slt.sh): page 0's RDSLT ($000C), WRSLT ($0014) and ENASLT ($0024) called with varied inputs, to see
; which registers come back changed and by what rule. "SLT g" runs case group g (1-4) of the table below, one line
; per case: "Snn AF BC DE HL i A8" -- the registers as the call returned them, i = IFF2 (1: interrupts on) and the
; primary slot register afterwards. Our own program, our own bytes; only registers at the crossing are recorded.
; A case: op, A, BC, DE, HL. op 0Ch / 14h / 24h: that entry; 25h: ENASLT with A = RAMADn ($F341 + n, n = H's page,
; back to the TPA's RAM); 26h: ENASLT with A = EXPTBL's first byte ($FCC1, the main ROM's slot).
        org 100h
        ld a,(82h)              ; the group's digit after "SLT "
        sub '1'
        add a,a                 ; 16 cases of 8 bytes a group: 128 bytes (64 * g here, doubled below)
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        add hl,hl
        ld de,cases
        add hl,de
        ld (ptr),hl
        ld a,1
        ld (num),a
loop:   ld hl,(ptr)
        ld a,(hl)
        or a
        ret z                   ; op 0: the group's end
        ld (op),a
        inc hl
        ld a,(hl)
        ld (ain),a
        inc hl
        ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (ptr),hl
        ex de,hl                ; HL = the case's HL
        pop de
        ld a,(op)
        cp 25h
        jr nz,nram
        push hl
        ld a,h
        rlca
        rlca
        and 3
        ld hl,0F341h
        add a,l
        ld l,a
        ld a,(hl)
        pop hl
        ld (ain),a
        ld a,24h
        jr setop
nram:   cp 26h
        jr nz,setop
        ld a,(0FCC1h)
        ld (ain),a
        ld a,24h
setop:  ld (site+1),a
        ld a,(ain)
        ld (savesp),sp
site:   call 0                  ; patched: $000C / $0014 / $0024
        ld (r_sp),sp
        ld sp,(savesp)
        ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        push af
        pop hl
        ld (r_af),hl
        ld a,i                  ; P/V = IFF2
        ld a,'0'
        jp po,ioff
        inc a
ioff:   ld (r_i),a
        in a,(0A8h)
        ld (r_a8),a
        ld a,'S'
        call chr
        ld a,(num)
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
        ld a,(r_i)
        call chr
        ld a,' '
        call chr
        ld a,(r_a8)
        call hexa
        ld a,13
        call chr
        ld a,10
        call chr
        ld hl,num
        inc (hl)
        jp loop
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
ptr:    dw 0
num:    db 0
op:     db 0
ain:    db 0
savesp: dw 0
r_sp:   dw 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_i:    db 0
r_a8:   db 0
;       op   A    BC     DE     HL
cases:                          ; group 1: RDSLT, the slot ID and the inputs varied
        db 0Ch,5Ah
        dw 100Ch,2233h,4455h       ; S01 m4_rst's case
        db 0Ch,5Ah
        dw 1234h,2233h,4455h       ; S02 BC varied
        db 0Ch,5Ah
        dw 100Ch,5678h,4455h       ; S03 DE varied
        db 0Ch,5Ah
        dw 100Ch,2233h,0123h       ; S04 page 0
        db 0Ch,5Ah
        dw 100Ch,2233h,8765h       ; S05 page 2
        db 0Ch,00h
        dw 100Ch,2233h,4455h       ; S06
        db 0Ch,01h
        dw 100Ch,2233h,4455h       ; S07
        db 0Ch,02h
        dw 100Ch,2233h,4455h       ; S08
        db 0Ch,03h
        dw 100Ch,2233h,4455h       ; S09
        db 0Ch,80h
        dw 100Ch,2233h,4455h       ; S0A
        db 0Ch,83h
        dw 100Ch,2233h,4455h       ; S0B
        db 0Ch,87h
        dw 100Ch,2233h,4455h       ; S0C
        db 0Ch,8Bh
        dw 100Ch,2233h,4455h       ; S0D
        db 0Ch,8Fh
        dw 100Ch,2233h,4455h       ; S0E
        db 0Ch,0Fh
        dw 100Ch,2233h,4455h       ; S0F
        db 0                                    ; (16 cases a group at most)
        ds 7
                                ; group 2: RDSLT on page 0 / 2 with expanded IDs, the main ROM's byte
        db 0Ch,80h
        dw 100Ch,2233h,0005h       ; S01
        db 0Ch,83h
        dw 100Ch,2233h,0005h       ; S02
        db 0Ch,8Fh
        dw 100Ch,2233h,0005h       ; S03
        db 0Ch,80h
        dw 100Ch,2233h,8765h       ; S04
        db 0Ch,83h
        dw 100Ch,2233h,8765h       ; S05
        db 0Ch,8Fh
        dw 100Ch,2233h,8765h       ; S06
        db 0Ch,00h
        dw 100Ch,2233h,0005h       ; S07
        db 0Ch,03h
        dw 100Ch,2233h,0005h       ; S08
        db 0Ch,0FFh
        dw 100Ch,2233h,4455h      ; S09
        db 0Ch,8Fh
        dw 0FFFFh,0FFFFh,4455h     ; S0A
        db 0Ch,8Fh
        dw 0000h,0000h,4455h       ; S0B
        db 0Ch,03h
        dw 0000h,0000h,4455h       ; S0C
        db 0
        ds 31
                                ; group 3: WRSLT (page 1 / 2 of the TPA's range: free there, a ROM or nothing elsewhere)
        db 14h,5Ah
        dw 100Ch,2233h,4455h       ; S01 m4_rst's case
        db 14h,5Ah
        dw 1234h,5678h,4455h       ; S02
        db 14h,02h
        dw 100Ch,2233h,4455h       ; S03
        db 14h,00h
        dw 100Ch,2233h,4455h       ; S04
        db 14h,80h
        dw 100Ch,2233h,4455h       ; S05
        db 14h,83h
        dw 100Ch,2233h,4455h       ; S06
        db 14h,8Fh
        dw 100Ch,2233h,4455h       ; S07
        db 14h,03h
        dw 100Ch,2233h,8765h       ; S08
        db 14h,8Fh
        dw 100Ch,22AAh,8765h       ; S09
        db 14h,0Fh
        dw 100Ch,2233h,4455h       ; S0A
        db 0
        ds 47
                                ; group 4: ENASLT, then back to the TPA's RAM
        db 24h,5Ah
        dw 100Ch,2233h,4455h       ; S01 m4_rst's case (page 1)
        db 25h,00h
        dw 100Ch,2233h,4455h       ; S02 back
        db 26h,00h
        dw 100Ch,2233h,4000h       ; S03 the main ROM in page 1
        db 25h,00h
        dw 1234h,5678h,4000h       ; S04 back
        db 24h,80h
        dw 100Ch,2233h,4455h       ; S05
        db 25h,00h
        dw 100Ch,2233h,4455h       ; S06 back
        db 24h,8Fh
        dw 100Ch,2233h,4455h       ; S07
        db 25h,00h
        dw 100Ch,2233h,4455h       ; S08 back
        db 24h,02h
        dw 100Ch,2233h,8765h       ; S09 page 2
        db 25h,00h
        dw 100Ch,2233h,8765h       ; S0A back
        db 26h,00h
        dw 100Ch,2233h,8000h       ; S0B the main ROM in page 2
        db 25h,00h
        dw 100Ch,2233h,8000h       ; S0C back
        db 24h,83h
        dw 100Ch,2233h,8765h       ; S0D
        db 25h,00h
        dw 100Ch,2233h,8765h       ; S0E back
        db 0
