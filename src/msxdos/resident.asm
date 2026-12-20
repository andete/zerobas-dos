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
        ds CELLEND+1-CK_START, 0  ; $D613-$D6D4: COMMAND.COM's cells (start writes them)

; ---- $0005: the BDOS, function in C (build-design 3.3) ----
r_bdos: ld (usrsp),sp
        ld sp,SYSSTK
        call r_disp
        ld sp,(usrsp)
ei_ret: ei                      ; (also cf_core's way back when the routine it called left interrupts on)
        ret

d_none: xor a                   ; not a function (31h-FFh): A = B = 0, F = 44h, DE and HL kept, as Microsoft's
        ld b,a                  ; (m4_fn6b_20261216.out; a memory manager calls the MSX-DOS 2 6Bh / 6Ch); HL is
        ret                     ; still the caller's: r_disp has only stored it

; r_disp: one function, on our stack. Every function ends up in the disk ROM: at its de-facto entry (by RET after
; $F368, then $F36B), or through $F37D when its entry was never measured. FCB functions get a copy of the caller's
; 37-byte FCB at FCBBUF, copied back afterwards (program-environment.md); the caller's FCB address waits on the stack,
; under the return into d_retf / d_cpb, so a call made while the ROM is inside one (dskerr's texts and key) keeps it.
r_disp: ld (rg_hl),hl
        ld a,c
        or a
        jp z,r_wboot            ; function 00h: the warm boot
        cp NFN
        jr nc,d_none
        push de
        ld l,c
        ld h,0
        add hl,hl
        ld de,ftab-2            ; (function 00h never gets here)
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a                  ; HL = the entry, with the FCB flag
        pop de
        ld a,h                  ; an FCB function: flagged by FCB in its entry (bit 15 set, bit 13 clear: no entry
        and 0A0h                ; has bit 13 set but STROUT's $F1C9)
        xor 80h
        jr nz,d_nf
        res 7,h
        push de                 ; the caller's FCB, for d_cpb
        push hl
        push bc
        ex de,hl
        ld de,FCBBUF
        ld bc,37
        ldir                    ; the copy in
        pop bc
        pop hl
        ld de,FCBBUF            ; DE = the copy (both routes)
        ld a,h
        or l
        jr nz,d_fr
        ld hl,d_cpb             ; through $F37D, then the copy back
        push hl
d_37:   ld hl,(rg_hl)
        jp F37D
d_fr:   ld bc,d_retf
        push bc
        push hl                 ; the entry, entered by ROMP1's RET; d_retf under it
        ld bc,0                 ; the FCB functions: BC = 0
        jr d_go
d_nf:   ld a,h                  ; the others: C = the function, B = the entry's low byte, DE the caller's
        or l
        jr z,d_37               ; through $F37D, straight back to the caller
        ld b,l
        push hl
        ld hl,d_ret
        ex (sp),hl
        push hl                 ; the entry; d_ret under it
d_go:   ld a,1                  ; the ROM's flag cell: set before every entry (rom-surface.md, m1_rdseq_20261215.out:
        ld (F306),a             ; left 0, RDSEQ ends after one record); the ROM's handler clears it or leaves it
        xor a                   ; AF = $0044 into the ROM: what a handler that sets no A gives back, as Microsoft's
        ld hl,(rg_hl)           ; (SETDTA: AF = $0044, which Microsoft's COMMAND.COM hands a program; bregs_20261220.out)
        jp ROMP1                ; its RET enters the function

; An FCB function's way back, in Microsoft's order (bregs_20261220.out): page 1 back, the copy back to the caller's
; FCB (its address on the stack), then the HL rule -- so BC = 0 and DE = the caller's FCB + 37 from the copy, and
; HL = 0, A while $F306 is still set (RDBLK / WRBLK clear it: HL their count), on every disk ROM. Microsoft's DE is
; the FCB + 32 / 33 / 36 / 37 / 15 by function (not matched: program-environment.md); A, F, IX, IY the ROM's.
d_retf: call RAMP1              ; page 1 back first: the caller's FCB may lie there
d_cpb:  ex (sp),hl              ; (through $F37D: entered here) HL = the caller's FCB, the ROM's HL on the stack
        push af
        ex de,hl
        ld hl,FCBBUF
        ld bc,37
        ldir                    ; BC = 0, DE = the FCB + 37
        pop af
        pop hl                  ; the ROM's HL
        jr d_hl

d_ret:  call RAMP1              ; keeps every register, AF too, on the four references (m1_ramp1_20261215.out)
d_hl:   push af
        ld a,(F306)             ; still set: HL := B, A, as $F37D returns it (m1_regs_20261215.out)
        or a
        jr z,d_r2
        pop hl
        push hl
        ld l,h
        ld h,b
d_r2:   pop af
d_rx:   ret                     ; (session_probe --trace: the registers the caller gets)

NFN     equ 31h
FCB     equ 8000h               ; the flag of an FCB function (the kind, above)
ftab:                ; from 01h: each function's de-facto entry (rom-surface.md, Route 2: the de-facto entries)
        dw 5445h           ; 01 CONIN
        dw 53A7h           ; 02 CONOUT
        dw 546Eh           ; 03 AUXIN    (conmap_20261215.out, m1_conmap.sh)
        dw 5474h           ; 04 AUXOUT
        dw 5465h           ; 05 LSTOUT
        dw 5454h           ; 06 DIRIO
        dw 5462h           ; 07 raw input
        dw 544Eh           ; 08 input, no echo
        dw 0F1C9h          ; 09 STROUT
        dw 0               ; 0A BUFIN
        dw 543Ch           ; 0B CONST
        dw 41EFh           ; 0C VERSION
        dw 509Fh           ; 0D DSKRST
        dw 50D5h           ; 0E SELDSK
        dw FCB+4462h       ; 0F FOPEN
        dw FCB+456Fh       ; 10 FCLOSE
        dw FCB+4FB8h       ; 11 SFIRST
        dw FCB+5006h       ; 12 SNEXT: from the caller's FCB, copied in and back (program-environment.md)
        dw FCB             ; 13 FDEL (entry not seen)
        dw FCB+4775h       ; 14 RDSEQ
        dw FCB+477Dh       ; 15 WRSEQ
        dw FCB+461Dh       ; 16 FMAKE
        dw FCB+4392h       ; 17 FREN
        dw 504Eh           ; 18 LOGIN
        dw 50C4h           ; 19 CURDRV
        dw 5058h           ; 1A SETDTA
        dw 505Dh           ; 1B ALLOC
        dw 0               ; 1C
        dw 0               ; 1D
        dw 0               ; 1E
        dw 0               ; 1F
        dw 0               ; 20
        dw FCB+4788h       ; 21 RDRND
        dw FCB+4793h       ; 22 WRRND
        dw FCB+501Eh       ; 23 FSIZE
        dw FCB+50C8h       ; 24 SETRND
        dw 0               ; 25
        dw FCB+47BEh       ; 26 WRBLK
        dw FCB+47B2h       ; 27 RDBLK
        dw FCB+47D1h       ; 28 WRZER
        dw 0               ; 29
        dw 553Ch           ; 2A GDATE
        dw 5552h           ; 2B SDATE
        dw 55DBh           ; 2C GTIME
        dw 55E6h           ; 2D STIME
        dw 55FFh           ; 2E VERIFY
        dw 46BAh           ; 2F RDABS
        dw 4720h           ; 30 WRABS

; ---- the handlers the ROM reaches through $F323 and $F325 (pointers to a word holding the address: rom-surface.md,
; DISKVE / BREAKV; build-design.md 3.3) ----
r_dskv: dw dskerr
r_brkv: dw brk

; brk: Ctrl-C (the ROM jumps here through $F325: SP = $DBF8, every page RAM, interrupts off). "^C" at the cursor, as
; Microsoft's shows it (session_ctrl: "LIST     ^C", then COMMAND.COM's prompt on the next row), then the warm boot.
; With a batch file running ($D619 non-zero) MSXDOS.SYS asks first, not COMMAND.COM (m1_brkreg_20261215.out: no
; code of COMMAND.COM's runs from the Ctrl-C to the answer): "Terminate batch file (Y/N)?" on a new row, the key
; echoed (no new row after Y or N; after another key one, and the question again); Y writes $D619 (0: the batch ends), N leaves it (the batch goes on), any other key asks again on the next
; row; then the warm boot, both ways (batch.md).
brk:    ld iy,(EXPTBL-1)        ; first wait until CTRL+STOP is let go (BREAKX $00B7 through CALSLT, the main ROM's
                                ; slot from EXPTBL; MSX2 TH appendix 1): the ROM's output checks it per character
                                ; and would enter us again from inside our own "^C" (m1_more_20261215.out)
        ld ix,00B7h
        call 001Ch
        jr c,brk
        ld a,3                  ; A = 03h: "^C", as Microsoft's Ctrl-C handler prints it (not through CONOUT,
        ld de,535Dh             ; whose break check enters the handler again while the break is pending)
        call rcall
        ld a,(BATCHF)
        or a
        jr z,b_w
b_q:    call crlf               ; a new row, the question, the key echoed and no new row after Y or N: the
        ld hl,t_tb              ; prompt's own CR LF follows (the stream, cmd_batch / cmd_open_files: "(Y/N)? Y"
        call ask                ; then "{0D}{0A}A>"); another key: a new row and the question again
        cp 'N'                  ; ("x{0D}{0A}Terminate ...")
        jr z,b_w
        sub 'Y'
        jr nz,b_q
        ld (BATCHF),a
b_w:                            ; on into the warm boot

; ---- the warm boot (build-design 3.4) ----
r_wboot:
        di
        ld sp,SYSSTK
        call sdma               ; the DMA back to $0080 first: HL then stays r_base for ($0006) and $50A9
        ld a,0C3h               ; $0000-$0002 and $0005-$0007, the bytes Microsoft's warm boot writes; the rest of
        ld (0),a                ; page 0 is the start's (Microsoft's writes no other byte below $005C, its start
        ld (5),a                ; included: m1_p0w_20261215.out)
        ld hl,r_wboot
        ld (1),hl
        ld hl,r_base
        ld (6),hl               ; $50A9 as Microsoft's warm boot calls it, at every warm boot (m1_wp_20261215.out):
        call w50a9              ; without it a write-protect error's dirty sector is not retried (cmd_open_wp)
        ld bc,(CK_LEN)
        ld a,b
        or c
        jr z,r_load             ; nothing registered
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
        ld hl,(CK_SUM)          ; (carry clear: the loop's last OR)
        sbc hl,de
        jr nz,r_load
        ld hl,(CK_START)        ; passing: HL = the start, DE = the sum, BC = 0 (the loop's end), AF = $0042, SP = $DC00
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
        ld hl,LDFCB+14
        inc (hl)                ; record size 1 (the FCB zeroed above): RDBLK counts bytes
        ld de,TPA
        call sdm1
        ld de,LDFCB
        ld hl,TPAEND-106h       ; $D500 unmoved, as Microsoft's (rom-surface.md); its count moves with ($0006)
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
        xor a
        inc a                   ; AF = $0100: no flag set (INC keeps the carry XOR cleared)
        ei
        jp TPA
ld_ask: ld hl,reltxt
        call pstr
        ld c,8
        call r_disp             ; a key, no echo
        jr r_load

sdma:   ld de,DEFDMA            ; the DMA back to $0080
sdm1:   ld c,1Ah
        jp r_disp

w50a9:  ld de,R50A9             ; HL = $D606: IX = drive B's DPB (rom-surface.md), which COMMAND.COM gets
rcall:  ld bc,RAMP1             ; DE called in the disk ROM: $F368, RET to DE, RET to $F36B, RET to the caller
        push bc
        push de
        jp ROMP1

; ---- the disk-error handler (the ROM reaches it through $F323, r_dskv) ----
; dskerr: the ROM calls it on a disk error (rom-surface.md), every page RAM, interrupts off, on our stack, in the
; middle of a BDOS call: A = the drive, C = the code (bit 0: writing), B = 1 or the media byte (not read). Prints the
; line for C, asks unless the code needs no answer, returns C = 2 abort, 1 retry, 0 ignore. It prints through
; r_disp (the outer call's FCB address waits on the stack).
dskerr: push ix
        push iy
        add a,'A'
        ld (t_dl),a             ; the letter in its text
        push bc                 ; C = the code
        call crlf
        pop bc
        push bc
        ld a,c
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
        pop bc
        push bc
        ld hl,t_rd
        bit 0,c
        jr z,de_rw
        ld hl,t_wr
de_rw:  call pstr
        ld hl,t_dv
de_dv:  call pstr               ; " drive d", CR LF
        pop bc
        ld a,c
        ld c,2                  ; Bad FAT and 0Ah: abort, no question
        cp 0FEh
        jr nc,de_x
        cp 0Ah
        jr z,de_x
de_q:   ld hl,t_q
        call ask
        push af                 ; a disk error's answer ends its row ("Abort, Retry, Ignore? I{0D}{0A}")
        call crlf
        pop af
        ld c,2
        cp 'A'
        jr z,de_x
        dec c
        cp 'R'
        jr z,de_x
        dec c
        cp 'I'
        jr nz,de_q              ; any other key: the question again
de_x:   pop iy
        pop ix
        ret

; ask: print HL's text, read a key (CONIN: echoed), then a new line; A = the key, lower case as upper case (a, r, i
; as A, R, I on all four references: program-environment.md, review_measure_20261219.out; y, n: not measured). pstr: print HL's text up to its character with bit 7 set. crlf: a new line.
ask:    call pstr               ; the question, then a key (echoed), upper case
        ld c,1
        call r_disp
        and 0DFh
        ret
crlf:   ld hl,t_nl
pstr:   ld a,(hl)
        and 7Fh
        ld e,a
        push hl
        ld c,2
        call r_disp
        pop hl
        ld a,(hl)
        inc hl
        rla
        jr nc,pstr
        ret

; ---- the slot routines (MSX2 TH appendix 1), run from page 3 so they may switch pages 0-2: the top of our code, so
; they stay in page 3 when MSX-DOS moves down (D-M4RELOC: at 23 pages down, $BF06, the lowest code is in page 2;
; nothing below switches page 2). p3code: the lowest address that must stay at $C000 or above (KMAX, msxdos.asm) ----
p3code:

; sswx: SSW, then the new register value into SLTTBL ($FCC5 + the primary slot, MSX2 TH appendix 4): the BIOS keeps
; its copy of each expanded slot's register there and restores from it, so it must follow every change of ours
; (m1_warm_20261215.out: without it the CF-3300 lost page 0 in a program's STROUT). Clobbers A, D, E.
sx:     and 3                   ; sx: A = the slot (expanded), H = A8h now, C = the page's mask, D = its new bits:
        rrca                    ; B := A8h with page 3 on the slot's primary, C := the mask's complement, then sswx
        rrca
        ld b,a
        ld a,h
        and 3Fh
        or b
        ld b,a
        ld a,c
        cpl
        ld c,a
sswx:   ld a,b                  ; page 3 on the slot's primary already (a subslot of our RAM's slot): it does not
        cp h                    ; move, so the write runs here, in page 3 -- SSW in page 0 would switch page 0
        call nz,SSW             ; away under itself, or (restoring) not be there (m4_p3off_20261218.out: the NMS
        jr nz,sswd              ; 8250 crashed in SLT.COM's RDSLT of page 0 in 3-0). SSW returns NZ
sswr:   ld a,(0FFFFh)
        cpl                     ; SSW's body (msxdos.asm sswt), without its two A8h writes: B = H
        ld l,a
        and c
        or d
        ld (0FFFFh),a
sswd:   ld a,b
        rlca
        rlca
        and 3
        add a,0C5h
        ld e,a                  ; DE = SLTTBL's cell for the primary
        ld a,l
        and c
        or d
        ld d,0FCh
        ld (de),a
        ret

; RDSLT: A = slot, HL = address; returns A = the byte. WRSLT: the same, E = the byte. Interrupts off.
rdslt:  push hl
        ld hl,rdh
        jr rw
wrslt:  push hl
        ld hl,wrh
rw:     di
        ld (cf_jp+1),hl
        pop hl
        ld (cf_pg-1),hl         ; H into cf_pg (L lands in cf_slot, written next)
        ld (cf_slot),a
        jr cf_core
rdh:    ld a,(hl)
        ret
wrh:    ld (hl),e
        ret

; CALLF: RST 30h / DB slot / DW address; on into CALSLT with IY high = the slot, IX = the address (IX and IY not
; kept, as the BIOS's CALLF does not keep them, MSX2 TH appendix 1)
callf:  ex (sp),hl
        push af
        push de
        ld a,(hl)
        ld iyh,a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push de
        pop ix
        pop de
        pop af
        ex (sp),hl

; CALSLT: IY high = slot, IX = address
cslt:   di
        ld (cf_jp+1),ix
        ld (cf_pg-1),ix         ; IX high into cf_pg (its low byte lands in cf_slot, written next)
        ld (cf_slot-1),iy       ; IY high into cf_slot (its low byte in cf_hl's high byte, not read before cf_sv)
        ; fall through

; cf_core: cf_slot, cf_pg (an address high byte: its page is switched) and cf_jp set; registers the caller's;
; (sp) = where to return. A target in page 3 runs where it is. The page and the slot's register come back as they
; were for this page's bits only.
cf_core:
        call cf_sv
        ld a,(cf_pg)
        cp 0C0h
        jr c,cf_sw
        call cf_rg
        jp cf_jp
cf_sw:  call sela
        push hl                 ; H = A8h before, L = the register before
        push bc                 ; C = the page's mask
        ld a,(cf_slot)
        push af
        call cf_rg
        call cf_jp
        push af                 ; the routine's AF; then its interrupt state, kept in F through the pops below:
        ld a,i                  ; P/V = IFF2. Microsoft's slot routines give back what the routine left (CHSNS: on,
        di                      ; program-environment.md's page-0 table); ours returned them off always, and a
        call cf_sv              ; program waiting on JIFFY after a CALSLT of the BIOS hung (D-CALSLTEI)
        pop hl
        ld (cf_af),hl           ; (no flag changes from here to the JP PO)
        pop de                  ; D = the slot
        pop bc
        pop hl
        jp po,cf_di
        push hl                 ; on: return through EI, RET
        ld hl,ei_ret
        ex (sp),hl
cf_di:  in a,(0A8h)             ; the primary slot first: page 0 back on our RAM before the secondary register is
        ld b,a                  ; restored through SSW at $0040 -- the other order ran SSW in the target slot's page 0
        ld a,c                  ; (m4_p3off_20261218.out: RDSLT of page 0 in an expanded slot crashed the NMS 8250)
        cpl
        and b
        ld b,a
        ld a,h
        and c
        or b
        out (0A8h),a
        bit 7,d
        jr z,cf_rg
        ld e,d                  ; then the slot's register: this page's bits as they were
        ld a,l
        and c
        ld d,a
        in a,(0A8h)
        ld h,a
        ld a,e
        call sx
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
        cp 0C0h
        call c,sela
        pop af
        pop bc
        pop de
        pop hl
        ret

; sel: switch page B (0-2) to the slot in cf_slot (MSX2 TH slot id: bit 7 expanded, bits 3-2 secondary, 1-0
; primary). Returns H = A8h before, L = the slot's secondary register before (expanded slots only), C = the page's
; bits in A8h / the secondary register. Clobbers AF, B, DE.
sela:   rlca                    ; sela: A = an address's high byte, its page
        rlca
        and 3
        ld b,a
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
        push bc
        push de
        ld d,e
        call sx                 ; L = the register before
        pop de
        pop bc
sel2:   ld a,c
        cpl
        and h
        or d
        out (0A8h),a
        ret

; $0038: the BIOS's own interrupt handler, through CALSLT to the main ROM's $0038 (program-environment.md, $0038;
; build-design.md 3.3)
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
        ld iy,(EXPTBL-1)        ; IYH = the main ROM's slot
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

t_er:   db " erro", "r"+80h
t_rd:   db " readin", "g"+80h
t_wr:   db " writin", "g"+80h
t_tb:   db "Terminate batch file (Y/N)?", " "+80h
t_bf:   db "Bad FAT,"           ; runs on into t_dv
t_dv:   db " drive "
t_dl:   db "A", 13, 10+80h      ; the letter: written before each use

cmdnam: db 0, "COMMAND COM"
reltxt: db 13, 10, "Insert DOS disk in default drive", 13, 10, "and strike any key when ready", 13, 10+80h

r_end:                          ; the code ends here
r_fend  equ r_end

usrsp   equ VARS                ; the variables, not in the file
rg_hl   equ VARS+2
cf_af   equ VARS+7
cf_bc   equ VARS+9
cf_de   equ VARS+11
cf_hl   equ VARS+13
cf_slot equ VARS+15
cf_pg   equ VARS+16
dpba    equ VARS+17
cf_jp   equ VARS+21             ; JP nn, the JP written at the start
    if defined FCBX
FCBBUF  equ 0DB30h-SHIFT        ; m1_fcbexp.sh only
    else
FCBBUF  equ LDFCB               ; the FCB copy the ROM works on (Microsoft's lies at $DA40): the reload's FCB, whose
                          ; own FOPEN / RDBLK then copy it onto itself
    endif
r_vend  equ VARS+24
