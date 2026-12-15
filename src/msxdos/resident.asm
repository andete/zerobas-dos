; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS's resident part, assembled for $D606 (docs/build-design.md section 3); msxdos.asm copies it there.
; Labels other code uses start with r_.

        include "../inc/msxdos.inc"
        include "../../build/restext.lbl"

        org TPAEND

; ---- $D606: a jump table, the BDOS entry first (decision 7a) ----
r_base: jp r_bdos               ; $D606, the $0005 target
        jp r_wboot              ; $D609
t_nl:   db 13, 10+80h           ; two of the handler's texts fill the gap
t_dk:   db "Dis", "k"+80h
        ds CK_START-$, 0
        ds CELLEND+1-CK_START, 0  ; $D613-$D658: COMMAND.COM's cells (start writes them)

; ---- page 0: everything but $0003-$0004, which a program's bytes survive in (build-design 3.4) ----
r_p0in: ld hl,p0tab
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

p0tab:  db 00h
        dw r_wboot              ; the warm boot
        db 05h
        dw r_base               ; the BDOS; ($0006) = $D606
        db 0Ch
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
        jr cf_core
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
        jr cf_core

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
; (sp) = where to return. A target in page 3 runs where it is. The page and the slot's register come back as they
; were for this page's bits only.
cf_core:
        push af
        ld a,(cf_pg)
        cp 0C0h
        jr c,cf_sw
        pop af
        jp cf_jp
cf_sw:  pop af
        call cf_sv
        ld a,(cf_pg)
        rlca
        rlca
        and 3
        ld b,a
        call sel
        push hl                 ; H = A8h before, L = the register before
        push bc                 ; C = the page's mask
        ld a,(cf_slot)
        push af
        call cf_rg
        call cf_jp
        di
        call cf_sv
        pop af                  ; the slot
        pop bc
        pop hl
        bit 7,a
        jr z,cf_nr
        push hl
        push bc
        and 3
        rrca
        rrca
        ld d,a
        in a,(0A8h)
        ld h,a
        and 3Fh
        or d
        ld b,a                  ; A8h with page 3 on the primary
        ld a,l
        and c
        ld d,a                  ; this page's bits as they were
        ld a,c
        cpl
        ld c,a
        call sswx
        pop bc
        pop hl
cf_nr:  in a,(0A8h)
        ld b,a
        ld a,c
        cpl
        and b
        ld b,a
        ld a,h
        and c
        or b
        out (0A8h),a
cf_rg:  ld hl,(cf_af)               ; the registers, from cf_*
        push hl
        pop af
        ld bc,(cf_bc)
        ld de,(cf_de)
        ld hl,(cf_hl)
        ret
cf_sv:  ld (cf_hl),hl            ; the registers, to cf_*
        ld (cf_bc),bc
        ld (cf_de),de
        push af
        pop hl
        ld (cf_af),hl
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
        call nz,sel
        pop af
        pop bc
        pop de
        pop hl
        ret

; sel: switch page B (0-2) to the slot in cf_slot (MSX2 TH slot id: bit 7 expanded, bits 3-2 secondary, 1-0
; primary). Returns H = A8h before, L = the slot's secondary register before (expanded slots only), C = the page's
; bits in A8h / the secondary register. Clobbers AF, B, DE.
sel:    ld a,(cf_slot)
        ld e,a
        and 3
        ld d,a                  ; the primary << 2p
        ld a,e
        rrca
        rrca
        and 3
        ld e,a                  ; the secondary << 2p
        ld c,3                  ; the mask << 2p
        sla b
        inc b                   ; B = 2p + 1: 2p single shifts
        jr sel0
sel1:   sla c
        sla d
        sla e
sel0:   djnz sel1
        in a,(0A8h)
        ld h,a
        ld a,(cf_slot)
        bit 7,a
        jr z,sel2
        and 3
        rrca
        rrca
        ld l,a
        push bc
        push de
        ld a,h
        and 3Fh
        or l
        ld b,a                  ; A8h with page 3 on the primary
        ld a,c
        cpl
        ld c,a
        ld d,e
        call sswx               ; L = the register before
        pop de
        pop bc
sel2:   ld a,c
        cpl
        and h
        or d
        out (0A8h),a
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
    if defined RDS
        pop hl                  ; m1_rdseq.sh's experiment only: the ROM entered with d_ret alone above SYSSTK-2
        ld (0DB30h),hl
    endif
        ld (rg_de),de
        ld a,c
        or a
        jp z,r_wboot            ; function 00h: the warm boot
        cp NFN
        jp nc,d_none
        ld b,2                  ; the kind (bit 0: copy the FCB in and out, bit 1: BC = 0, DE = the copy): SNEXT 2
        cp 12h
        jr z,d_k
        inc b                   ; FCB functions 3: 0Fh-17h, 21h-24h, 26h-28h
        sub 0Fh
        cp 9
        jr c,d_k
        sub 12h
        cp 8
        jr nc,d_kc
        cp 4
        jr nz,d_k
