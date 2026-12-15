; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; p0svc.inc -- our own page-0 services, from the published contracts (MSX2 Technical Handbook appendix 1):
; CALLF ($0030), CALSLT ($001C), ENASLT ($0024), and intfw (a $0038 handler that counts and hands the interrupt to
; the BIOS's own handler through CALSLT). Shared by f37dx.asm and absbridge.asm. They must run from page 3.
;
; The includer defines: SSW (the page-0 address sswt..sswe is copied to), trap (entry: (sp) = an entry address + 3),
; trapx (word), H_PS3 (byte: page 3's primary slot), ints (byte), and the variables cf_af, cf_bc, cf_de, cf_hl
; (words), cf_slot (byte); SLTSYNC (1: every secondary-register write also goes into SLTTBL, as our MSXDOS.SYS does
; since 2026-12-15; 0: as these probes were first run).

; SSW: B = A8h with page 3 on the slot to change, C = AND mask, D = OR value, H = A8h to restore;
; (FFFFh) := (its value AND C) OR D; returns L = its value before. Runs from page 0, so page 3 may go.
sswt:   ld a,b
        out (0A8h),a
        ld a,(0FFFFh)
        cpl
        ld l,a
        and c
        or d
        ld (0FFFFh),a
        ld a,h
        out (0A8h),a
        ret
sswe:

    if SLTSYNC
; SSW, then the new register value into SLTTBL ($FCC5 + the primary slot): the BIOS restores from it
sswx:   call SSW
        push hl
        ld a,l
        and c
        or d
        ld e,a
        ld a,b
        rlca
        rlca
        and 3
        add a,0C5h
        ld l,a
        ld h,0FCh
        ld (hl),e
        pop hl
        ret
    endif

; ---- CALLF: RST 30h / DB slot / DW address (MSX2 TH appendix 1, CALLF 0030H) -- our own, for pass 3 ----
; Runs here in page 3, so it may switch pages 0-2; a target in page 3 is recorded as a trap at $0032.
; The slot byte: bit 7 expanded, bits 3-2 secondary, bits 1-0 primary. Saved slot state goes on the stack, so a
; CALLF made by the called code nests. Leaves interrupts disabled.
callf:  di
        ex (sp),hl               ; HL = the inline bytes, (sp) = caller's HL
        push af
        ld a,(hl)
        ld (cf_slot),a
        inc hl
        ld a,(hl)
        ld (cf_jp+1),a
        inc hl
        ld a,(hl)
        ld (cf_jp+2),a
        inc hl
        pop af
        ex (sp),hl               ; HL = caller's HL, (sp) = where to return
cf_core:                         ; cf_slot / cf_jp set, HL = caller's, (sp) = where to return
        ld (cf_hl),hl
        ld (cf_bc),bc
        ld (cf_de),de
        push af
        pop hl
        ld (cf_af),hl
        ld a,(cf_jp+2)
        rlca
        rlca
        and 3
        ld b,a                   ; the target's page
        cp 3
        jr c,cf_pg
        ld hl,0032h+3
        push hl
        jp trap
cf_pg:  ld a,(cf_slot)
        and 3
        ld d,a                   ; primary << 2p
        ld a,(cf_slot)
        rrca
        rrca
        and 3
        ld e,a                   ; secondary << 2p
        ld c,3                   ; mask << 2p
        ld a,b
        or a
        jr z,cf_sh0
cf_sh:  sla c
        sla c
        sla d
        sla d
        sla e
        sla e
        dec a
        jr nz,cf_sh
cf_sh0: in a,(0A8h)
        ld h,a
        ld l,c
        push hl                  ; H = the old A8h, L = this page's mask: only this page is put back
        ld a,(cf_slot)
        bit 7,a
        jr z,cf_nx
        and 3
        rrca
        rrca
        ld l,a                   ; primary << 6
        push bc
        push de
        in a,(0A8h)
        ld h,a
        and 3Fh
        or l
        ld b,a                   ; A8h with page 3 on that primary slot
        ld a,c
        cpl
        ld c,a                   ; keep the other pages' secondary slots
        ld d,e                   ; and set this one
    if SLTSYNC
        call sswx
    else
        call SSW                 ; L = the register as it was
    endif
        pop de
        pop bc
        ld a,(cf_slot)
        or 80h
        ld h,a
        push hl                  ; H = slot | 80h, L = the old register
        jr cf_set
cf_nx:  ld hl,0
        push hl
cf_set: in a,(0A8h)
        ld h,a
        ld a,c
        cpl
        and h
        or d
        out (0A8h),a
        ld hl,(cf_af)
        push hl
        pop af
        ld bc,(cf_bc)
        ld de,(cf_de)
        ld hl,(cf_hl)
        call cf_jp
        di
        ld (cf_hl),hl
        ld (cf_bc),bc
        ld (cf_de),de
        push af
        pop hl
        ld (cf_af),hl
        pop de                   ; secondary-slot restore info: D = slot | 80h (0: none), E = the old register
        pop hl                   ; H = the old A8h, L = the page's mask
        ld a,d
        or a
        jr z,cf_nr
        push hl
        and 3
        rrca
        rrca
        ld b,a
        in a,(0A8h)
        ld h,a
        and 3Fh
        or b
        ld b,a                   ; A8h with page 3 on that primary slot
        ld a,l
        cpl
        ld c,a                   ; keep the other pages' secondary slots
        ld a,e
        and l
        ld d,a                   ; only this page's secondary slot back
    if SLTSYNC
        call sswx
    else
        call SSW
    endif
        pop hl
cf_nr:  in a,(0A8h)
        ld b,a
        ld a,l
        cpl
        and b
        ld b,a
        ld a,h
        and l
        or b
        out (0A8h),a             ; only this page's primary slot back
        ld hl,(cf_af)
        push hl
        pop af
        ld bc,(cf_bc)
        ld de,(cf_de)
        ld hl,(cf_hl)
        ret
cf_jp:  jp 0

; ---- CALSLT: IY high byte = slot, IX = address (MSX2 TH appendix 1, CALSLT 001CH) -- our own, for pass 3 ----
;
; ---- ENASLT: A = slot, H bits 7-6 = page; selects it and leaves it (MSX2 TH appendix 1, ENASLT 0024H) ----
enslt:  di
        push hl
        push de
        push bc
        push af
        ld (cf_slot),a
        ld a,h
        rlca
        rlca
        and 3
        ld b,a
        cp 3
        jr c,en_pg
        ; page 3 (where this probe runs): allowed only when it selects the slot already there
        ld a,b
        rlca                     ; shift count 2p
        ld c,a
        in a,(0A8h)
en_cur: dec c
        jp m,en_cur2
        rrca
        jr en_cur
en_cur2:
        and 3                    ; that page's primary slot now
        ld c,a
        ld a,(cf_slot)
        and 3
        cp c
        jr nz,en_no
        ld a,(cf_slot)
        bit 7,a
        jr z,en_same             ; not expanded: same primary is the same slot
        ld a,(H_PS3)
        cp c
        jr nz,en_no              ; an expanded slot not in page 3: cannot tell, refuse
        ld a,b
        rlca
        ld c,a
        ld a,(0FFFFh)
        cpl
en_sub: dec c
        jp m,en_sub2
        rrca
        jr en_sub
en_sub2:
        and 3
        ld c,a
        ld a,(cf_slot)
        rrca
        rrca
        and 3
        cp c
        jr nz,en_no
en_same:
        pop af
        pop bc
        pop de
        pop hl
        ret
en_no:  ld a,(cf_slot)
        ld l,a
        ld a,b
        rrca
        rrca
        ld h,a                   ; trapx: L = the slot asked for, H = the page's address bits
        ld (trapx),hl
        ld hl,0026h+3
        push hl
        jp trap
en_pg:  ld a,(cf_slot)
        and 3
        ld d,a
        ld a,(cf_slot)
        rrca
        rrca
        and 3
        ld e,a
        ld c,3
        ld a,b
        or a
        jr z,en_sh0
en_sh:  sla c
        sla c
        sla d
        sla d
        sla e
        sla e
        dec a
        jr nz,en_sh
en_sh0: ld a,(cf_slot)
        bit 7,a
        jr z,en_nx
        and 3
        rrca
        rrca
        ld l,a
        push bc
        push de
        in a,(0A8h)
        ld h,a
        and 3Fh
        or l
        ld b,a
        ld a,c
        cpl
        ld c,a
        ld d,e
    if SLTSYNC
        call sswx
    else
        call SSW
    endif
        pop de
        pop bc
en_nx:  in a,(0A8h)
        ld h,a
        ld a,c
        cpl
        and h
        or d
        out (0A8h),a
        pop af
        pop bc
        pop de
        pop hl
        ret

; ---- $0038 in pass 3: count, then the BIOS's own interrupt handler (main ROM $0038) through our CALSLT ----
intfw:  push af
        ld a,(ints)
        inc a
        ld (ints),a
        pop af
        push ix
        push iy
        push af
        ld a,(0FCC1h)            ; EXPTBL: the main ROM's slot
        ld iyh,a
        pop af
        ld ix,0038h
        call cslt
        pop iy
        pop ix
        ei
        ret

cslt:   di
        push hl
        push ix
        pop hl
        ld (cf_jp+1),hl
        push iy
        pop hl
        push af
        ld a,h
        ld (cf_slot),a
        pop af
        pop hl
        jp cf_core

