; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; f37dx -- the disk ROM's own BDOS entry $F37D, called with NO MSXDOS.SYS loaded (D-P0F37D).
;
; Loaded by BLOAD"F37DX.BIN",R from AUTOEXEC.BAS on a data disk, so the machine is in Disk BASIC and nothing of
; MSX-DOS is in memory. Runs one table of rows (one BDOS function each) twice:
;   pass 1, E1: the published environment (MSX2 Technical Handbook ch.3 4: "F37DH ... MSX DISK-BASIC"): slots as
;               BASIC left them, interrupts on, the FCB / DMA / buffers in page 3 ($C000 base).
;   pass 3, E3: as E2, but $0030 (CALLF), $001C (CALSLT) and $0024 (ENASLT) work and $0038 hands each interrupt to
;               the BIOS's handler: our own, from the published contracts (MSX2 TH appendix 1), each added because
;               the ROM reached it (runs 3-5); a trap names the next one needed.
;   A trap's record keeps, in its HL field, what the call asked for where that is known (ENASLT: A, H).
;   pass 2, E2: what a DOS program has: RAM in all four pages, interrupts off, OUR page 0 -- every entry a trap --
;               and the FCB at $005C, the DMA at $0080, the block buffer at $4000 (page 1).
; A trap records which page-0 entry the ROM reached, and the row is abandoned: that is the page-0 service MSXDOS.SYS
; would have to provide. A row that never returns is resumed by the harness (probes/dos/f37d_probe.py) at hang_res.
;
; All output goes to the header at $C7F0 and the row records at $A010-$C0BF (the probe's own); the harness reads
; them through capture.tcl.
; Assemble: pasmo --msx f37dx.asm F37DX.BIN f37dx.sym

SSW      equ 0300h           ; page 0: set a secondary-slot register (page 3 is switched away while it runs)
FCB_REC  equ 0FCC1h          ; EXPTBL (MSX2 TH appendix 4): bit 7 = primary slot expanded
BDOSB    equ 0F37Dh          ; the BDOS entry from Disk BASIC (MSX2 TH ch.3 4)
HDR      equ 0C7F0h          ; record header, in page 3 (the ROM may switch page 2 away)
REC1     equ 0A010h          ; pass-1 rows, 64 bytes each
REC2     equ 0AC00h          ; pass-2 rows
REC3     equ 0B800h          ; pass-3 rows (over pass 1's buffers at C000h, unused by then)
STRIDE   equ 64

; header layout
H_MAGIC  equ HDR+0           ; "F37D"
H_PROG   equ HDR+4           ; row counter (both passes), bumped at each row's start
H_DONE   equ HDR+5           ; 1 / 2 pass 1 / 2 done, 9 all done
H_KEYS   equ HDR+6           ; 1 / 2: harness, type the keys; harness writes 81h / 82h when it has
H_RAMOK  equ HDR+7           ; 1 RAM in pages 0-2 answered, 0 not (pass 2 then skipped)
H_PS3    equ HDR+8           ; page 3's primary slot
H_SS3    equ HDR+9           ; its secondary slot, or 0FFh when not expanded
H_NROWS  equ HDR+10          ; rows per pass

; row record layout
R_FUNC   equ 0
R_STAT   equ 1               ; 0 returned, 1 trap, 2 hang, 3 skipped
R_TRAP   equ 2               ; the page-0 entry reached (word)
R_AF     equ 4
R_BC     equ 6
R_DE     equ 8
R_HL     equ 10
R_INTS   equ 12              ; interrupts taken through our $0038 during the row (passes 2, 3)
R_IFF    equ 14              ; 1 interrupts enabled after the call returned, 0 disabled, FFh no return
R_SPX    equ 15              ; 1 the call returned with SP not where it was (the probe restores it)
R_ROW    equ 13
R_FCB    equ 16              ; 37 bytes of the FCB after the row
R_DMA    equ 53              ; first 11 bytes of the pass's DMA after the row

        org 0C800h               ; page 3: the ROM switches page 2 itself (RDABS / WRABS, run 7)

; --- $C800: what our $0005 jumps to, so ($0006) reads as a plausible TPA top ---
t5:     ld (trapx),bc        ; a BDOS call reached our $0005: keep its function number (C) and B
        ld (trapy),de
        ld hl,0005h+3
        push hl
        jp trap

start:  di
        ld hl,HDR
        ld de,HDR+1
        ld bc,16-1
        ld (hl),0
        ldir
        ld hl,REC1
        ld de,REC1+1
        ld bc,REC3+NROWS*64-REC1-1
        ld (hl),0
        ldir
        ld hl,magic
        ld de,H_MAGIC
        ld bc,4
        ldir
        ld a,NROWS
        ld (H_NROWS),a
        ; page 3's slot (it is RAM): primary from port A8h, secondary from (FFFFh) when expanded
        in a,(0A8h)
        ld (orig_a8),a
        rlca
        rlca
        and 3
        ld (H_PS3),a
        ld e,a
        ld d,0
        ld hl,FCB_REC
        add hl,de
        ld a,0FFh
        ld (H_SS3),a
        bit 7,(hl)
        jr z,noexp
        ld a,(0FFFFh)
        cpl
        ld (orig_ss),a
        rlca
        rlca
        and 3
        ld (H_SS3),a
noexp:
        ; ---- pass 1: E1, the BASIC environment ----
        ld a,(orig_a8)
        ld (env_a8),a
        ld a,0
        ld (env_exp),a           ; pass 1 never writes FFFFh
        ld hl,0C000h
        ld (base),hl
        ld hl,0C400h
        ld (blk),hl
        ld hl,REC1
        ld (recb),hl
        ld a,1
        ld (pass),a
        ei
        call run_pass
        ld a,1
        ld (H_DONE),a
        ; ---- pass 2: E2, RAM everywhere, our page 0 ----
        di
        ld a,(H_PS3)
        ld b,a
        add a,a
        add a,a
        or b                     ; ps*5
        ld b,a
        add a,a
        add a,a
        add a,a
        add a,a
        or b                     ; ps*55h
        ld (env_a8),a
        ld a,(H_SS3)
        cp 0FFh
        jr z,p2noexp
        ld b,a
        add a,a
        add a,a
        or b
        ld b,a
        add a,a
        add a,a
        add a,a
        add a,a
        or b
        ld (env_ss),a
        ld a,1
        ld (env_exp),a
p2noexp:
        call set_env
        ; RAM in pages 0-2?
        ld hl,0040h
        ld (hl),0A5h
        ld a,(hl)
        cp 0A5h
        jr nz,noram
        ld hl,4000h
        ld (hl),05Ah
        ld a,(hl)
        cp 05Ah
        jr nz,noram
        ld hl,8000h
        ld (hl),0C3h
        ld a,(hl)
        cp 0C3h
        jr nz,noram
        ld a,1
        ld (H_RAMOK),a
        call page0
        ld hl,0000h
        ld (base),hl
        ld hl,4000h
        ld (blk),hl
        ld hl,REC2
        ld (recb),hl
        ld a,2
        ld (pass),a
        call run_pass
        ld a,2
        ld (H_DONE),a
        ; ---- pass 3: E3, as E2 with a working CALLF at $0030 ----
        call page0
        ld a,0C3h
        ld (0030h),a
        ld hl,callf
        ld (0031h),hl
        ld a,0C3h
        ld (001Ch),a
        ld hl,cslt
        ld (001Dh),hl
        ld a,0C3h
        ld (0024h),a
        ld hl,enslt
        ld (0025h),hl
        ld hl,intfw
        ld (0039h),hl
        ld hl,REC3
        ld (recb),hl
        ld a,3
        ld (pass),a
        call run_pass
noram:  ; back to the slots BASIC had, and stop
        di
        ld a,(env_exp)
        or a
        jr z,nr1
        ld a,(orig_ss)
        ld (0FFFFh),a
nr1:    ld a,(orig_a8)
        out (0A8h),a
        ld a,9
        ld (H_DONE),a
        ei
fin:    jr fin

; ---- the slots of the current pass ----
set_env:
        ld a,(env_exp)
        or a
        jr z,se1
        ld a,(env_ss)
        ld (0FFFFh),a
se1:    ld a,(env_a8)
        out (0A8h),a
        ret

; ---- our page 0: every entry a trap; $0038 counts and returns; $0005 -> t5 ($0006 = C800h) ----
page0:  ld hl,0000h
        ld de,0001h
        ld bc,0100h-1
        ld (hl),0
        ldir
        ld hl,p0ent
p0lp:   ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        cp 0FFh
        jr z,p0x
        ld a,0CDh                ; CALL trap
        ld (de),a
        inc de
        ld a,trap & 0FFh
        ld (de),a
        inc de
        ld a,trap / 256
        ld (de),a
        jr p0lp
p0x:    ld hl,sswt
        ld de,SSW
        ld bc,sswe-sswt
        ldir
        ld a,0C3h
        ld (0005h),a
        ld hl,t5
        ld (0006h),hl
        ld a,0C3h
        ld (0038h),a
        ld hl,intst
        ld (0039h),hl
        ret
p0ent:  dw 0000h, 0008h, 000Ch, 0010h, 0014h, 0018h, 001Ch, 0020h, 0024h, 0028h, 002Ch, 0030h, 0034h
        dw 0FFFFh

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

intst:  push af
        in a,(099h)
        ld a,(ints)
        inc a
        ld (ints),a
        pop af
        ei
        ret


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
        call SSW                 ; L = the register as it was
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
        call SSW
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
        call SSW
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

; ---- a page-0 entry was reached: record it, abandon the row ----
trap:   pop hl                   ; entry + 3
        dec hl
        dec hl
        dec hl
        ld (trapat),hl
        ld a,1
        ld (stat),a
        jp resume

; the harness sets PC here when a row has not returned for 10 s
hang_res:
        di
        ld a,2
        ld (stat),a
        ld hl,0
        ld (trapat),hl
        jp resume

resume: ld sp,(row_sp)
        call set_env
        ld a,(pass)
        cp 1
        jr nz,res2
        ei
res2:   ld hl,0
        ld (r_af),hl
        ld (r_bc),hl
        ld (r_de),hl
        ld hl,(trapx)
        ld (r_hl),hl
        ld a,0FFh
        ld (r_iff),a
        jp row_fin

; ---- one pass over the table ----
run_pass:
        ld hl,(base)
        ld de,0040h
        add hl,de
        ld (hl),'R'
        inc hl
        ld (hl),'S'
        inc hl
        ld (hl),'$'
        ld hl,rows
        ld (rowp),hl
        xor a
        ld (rowi),a
rp_lp:  ld hl,(rowp)
        ld a,(hl)
        cp 0FFh
        ret z
        call run_row
        ld hl,(rowp)
        ld de,10
        add hl,de
        ld (rowp),hl
        ld hl,rowi
        inc (hl)
        jr rp_lp

; entry: (rowp) -> func, kind, name, flags, rr, pad, de(2), hl(2)
run_row:
        ld hl,H_PROG
        inc (hl)
        ; record pointer
        ld a,(rowi)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl                ; *64
        ld de,(recb)
        add hl,de
        ld (recp),hl
        ld ix,(rowp)
        ld a,(ix+0)
        ld (hl),a                ; R_FUNC
        ld de,R_ROW
        add hl,de
        ld a,(rowi)
        ld (hl),a
        xor a
        ld (stat),a
        ld (ints),a
        ld hl,0
        ld (trapat),hl
        ld (r_af),hl
        ld (r_bc),hl
        ld (r_de),hl
        ld (r_hl),hl
        ld (trapx),hl
        ld (r_spx),a
        ; skipped in this pass?
        ld a,(ix+3)
        and 50h
        jr z,rr_p2ok
        ld a,(pass)
        cp 2
        jr z,rr_p2ok
        ld a,3
        ld (stat),a
        jp row_rec
rr_p2ok:
        ; FCB name
        ld a,(ix+2)
        or a
        call nz,set_name
        ld a,(ix+3)
        bit 0,a
        jr z,rr_nrs
        ld hl,(base)
        ld de,005Ch+14
        add hl,de
        ld (hl),64
        inc hl
        ld (hl),0
rr_nrs: ld a,(ix+3)
        bit 1,a
        jr z,rr_nrr
        ld hl,(base)
        ld de,005Ch+33
        add hl,de
        ld a,(ix+4)
        ld (hl),a
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0
rr_nrr: ld a,(ix+3)
        bit 5,a
        jr z,rr_nbuf
        ld hl,(base)
        ld de,0040h
        add hl,de
        ld (hl),10               ; BUFIN: room for 10 characters
rr_nbuf:
        ld a,(ix+3)
        and 0Ch
        jr z,rr_nk
        rrca
        rrca                     ; 1 or 2
        ld b,a
        ld a,(pass)
        cp 2
        jr z,rr_kdi
        ei                       ; passes 1 and 3: let the key scan run ($F37D returns with interrupts off)
rr_kdi: ld a,b
        ld (H_KEYS),a
        or 80h
        ld b,a
rr_kw:  ld a,(H_KEYS)            ; wait until the harness has typed them
        cp b
        jr nz,rr_kw
        ld bc,0                  ; and give the key scan a moment
rr_kd:  ex (sp),hl
        ex (sp),hl
        dec bc
        ld a,b
        or c
        jr nz,rr_kd
rr_nk:
        ; registers
        ld a,(ix+1)
        ld hl,(base)
        ld de,005Ch
        cp 1
        jr z,rr_de
        ld de,0080h
        cp 2
        jr z,rr_de
        ld de,0040h
        cp 4
        jr z,rr_de
        ld hl,(blk)
        ld de,0
        cp 3
        jr z,rr_de
        ld l,(ix+6)              ; literal
        ld h,(ix+7)
        jr rr_de2
rr_de:  add hl,de
rr_de2: ex de,hl
        ld l,(ix+8)
        ld h,(ix+9)
        ld c,(ix+0)
        ld (row_sp),sp
        call BDOSB
        ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        push af
        pop hl
        ld (r_af),hl
        ld a,i                   ; IFF2 after the return; an interrupt accepted during LD A,I reads 0, so read twice
        jp pe,iff_on
        ld a,i
        jp pe,iff_on
        xor a
        jr iff_st
iff_on: ld a,1
iff_st: ld (r_iff),a
        ld (r_sp),sp
        ld hl,(r_sp)
        ld de,(row_sp)
        or a
        sbc hl,de
        ld a,h
        or l
        jr z,row_fin
        ld a,1
        ld (r_spx),a
row_fin:
        ld sp,(row_sp)           ; whatever the call did to SP, the probe goes on from its own frame
        ld a,(pass)              ; passes 2 and 3 keep interrupts off whatever the ROM did
        cp 1
        jr z,row_rec
        di
row_rec:
        ld ix,(recp)
        ld a,(stat)
        ld (ix+R_STAT),a
        ld hl,(trapat)
        ld (ix+R_TRAP),l
        ld (ix+R_TRAP+1),h
        ld hl,(r_af)
        ld (ix+R_AF),l
        ld (ix+R_AF+1),h
        ld hl,(r_bc)
        ld (ix+R_BC),l
        ld (ix+R_BC+1),h
        ld hl,(r_de)
        ld (ix+R_DE),l
        ld (ix+R_DE+1),h
        ld hl,(r_hl)
        ld (ix+R_HL),l
        ld (ix+R_HL+1),h
        ld a,(ints)
        ld (ix+R_INTS),a
        ld a,(r_iff)
        ld (ix+R_IFF),a
        ld a,(r_spx)
        ld (ix+R_SPX),a
        ; FCB and DMA snapshots
        ld hl,(base)
        ld de,005Ch
        add hl,de
        push ix
        pop de
        push hl
        ld hl,R_FCB
        add hl,de
        ex de,hl
        pop hl
        ld bc,37
        ldir
        ld hl,(base)
        ld de,0080h
        ld iy,(rowp)
        ld a,(iy+1)
        cp 4
        jr nz,snap_dma
        ld de,0040h              ; STROUT / BUFIN rows: their buffer instead
snap_dma:
        add hl,de
        push ix
        pop de
        push hl
        ld hl,R_DMA
        add hl,de
        ex de,hl
        pop hl
        ld bc,11
        ldir
        ret

; FCB at base+5Ch: drive 0, name (A = index into names), the rest 0; index 5 = rename NEWFILE.TMP -> RENAMED.TMP
set_name:
        push af
        ld hl,(base)
        ld de,005Ch
        add hl,de
        push hl
        ld (hl),0
        ld d,h
        ld e,l
        inc de
        ld bc,36
        ldir
        pop hl
        pop af
        cp 5
        jr nz,sn1
        push hl
        ld a,3
        call sn_cp
        pop hl
        ld de,16
        add hl,de
        ld a,4
sn1:    ; copy name A to (hl+1)
sn_cp:  inc hl
        ex de,hl
        dec a
        ld l,a
        ld h,0
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,bc
        add hl,bc
        add hl,bc                ; *11
        ld bc,names
        add hl,bc
        ld bc,11
        ldir
        ret

names:  db "????????DAT"         ; 1
        db "SECOND  DAT"         ; 2
        db "NEWFILE TMP"         ; 3
        db "RENAMED TMP"         ; 4

; func, kind (0 literal, 1 FCB, 2 DMA, 3 block buffer, 4 base+40h), name, flags, rr, pad, de, hl
; flags: 1 FCB record size 64, 2 set the random record to rr, 4 / 8 type keys 1 / 2 first, 10h pass 2 only,
;        20h BUFIN buffer header, 40h with 10h: pass 2 only (TERM0 starts Disk BASIC's warm start from E3, run 10;
;        under MSX-DOS function 0 never reaches the ROM: MSXDOS.SYS's own warm boot answers it)
rows:
        db 01Ah,2,0,0,0,0
        dw 0,0
        db 00Ch,0,0,0,0,0
        dw 0,0
        db 019h,0,0,0,0,0
        dw 0,0
        db 018h,0,0,0,0,0
        dw 0,0
        db 00Eh,0,0,0,0,0
        dw 0,0
        db 02Ah,0,0,0,0,0
        dw 0,0
        db 02Ch,0,0,0,0,0
        dw 0,0
        db 02Eh,0,0,0,0,0
        dw 0,0
        db 00Bh,0,0,0,0,0
        dw 0,0
        db 002h,0,0,0,0,0
        dw 0051h,0
        db 009h,4,0,0,0,0
        dw 0,0
        db 006h,0,0,0,0,0
        dw 00FFh,0
        db 01Bh,0,0,0,0,0
        dw 0,0
        db 011h,1,1,0,0,0
        dw 0,0
        db 012h,1,0,0,0,0
        dw 0,0
        db 00Fh,1,2,0,0,0
        dw 0,0
        db 014h,1,0,0,0,0
        dw 0,0
        db 023h,1,0,0,0,0
        dw 0,0
        db 024h,1,0,0,0,0
        dw 0,0
        db 021h,1,0,2,1,0
        dw 0,0
        db 01Ah,3,0,0,0,0
        dw 0,0
        db 027h,1,0,3,0,0
        dw 0,3
        db 01Ah,2,0,0,0,0
        dw 0,0
        db 010h,1,0,0,0,0
        dw 0,0
        db 016h,1,3,0,0,0
        dw 0,0
        db 015h,1,0,0,0,0
        dw 0,0
        db 01Ah,3,0,0,0,0
        dw 0,0
        db 026h,1,0,3,0,0
        dw 0,2
        db 01Ah,2,0,0,0,0
        dw 0,0
        db 022h,1,0,2,5,0
        dw 0,0
        db 028h,1,0,2,7,0
        dw 0,0
        db 010h,1,0,0,0,0
        dw 0,0
        db 017h,1,5,0,0,0
        dw 0,0
        db 013h,1,4,0,0,0
        dw 0,0
        db 02Fh,0,0,0,0,0
        dw 1,0100h
        db 030h,0,0,0,0,0
        dw 1,0100h
        ; the same two with the sector buffer in page 3 (C400h): VG / NMS 8250 hang or err with it at $0080 (run 12)
        db 01Ah,0,0,0,0,0
        dw 0C400h,0
        db 02Fh,0,0,0,0,0
        dw 1,0100h
        db 030h,0,0,0,0,0
        dw 1,0100h
        db 01Ah,2,0,0,0,0
        dw 0,0
        db 02Bh,0,0,0,0,0
        dw 0C1Fh,1999
        db 02Dh,0,0,0,0,0
        dw 3800h,0C22h
        db 00Dh,0,0,0,0,0
        dw 0,0
        db 001h,0,0,4,0,0
        dw 0,0
        db 008h,0,0,0,0,0
        dw 0,0
        db 00Ah,4,0,28h,0,0
        dw 0,0
        db 000h,0,0,50h,0,0
        dw 0,0
        db 0FFh
NROWS   equ ($ - rows - 1) / 10

magic:  db "F37D"

; ---- variables ----
orig_a8: db 0
orig_ss: db 0
env_a8: db 0
env_ss: db 0
env_exp: db 0
pass:   db 0
base:   dw 0
blk:    dw 0
recb:   dw 0
recp:   dw 0
rowp:   dw 0
rowi:   db 0
row_sp: dw 0
stat:   db 0
ints:   db 0
trapat: dw 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_iff:  db 0
r_spx:  db 0
r_sp:   dw 0
trapx:  dw 0
trapy:  dw 0
cf_af:  dw 0
cf_bc:  dw 0
cf_de:  dw 0
cf_hl:  dw 0
cf_slot: db 0

        end start