d_kc:   ld b,0                  ; the rest 0
d_k:    ld a,b
        ld (rg_kind),a
        ld l,c
        ld h,0
        add hl,hl
        ld de,ftab
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        bit 0,a
        jr z,d_nocp
        push de
        push bc
        ld hl,(rg_de)
        ld de,FCBBUF
    if defined RDN
        ld a,c                  ; m1_rdseq.sh's experiment only: RDSEQ copies RDN bytes in
        ld bc,37
        cp 14h
        jr nz,$+5
        ld bc,RDN
    else
        ld bc,37
    endif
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
    if defined RDA
        ld a,RDA                ; m1_rdseq.sh's experiment only
    endif
        jr d_go
d_con:  ld b,e                  ; the others: C = the function, B = the entry's low byte, DE the caller's
        ld de,(rg_de)
d_go:
    if defined RDF0
        ld a,0                  ; m1_rdseq.sh RDF=0 only: the experiment that found it
    else
        ld a,1                  ; the ROM's flag cell: set before every entry (rom-surface.md, m1_rdseq_20261215.out:
    endif
        ld (F306),a             ; left 0, RDSEQ ends after one record); the ROM's handler clears it or leaves it
        ld hl,(rg_hl)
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
        ld a,(F306)             ; still set: HL := B, A, as $F37D returns it (m1_regs_20261215.out)
        or a
        jr z,d_r1
        pop hl
        push hl
        ld l,h
        ld h,b
d_r1:   push bc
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
    if defined RDS
        push hl
        ld hl,(0DB30h)
        ex (sp),hl
    endif
        ret
d_none: xor a                   ; not a function: A = 0, HL = 0
        ld h,a
        ld l,a
        ret

; per function: the de-facto entry (0: through $F37D), rom-surface.md's entry table; the kind comes from the number
NFN     equ 31h
ftab:
        dw 0               ; 00 (the warm boot, above)
        dw 5445h           ; 01 CONIN
        dw 53A7h           ; 02 CONOUT
        dw 0               ; 03 AUXIN
        dw 0               ; 04 AUXOUT
        dw 0               ; 05 LSTOUT
        dw 5454h           ; 06 DIRIO
        dw 0               ; 07 raw input
        dw 0               ; 08 input, no echo
        dw 0F1C9h          ; 09 STROUT
        dw 0               ; 0A BUFIN
        dw 543Ch           ; 0B CONST
        dw 41EFh           ; 0C VERSION
        dw 509Fh           ; 0D DSKRST
        dw 50D5h           ; 0E SELDSK
        dw 4462h           ; 0F FOPEN
        dw 456Fh           ; 10 FCLOSE
        dw 4FB8h           ; 11 SFIRST
        dw 5006h           ; 12 SNEXT: the copy SFIRST left, no FCB of the caller's
        dw 0               ; 13 FDEL (entry not seen)
    if defined RDX
        dw 0               ; 14 RDSEQ through $F37D: m1_rdseq.sh's experiment only
    else
        dw 4775h           ; 14 RDSEQ
    endif
        dw 477Dh           ; 15 WRSEQ
        dw 461Dh           ; 16 FMAKE
        dw 4392h           ; 17 FREN
        dw 504Eh           ; 18 LOGIN
        dw 50C4h           ; 19 CURDRV
        dw 5058h           ; 1A SETDTA
        dw 505Dh           ; 1B ALLOC
        dw 0               ; 1C
        dw 0               ; 1D
        dw 0               ; 1E
        dw 0               ; 1F
        dw 0               ; 20
        dw 4788h           ; 21 RDRND
        dw 4793h           ; 22 WRRND
        dw 501Eh           ; 23 FSIZE
        dw 50C8h           ; 24 SETRND
        dw 0               ; 25
        dw 47BEh           ; 26 WRBLK
        dw 47B2h           ; 27 RDBLK
        dw 47D1h           ; 28 WRZER
        dw 0               ; 29
        dw 553Ch           ; 2A GDATE
        dw 5552h           ; 2B SDATE
        dw 55DBh           ; 2C GTIME
        dw 55E6h           ; 2D STIME
        dw 55FFh           ; 2E VERIFY
        dw 46BAh           ; 2F RDABS
        dw 4720h           ; 30 WRABS

