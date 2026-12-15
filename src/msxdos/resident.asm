; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS's resident part, assembled for $D606 (docs/build-design.md section 3); msxdos.asm copies it there.
; Labels other code uses start with r_.

        include "../inc/msxdos.inc"

        org TPAEND

; ---- $D606: a jump table, the BDOS entry first (decision 7a) ----
r_base: jp r_bdos               ; $D606, the $0005 target
        jp r_wboot              ; $D609
        ds CK_START-$, 0
        ds CELLEND+1-CK_START, 0  ; $D613-$D658: COMMAND.COM's cells (start writes them)

; ---- page 0: everything but $0003-$0004, which a program's bytes survive in (build-design 3.4) ----
r_p0in: ld a,0C3h
        ld (0000h),a
        ld hl,r_wboot
        ld (0001h),hl
        ld (0005h),a
        ld hl,r_base
        ld (0006h),hl
        ld hl,p0tab
p0in1:  ld a,(hl)
        cp 0FFh
        jr z,p0in2
        ld e,a
        ld d,0
        inc hl
        ld a,0C3h
        ld (de),a
        inc de
        ldi
        ldi
        jr p0in1
p0in2:  ld hl,sswt
        ld de,SSW
        ld bc,sswe-sswt
        ldir
        ret

p0tab:  db 0Ch
        dw rdslt                ; RDSLT
        db 14h
        dw wrslt                ; WRSLT
        db 1Ch
        dw cslt                 ; CALSLT
        db 24h
        dw enslt                ; ENASLT
        db 30h
        dw callf                ; CALLF (RST 30h)
        db 38h
        dw intr                 ; the interrupt: handed to the BIOS
        db 0FFh

; ---- the slot routines (MSX2 TH appendix 1), run from page 3 so they may switch pages 0-2 ----
; SSW, copied to page 0: B = A8h with page 3 on the slot to change, C = AND mask, D = OR value, H = A8h to restore;
; (FFFFh) := (its value AND C) OR D; returns L = its value before.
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

