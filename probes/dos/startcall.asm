; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; startcall -- completeness map S4: what each unpublished disk-ROM entry Microsoft's MSXDOS.SYS calls at its start does.
;
; Our stand-in MSXDOS.SYS (probes/dos/startcall_probe.py builds it; absbridge_probe.standin copies this to $C800):
; no Microsoft code runs after the boot sector. It installs OUR page-0 services (p0svc.inc: CALLF, CALSLT, ENASLT,
; and $0038 to the BIOS -- published contracts, MSX2 TH appendix 1), installs NO $0005, puts JP land at $0100 (our
; file's own bytes), then makes the calls in the table `steps` one at a time: first Microsoft's start calls with the
; registers its code used (phase0-surface.md, msxstart run), then variations of their inputs on buffers of ours.
; Before each call our `pre` runs, after it our `post` (each a bare RET): the harness's breakpoints there take a RAM
; snapshot and report the ADDRESSES changed (capture.tcl cap::snap / cap::changed, ruling 2026-12-03). Nothing here
; copies the reference's memory: the record holds only registers, slots and our own flags.
;
; Record at $C200: "STRT", step (+4), done (+5), entry IX (+6), entry IY (+8), A8h at start (+10), page 3's secondary
; register (+11; FFh not expanded), steps (+13). Rows from $C210, 20 bytes per step: status (0 returned, 2 hung,
; 3 landed at our address, 4 trap), A, F, IFF (1 on), BC, DE, HL, IX, IY, SP, A8h, page 3's secondary register, trap
; entry (word).

SSW     equ 0300h
HDR     equ 0C200h
H_PS3   equ HDR+12
ROWS    equ HDR+16
RLEN    equ 20
FCB     equ 0DC5Bh
stack   equ 0C700h              ; page 3, free once the boot sector has run: down to stack2
stack2  equ 0C4C0h              ; where `back` / `land` push the registers they record
ENTRYIX equ 0                   ; in the table: IX / IY as found at entry
LANDHL  equ 0FFFFh              ; in the table: HL = our `land`
FCBS    equ 0D000h              ; our FCBs and DTA for the BDOS footprint steps (page 3, unused by our stand-in)
FCBR    equ 0D030h
FCBW    equ 0D060h
DTA     equ 0D400h

        org 0C800h

start:  di
        ld (e_ix),ix
        ld (e_iy),iy
        ld sp,stack
        ld hl,HDR
        ld de,HDR+1
        ld bc,16+NSTEPS*RLEN-1
        ld (hl),0
        ldir
        ld hl,magic
        ld de,HDR
        ld bc,4
        ldir
        ld hl,(e_ix)
        ld (HDR+6),hl
        ld hl,(e_iy)
        ld (HDR+8),hl
        ld a,NSTEPS
        ld (HDR+13),a
        in a,(0A8h)
        ld (HDR+10),a
        rlca
        rlca
        and 3
        ld (H_PS3),a
        call secreg
        ld (HDR+11),a
        ; our page-0 services (no $0005)
        ld hl,sswt
        ld de,SSW
        ld bc,sswe-sswt
        ldir
        ld a,0C3h
        ld (001Ch),a
        ld (0024h),a
        ld (0030h),a
        ld (0038h),a
        ld (0100h),a            ; JP land at $0100: our file's own first bytes (Microsoft hands $402D HL = $0100)
        ld hl,land
        ld (0101h),hl
        ld hl,cslt
        ld (001Dh),hl
        ld hl,enslt
        ld (0025h),hl
        ld hl,callf
        ld (0031h),hl
        ld hl,intfw
        ld (0039h),hl
        ; our FCB for FOPEN: drive 0, COMMAND.COM, the rest zero
        ld hl,FCB
        ld de,FCB+1
        ld bc,37-1
        ld (hl),0
        ldir
        ld hl,fname
        ld de,FCB+1
        ld bc,11
        ldir
        ; our FCBs: "???????????" (search), SIMPLE.BAS (read), ZZNEW.TMP (create); the DTA filled with "Z"
        ld hl,FCBS
        ld de,FCBS+1
        ld bc,FCBW+37-FCBS-1
        ld (hl),0
        ldir
        ld hl,DTA
        ld de,DTA+1
        ld bc,128-1
        ld (hl),'Z'
        ldir
        ld hl,fnames
        ld de,FCBS+1
        ld bc,11
        ldir
        ld de,FCBR+1
        ld bc,11
        ldir
        ld de,FCBW+1
        ld bc,11
        ldir
        ld a,0FFh
        ld b,NSTEPS
        ld hl,ROWS
mark:   ld (hl),a               ; every row: not run
        ld de,RLEN
        add hl,de
        djnz mark
        xor a
        ld (seq),a
        ld hl,steps
        ld (tptr),hl

; ---- the steps -------------------------------------------------------------------------------------------------
next:   ld a,(seq)
        cp NSTEPS
        jp z,done
        inc a
        ld (seq),a
        ld (HDR+4),a
        dec a
        ld l,a                  ; row address: ROWS + RLEN * (step - 1)
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l                  ; 4n
        add hl,hl
        add hl,hl               ; 16n
        add hl,de               ; 20n
        ld de,ROWS
        add hl,de
        ld (recp),hl
        ld (hl),2               ; hung until it returns
        ld hl,(tptr)            ; this step's row of the table -> vtgt .. viy
        ld de,vtgt
        ld bc,12
        ldir
        ld (tptr),hl
        ld hl,(vtgt)
        ld (tj+1),hl
        ld hl,(vix)
        ld a,h
        or l
        jr nz,nx1
        ld hl,(e_ix)
        ld (vix),hl
nx1:    ld hl,(viy)
        ld a,h
        or l
        jr nz,nx2
        ld hl,(e_iy)
        ld (viy),hl
nx2:    ld hl,(vhl)
        ld a,h
        and l
        inc a
        jr nz,nx3
        ld hl,land
        ld (vhl),hl
nx3:    ld (row_sp),sp
        call pre
        ld bc,(vbc)
        ld de,(vde)
        ld hl,(vhl)
        ld ix,(vix)
        ld iy,(viy)
        call tj
        jp back
tj:     jp 0                    ; the target, written above

; after a call returned: the registers as it left them
back:   ld (r_sp),sp
        ld sp,stack2
        push iy
        push ix
        push hl
        push de
        push bc
        push af
        ld a,0
        ld (stat),a
        jr rec

; our address handed to $402D
land:   ld (r_sp),sp
        ld sp,stack2
        push iy
        push ix
        push hl
        push de
        push bc
        push af
        ld a,3
        ld (stat),a

rec:    ld a,i                  ; IFF2 (read twice: an interrupt during LD A,I reads P/V 0)
        ld b,0
        jp po,rec1
        ld b,1
rec1:   ld a,i
        jp po,rec2
        ld b,1
rec2:   ld ix,(recp)
        ld (ix+3),b
        pop hl                  ; AF
        ld (ix+1),h
        ld (ix+2),l
        pop hl
        ld (ix+4),l
        ld (ix+5),h
        pop hl
        ld (ix+6),l
        ld (ix+7),h
        pop hl
        ld (ix+8),l
        ld (ix+9),h
        pop hl
        ld (ix+10),l
        ld (ix+11),h
        pop hl
        ld (ix+12),l
        ld (ix+13),h
        ld hl,(r_sp)
        ld (ix+14),l
        ld (ix+15),h
        in a,(0A8h)
        ld (ix+16),a
        call secreg
        ld ix,(recp)
        ld (ix+17),a
        ld a,(stat)
        ld (ix+0),a
resume: di
        ld sp,(row_sp)
        call post
        jp next

; a page-0 service refused a request (p0svc.inc): (sp) = its entry + 3
trap:   pop hl
        dec hl
        dec hl
        dec hl
        ld ix,(recp)
        ld (ix+18),l
        ld (ix+19),h
        ld (ix+0),4
        jr resume

; the harness sets PC here when a call has not returned for 10 s (the row keeps status 2)
hang_res:
        jr resume

done:   ld a,1
        ld (HDR+5),a
fin:    jr fin

pre:    ret                     ; breakpoint: snapshot
post:   ret                     ; breakpoint: what changed

; page 3's secondary slot register, FFh when its primary slot is not expanded
secreg: ld a,(H_PS3)
        ld e,a
        ld d,0
        ld hl,0FCC1h            ; EXPTBL (MSX2 TH appendix 4)
        add hl,de
        ld a,0FFh
        bit 7,(hl)
        ret z
        ld a,(0FFFFh)
        cpl
        ret

SLTSYNC equ 0                   ; p0svc.inc as first run
        include "p0svc.inc"

magic:  db "STRT"
fname:  db "COMMAND COM"
; names for $5604 (ours): 11 bytes each
n_a:    db "ABCDEFGHTXT"
n_b:    db "ABCDEFGHTXT"
n_c:    db "ABCDEFGHTXU"
n_w:    db "A???????TXT"
n_low:  db "abcdefghtxt"
n_d:    db "-----------"           ; a fresh target, then a sentinel byte
n_s:    db 0A5h
fnames: db "???????????SIMPLE  BASZZNEW   TMP"
; the calls: target, BC, DE, HL, IX, IY (IX / IY 0: as at entry; HL LANDHL: our `land`)
steps:  dw 4030h, 0980h, 0, 0F1C9h, ENTRYIX, ENTRYIX          ; 1  Microsoft's start calls, its registers
        dw 50A9h, 0, 0DC80h, 0D606h, ENTRYIX, ENTRYIX         ; 2
        dw 4462h, 000Fh, FCB, 0CE3Ch, 0F1AAh, ENTRYIX         ; 3  FOPEN, our FCB
        dw 5604h, 0, 0F2B9h, 0DC5Ch, ENTRYIX, ENTRYIX         ; 4
        dw 0F36Bh, 0, 0, 0, ENTRYIX, ENTRYIX                  ; 5
        dw 0F368h, 0, 0, 0, ENTRYIX, ENTRYIX                  ; 6
        dw 0F36Bh, 0, 0, 0, ENTRYIX, ENTRYIX                  ; 7
        dw 0F368h, 0, 0, 0, ENTRYIX, ENTRYIX                  ; 8  back to the disk ROM for the variations
        dw 4030h, 0100h, 0, 0F1C9h, ENTRYIX, ENTRYIX          ; 9  $4030: another BC
        dw 4030h, 0980h, 0, 0E000h, ENTRYIX, ENTRYIX          ; 10 $4030: another HL
        dw 4030h, 1234h, 0, 0E000h, ENTRYIX, ENTRYIX          ; 11
        dw 50A9h, 0, 0E800h, 0E000h, ENTRYIX, ENTRYIX         ; 12 $50A9: other HL / DE
        dw 5604h, 0, n_b, n_a, ENTRYIX, ENTRYIX               ; 13 $5604: equal names
        dw 5604h, 0, n_c, n_a, ENTRYIX, ENTRYIX               ; 14 last byte differs (DE's larger)
        dw 5604h, 0, n_a, n_c, ENTRYIX, ENTRYIX               ; 15 last byte differs (HL's larger)
        dw 5604h, 0, n_a, n_w, ENTRYIX, ENTRYIX               ; 16 "?" in HL's
        dw 5604h, 0, n_w, n_a, ENTRYIX, ENTRYIX               ; 17 "?" in DE's
        dw 5604h, 0, n_d, n_low, ENTRYIX, ENTRYIX             ; 18 lower case from HL's, into a fresh buffer
        dw 402Dh, 0, 0, 0100h, ENTRYIX, ENTRYIX               ; 19 $402D with HL = $0100 (JP land there)
        dw 402Dh, 0, 0, LANDHL, ENTRYIX, ENTRYIX              ; 20 $402D with HL = land
        ; the disk ROM's RAM footprint: published BDOS functions through $F37D (C the function)
        dw 0F37Dh, 001Bh, 0, 0, ENTRYIX, ENTRYIX              ; 21 ALLOC, default drive: IX = DPB, IY = FAT buffer
        dw 0F37Dh, 001Ah, DTA, 0, ENTRYIX, ENTRYIX            ; 22 SETDTA
        dw 0F37Dh, 0011h, FCBS, 0, ENTRYIX, ENTRYIX           ; 23 SFIRST ???????????
        dw 0F37Dh, 0012h, FCBS, 0, ENTRYIX, ENTRYIX           ; 24 SNEXT
        dw 0F37Dh, 000Fh, FCBR, 0, ENTRYIX, ENTRYIX           ; 25 FOPEN SIMPLE.BAS
        dw 0F37Dh, 0014h, FCBR, 0, ENTRYIX, ENTRYIX           ; 26 RDSEQ
        dw 0F37Dh, 0016h, FCBW, 0, ENTRYIX, ENTRYIX           ; 27 FMAKE ZZNEW.TMP
        dw 0F37Dh, 0015h, FCBW, 0, ENTRYIX, ENTRYIX           ; 28 WRSEQ (128 x "Z")
        dw 0F37Dh, 0010h, FCBW, 0, ENTRYIX, ENTRYIX           ; 29 FCLOSE
        dw 0F37Dh, 001Bh, 0002h, 0, ENTRYIX, ENTRYIX          ; 30 ALLOC drive B (a one-drive machine asks for the disk)
        dw 0F37Dh, 001Bh, 0001h, 0, ENTRYIX, ENTRYIX          ; 31 ALLOC drive A again
NSTEPS  equ 31
tptr:   dw 0
vtgt:   dw 0
vbc:    dw 0
vde:    dw 0
vhl:    dw 0
vix:    dw 0
viy:    dw 0
seq:    db 0
stat:   db 0
recp:   dw 0
row_sp: dw 0
r_sp:   dw 0
e_ix:   dw 0
e_iy:   dw 0
ints:   db 0
trapx:  dw 0
cf_af:  dw 0
cf_bc:  dw 0
cf_de:  dw 0
cf_hl:  dw 0
cf_slot: db 0
        end start