; ---- the warm boot (build-design 3.4) ----
r_wboot:
        di
        ld sp,SYSSTK
        call r_p0in
        call RAMP1
        call sdma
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
        ld hl,(CK_START)        ; passing: HL = the start, DE = the sum, BC = 0 (the loop's end), AF = $0042, SP = $DC00
        ld ix,(r_dpbb)
        ld iy,FCBBUF            ; (Microsoft's: $DA40, its FCB copy; ours is the reload's FCB)
        sub a                   ; AF = $0042: A = 0, Z and N set
        ei                      ; SP = $DC00: set at r_wboot, every push since popped
        jp (hl)

; ---- load COMMAND.COM from the default drive and enter it at $0100 (build-design 3.2 step 5, 3.5) ----
r_load: ld hl,cmdnam            ; the FCB: drive 0 (the default), the name, the rest 0
        ld de,LDFCB
        ld bc,12
        ldir
        xor a
        ld b,37-12
ld_z:   ld (de),a
        inc de
        djnz ld_z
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
        call sdma
        pop hl
        ld b,h                  ; BC = HL = the length, DE = 0, IX = drive A's DPB, IY = the FCB, AF = $0100
        ld c,l
        ld de,0
        ld ix,(dpba)
        ld iy,LDFCB             ; SP = $DC00: r_load is entered with it, every push since popped
        ld a,1
        or a                    ; AF = $0100: no flag set
        ei
        jp TPA
ld_ask: ld hl,reltxt
        call pstr
        ld c,8
        call r_disp             ; a key, no echo
        jr r_load

sdma:   ld de,DEFDMA            ; the DMA back to $0080
        ld c,1Ah
        jp r_disp

; ---- the handlers the ROM reaches through $F323 and $F325 ----
r_dskv: dw dskerr
r_brkv: dw brk

; brk: Ctrl-C (the ROM jumps here through $F325: SP = $DBF8, every page RAM, interrupts off). "^C" at the cursor, as
; Microsoft's shows it (session_ctrl: "LIST     ^C", then COMMAND.COM's prompt on the next row), then the warm boot.
brk:    ld hl,t_cc
        call pstr
        jp r_wboot

; dskerr: the ROM calls it on a disk error (rom-surface.md), every page RAM, interrupts off, on our stack, in the
; middle of a BDOS call: A = the drive, C = the code (bit 0: writing), B = 1 or the media byte (not read). Prints the
; line for C, asks unless the code needs no answer, returns C = 2 abort, 1 retry, 0 ignore. It prints through
; r_disp, so the outer call's rg_de / rg_kind (read after the ROM returns) are kept around it.
dskerr: push ix
        push iy
        ld hl,(rg_de)
        push hl
        ld hl,(rg_kind)
        push hl
        add a,'A'
        ld d,a
        ld e,c
        push de                 ; D = the drive letter, E = the code
        call crlf
        pop de                  ; (pstr leaves its last character in E)
        push de
        ld a,e
        ld hl,t_bf              ; FEh / FFh: "Bad FAT, drive d"
        cp 0FEh
        jr nc,de_dv
        ld hl,t_um
        cp 0Ah
        jr z,de_k
        and 0FEh
        ld hl,t_wp
        jr z,de_k
        ld hl,t_nr
        cp 2
        jr z,de_k
        ld hl,t_dk              ; every other code
de_k:   call pstr
        ld hl,t_er
        call pstr
        pop de
        push de
        ld hl,t_rd
        bit 0,e
        jr z,de_rw
        ld hl,t_wr
de_rw:  call pstr
        ld hl,t_dv
de_dv:  call pstr
        pop de
        push de
        ld e,d
        ld c,2
        call r_disp             ; the drive letter
        call crlf
        pop de
        ld c,2                  ; Bad FAT and 0Ah: abort, no question
        ld a,e
        cp 0FEh
        jr nc,de_x
        cp 0Ah
        jr z,de_x
de_q:   ld hl,t_q
        call pstr
        ld c,1
        call r_disp             ; CONIN: the key, echoed
        push af
        call crlf
        pop af
        and 0DFh                ; a, r, i as A, R, I (not measured on the references)
        ld c,2
        cp 'A'
        jr z,de_x
        dec c
        cp 'R'
        jr z,de_x
        dec c
        cp 'I'
        jr nz,de_q              ; any other key: the question again
de_x:   pop hl
        ld (rg_kind),hl
        pop hl
        ld (rg_de),hl
        pop iy
        pop ix
        ret

; pstr: print HL's text up to its character with bit 7 set. crlf: a new line.
crlf:   ld hl,t_nl
pstr:   ld a,(hl)
        push af
        and 7Fh
        ld e,a
        push hl
        ld c,2
        call r_disp
        pop hl
        pop af
        inc hl
        rla
        jr nc,pstr
        ret

t_er:   db " erro", "r"+80h
t_rd:   db " readin", "g"+80h
t_wr:   db " writin", "g"+80h
t_cc:   db "^", "C"+80h
t_bf:   db "Bad FAT,"           ; runs on into t_dv
t_dv:   db " drive", " "+80h

cmdnam: db 0, "COMMAND COM"
reltxt: db 13, 10, "Insert DOS disk in default drive", 13, 10, "and strike any key when ready", 13, 10+80h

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
    if defined FCBX
FCBBUF  equ 0DB30h              ; m1_fcbexp.sh only
    else
FCBBUF  equ LDFCB               ; the FCB copy the ROM works on (Microsoft's lies at $DA40): the reload's FCB, whose
                                ; own FOPEN / RDBLK then copy it onto itself
    endif
r_vend  equ VARS+24