; sswx: SSW, then the new register value into SLTTBL ($FCC5 + the primary slot, MSX2 TH appendix 4): the BIOS keeps
; its copy of each expanded slot's register there and restores from it, so it must follow every change of ours
; (m1_warm_20261215.out: without it the CF-3300 lost page 0 in a program's STROUT). Clobbers A, E.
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

; RDSLT: A = slot, HL = address; returns A = the byte. WRSLT: the same, E = the byte. Interrupts off.
rdslt:  di
        ld (cf_slot),a
        push hl
        ld hl,rdh
        jr rw
wrslt:  di
        ld (cf_slot),a
        push hl
        ld hl,wrh
rw:     ld (cf_jp+1),hl
        pop hl
        ld a,h
        ld (cf_pg),a
        jp cf_core
rdh:    ld a,(hl)
        ret
wrh:    ld (hl),e
        ret

; CALLF: RST 30h / DB slot / DW address
callf:  di
        ex (sp),hl
        push af
        ld a,(hl)
        ld (cf_slot),a
        inc hl
        ld a,(hl)
        ld (cf_jp+1),a
        inc hl
        ld a,(hl)
        ld (cf_jp+2),a
        ld (cf_pg),a
        inc hl
        pop af
        ex (sp),hl
        jp cf_core

; CALSLT: IY high = slot, IX = address
cslt:   di
        push hl
        push ix
        pop hl
        ld (cf_jp+1),hl
        push af
        ld a,h
        ld (cf_pg),a
        push iy
        pop hl
        ld a,h
        ld (cf_slot),a
        pop af
        pop hl
        ; fall through

; cf_core: cf_slot, cf_pg (an address high byte: its page is switched) and cf_jp set; registers the caller's;
; (sp) = where to return. A target in page 3 runs where it is.
cf_core:
        push af
        ld a,(cf_pg)
        cp 0C0h
        jr c,cf_sw
        pop af
        jp cf_jp
cf_sw:  pop af
        ld (cf_hl),hl
        ld (cf_bc),bc
        ld (cf_de),de
        push af
        pop hl
        ld (cf_af),hl
        ld a,(cf_pg)
        rlca
        rlca
        and 3
        ld b,a                  ; the page
        ld a,(cf_slot)
        and 3
        ld d,a                  ; primary << 2p
        ld a,(cf_slot)
        rrca
        rrca
        and 3
        ld e,a                  ; secondary << 2p
        ld c,3                  ; mask << 2p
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
        push hl                 ; H = the old A8h, L = this page's mask
        ld a,(cf_slot)
        bit 7,a
        jr z,cf_nx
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
        call sswx
        pop de
        pop bc
        ld a,(cf_slot)
        or 80h
        ld h,a
        push hl                 ; H = slot | 80h, L = the register before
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
        pop de                  ; D = slot | 80h (0: no secondary to restore), E = the register before
        pop hl                  ; H = the old A8h, L = the page's mask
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
        ld b,a
        ld a,l
        cpl
        ld c,a
        ld a,e
        and l
        ld d,a
        call sswx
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
        out (0A8h),a
        ld hl,(cf_af)
        push hl
        pop af
        ld bc,(cf_bc)
        ld de,(cf_de)
        ld hl,(cf_hl)
        ret

; ENASLT: A = slot, H bits 7-6 = the page; selects it and leaves it. Page 3 (where we run) is left as it is.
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
        jr z,en_end
        ld a,(cf_slot)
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
        call sswx
        pop de
        pop bc
en_nx:  in a,(0A8h)
        ld h,a
        ld a,c
        cpl
        and h
        or d
        out (0A8h),a
en_end: pop af
        pop bc
        pop de
        pop hl
        ret

; $0038: the BIOS's own interrupt handler, through CALSLT to the main ROM's $0038
; The main ROM's handler runs with page 0 switched to the ROM: a stack in page 0 (a program may put it there) would be
; under the ROM while it pushes. Below $4000 we move to our own stack first: no BDOS call is under way then (r_bdos
; runs on SYSSTK, in page 3), and an interrupt nested in the ROM's handler finds SP in page 3 and stays where it is.
intr:   push af
        push hl
        ld hl,0
        add hl,sp
        ld a,h
        cp 40h
        jr nc,i_stay
        ld sp,SYSSTK
i_stay: push hl                 ; SP as it was, on whichever stack we are on now
        push ix
        push iy
        ld a,(EXPTBL)
        ld iyh,a
        ld ix,0038h
        call cslt
        pop iy
        pop ix
        pop hl
        ld sp,hl
        pop hl
        pop af
        ei
        ret

; ---- $0005: the BDOS, function in C (build-design 3.3) ----
r_bdos: ld (usrsp),sp
        ld sp,SYSSTK
        call r_disp
        ld sp,(usrsp)
        ei
        ret

; r_disp: one function, on our stack. Every function ends up in the disk ROM: at its de-facto entry (by RET after
; $F368, then $F36B), or through $F37D when its entry was never measured. FCB functions get a copy of the caller's
; 37-byte FCB at $DA40, copied back afterwards (program-environment.md).
r_disp: ld (rg_hl),hl
        ld (rg_de),de
        ld a,c
        or a
        jp z,r_wboot            ; function 00h: the warm boot
        cp NFN
        jp nc,d_none
        ld l,a
        ld h,0
        ld e,l
        ld d,h
        add hl,hl
        add hl,de
        ld de,ftab
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        ld (rg_kind),a
        bit 0,a
        jr z,d_nocp
        push de
        push bc
        ld hl,(rg_de)
        ld de,FCBBUF
        ld bc,37
        ldir
        pop bc
        pop de
d_nocp: ld a,d
        or e
        jr z,d_f37d
        ld hl,d_ret
        push hl
        push de                 ; the entry, entered by the RET below
        ld a,(rg_kind)
        bit 1,a
        jr z,d_con
        ld bc,0                 ; the FCB functions: BC = 0, DE = the copy
        ld de,FCBBUF
        jr d_go
d_con:  ld b,e                  ; the others: C = the function, B = the entry's low byte, DE the caller's
        ld de,(rg_de)
d_go:   ld hl,(rg_hl)
        call ROMP1
        ret
d_f37d: ld de,(rg_de)
        ld a,(rg_kind)
        bit 1,a
        jr z,d_f2
        ld de,FCBBUF
d_f2:   ld hl,(rg_hl)
        call F37D
        jr d_back
d_ret:  push af
        push bc
        push de
        push hl
        push ix
        push iy
        call RAMP1
        pop iy
        pop ix
        pop hl
        pop de
        pop bc
        pop af
d_back: push af
        ld a,(rg_kind)
        bit 0,a
        jr z,d_nob
        push bc
        push de
        push hl
        ld hl,FCBBUF
        ld de,(rg_de)
        ld bc,37
        ldir
        pop hl
        pop de
        pop bc
d_nob:  pop af
        ret
d_none: xor a                   ; not a function: A = 0, HL = 0
        ld h,a
        ld l,a
        ret

; per function: the de-facto entry (0: through $F37D) and its kind -- bit 0 copy the FCB in and out, bit 1 enter
; with BC = 0 and DE = the copy (rom-surface.md's entry table)
CON     equ 0
FCB     equ 3
NFN     equ 31h
ftab:   dw 0
        db CON                  ; 00 (the warm boot, above)
        dw 5445h
        db CON                  ; 01 CONIN
        dw 53A7h
        db CON                  ; 02 CONOUT
        dw 0
        db CON                  ; 03 AUXIN
        dw 0
        db CON                  ; 04 AUXOUT
        dw 0
        db CON                  ; 05 LSTOUT
        dw 5454h
        db CON                  ; 06 DIRIO
        dw 0
        db CON                  ; 07 raw input
        dw 0
        db CON                  ; 08 input, no echo
        dw 0F1C9h
        db CON                  ; 09 STROUT
        dw 0
        db CON                  ; 0A BUFIN
        dw 543Ch
        db CON                  ; 0B CONST
        dw 41EFh
        db CON                  ; 0C VERSION
        dw 509Fh
        db CON                  ; 0D DSKRST
        dw 50D5h
        db CON                  ; 0E SELDSK
        dw 4462h
        db FCB                  ; 0F FOPEN
        dw 456Fh
        db FCB                  ; 10 FCLOSE
        dw 4FB8h
        db FCB                  ; 11 SFIRST
        dw 5006h
        db 2                    ; 12 SNEXT: the copy SFIRST left, no FCB of the caller's
        dw 0
        db FCB                  ; 13 FDEL (entry not seen)
        dw 4775h
        db FCB                  ; 14 RDSEQ
        dw 477Dh
        db FCB                  ; 15 WRSEQ
        dw 461Dh
        db FCB                  ; 16 FMAKE
        dw 4392h
        db FCB                  ; 17 FREN
        dw 504Eh
        db CON                  ; 18 LOGIN
        dw 50C4h
        db CON                  ; 19 CURDRV
        dw 5058h
        db CON                  ; 1A SETDTA
        dw 505Dh
        db CON                  ; 1B ALLOC
        dw 0
        db CON                  ; 1C
        dw 0
        db CON                  ; 1D
        dw 0
        db CON                  ; 1E
        dw 0
        db CON                  ; 1F
        dw 0
        db CON                  ; 20
        dw 4788h
        db FCB                  ; 21 RDRND
        dw 4793h
        db FCB                  ; 22 WRRND
        dw 501Eh
        db FCB                  ; 23 FSIZE
        dw 50C8h
        db FCB                  ; 24 SETRND
        dw 0
        db CON                  ; 25
        dw 47BEh
        db FCB                  ; 26 WRBLK
        dw 47B2h
        db FCB                  ; 27 RDBLK
        dw 47D1h
        db FCB                  ; 28 WRZER
        dw 0
        db CON                  ; 29
        dw 553Ch
        db CON                  ; 2A GDATE
        dw 5552h
        db CON                  ; 2B SDATE
        dw 55DBh
        db CON                  ; 2C GTIME
        dw 55E6h
        db CON                  ; 2D STIME
        dw 55FFh
        db CON                  ; 2E VERIFY
        dw 46BAh
        db CON                  ; 2F RDABS
        dw 4720h
        db CON                  ; 30 WRABS

; ---- the warm boot (build-design 3.4) ----
r_wboot:
        di
        ld sp,SYSSTK
        call r_p0in
        call RAMP1
        ld de,DEFDMA
        ld c,1Ah
        call r_disp
        ld hl,(CK_LEN)
        ld a,h
        or l
        jr z,r_load             ; nothing registered
        ld b,h
        ld c,l
        ld hl,(CK_START)
        ld de,0
wb_sum: ld a,(hl)
        add a,e
        ld e,a
        inc hl
        ld a,(hl)
        adc a,d
        ld d,a
        inc hl
        dec bc
        ld a,b
        or c
        jr nz,wb_sum
        ld hl,(CK_SUM)
        or a
        sbc hl,de
        jr nz,r_load
        ld hl,(CK_START)        ; passing: HL = the start, DE = the sum, BC = 0, AF = $0042, SP = $DC00
        ld bc,0
        ld ix,(r_dpbb)
        ld iy,FCBBUF
        push de
        ld de,0042h
        push de
        pop af
        pop de
        ld sp,SYSSTK
        ei
        jp (hl)

; ---- load COMMAND.COM from the default drive and enter it at $0100 (build-design 3.2 step 5, 3.5) ----
r_load: ld hl,LDFCB
        ld (hl),0
        ld de,LDFCB+1
        ld bc,36
        ldir
        ld hl,cmdnam
        ld de,LDFCB+1
        ld bc,11
        ldir
        ld de,LDFCB
        ld c,0Fh
        call r_disp             ; FOPEN
        or a
        jr nz,ld_ask
        ld (dpba),ix            ; drive A's DPB, as FOPEN leaves it (rom-surface.md)
        ld hl,1
        ld (LDFCB+14),hl        ; record size 1: RDBLK counts bytes
        ld de,TPA
        ld c,1Ah
        call r_disp
        ld de,LDFCB
        ld hl,0D500h
        ld c,27h
        call r_disp             ; RDBLK: HL = the bytes read
        push hl
        ld de,DEFDMA
        ld c,1Ah
        call r_disp
        pop hl
        ld b,h                  ; BC = HL = the length, DE = 0, IX = drive A's DPB, IY = the FCB, AF = $0100
        ld c,l
        ld de,0
        ld ix,(dpba)
        ld iy,LDFCB
        ld sp,SYSSTK
        push hl
        ld hl,0100h
        push hl
        pop af
        pop hl
        ei
        jp TPA
ld_ask: ld de,reltxt
        ld c,9
        call r_disp
        ld c,8
        call r_disp             ; a key, no echo
        jr r_load

; ---- the handlers the ROM reaches through $F323 and $F325 (slice 3 makes them whole) ----
r_dskv: dw dskerr
r_brkv: dw r_wboot              ; Ctrl-C: the program ends, as at the warm boot
dskerr: ld c,2                  ; abort
        ret

cmdnam: db "COMMAND COM"
reltxt: db 13, 10, "Insert DOS disk in default drive", 13, 10, "and strike any key when ready", 13, 10, "$"

r_end:                          ; the code ends here
r_fend  equ r_end

usrsp   equ VARS                ; the variables, not in the file
rg_hl   equ VARS+2
rg_de   equ VARS+4
rg_kind equ VARS+6
cf_af   equ VARS+7
cf_bc   equ VARS+9
cf_de   equ VARS+11
cf_hl   equ VARS+13
cf_slot equ VARS+15
cf_pg   equ VARS+16
dpba    equ VARS+17
r_dpbb  equ VARS+19
cf_jp   equ VARS+21             ; JP nn, the JP written at the start
FCBBUF  equ VARS+24             ; the FCB copy the ROM works on (Microsoft's lies at $DA40; ours among the variables)
r_vend  equ FCBBUF+37
