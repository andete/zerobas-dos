; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS -- the start (docs/build-design.md 3.2). Entered at $0100 by any boot sector with interrupts off, page 1
; the disk ROM, pages 0, 2 and 3 RAM, BC = HL = our length; SP, IX and IY are the boot sector's (boot-in.md). This part
; runs once and is overwritten by COMMAND.COM; resident.asm (assembled for $D606, its symbols included here) stays.

        include "../../build/resident.sym"

KMAX    equ (p3code+SHIFT-0C000h)/256 ; the most pages we move down: our slot routines (p3code up) stay in page 3,
                                ; where they may switch page 2. Fewer left: not enough memory. Microsoft's runs down to
                                ; 27 pages, ours to 25 (this, KMAX); from 28 neither boots (m4_kmax_20261216.out)

        org TPA

start:  di                      ; (session_probe --trace: a label here)
        ld sp,TMPSTK            ; a stack in the TPA until we know where we go: SYSSTK may be the disk ROM's RAM now
        ld a,(F340)             ; the disk ROM's warm flag: 0 after its own cold start, non-zero when its CALL SYSTEM
        ld (wflag),a            ; starts us again (m1_f346_20261215.out: Microsoft's start reads and writes it)
        ld a,(7)                ; where MSX-DOS was before (a warm start: COMMAND.COM's cells are there)
        ld (oldb),a
        ld hl,0F1C9h            ; Microsoft's registers (rom-surface.md, the start calls), BC = our length
        call R4030              ; HL = the bottom of the disk ROM's RAM
gotfl:                          ; (m4_claim.sh: HL here is the floor)
    if defined STKPAINT
        ld (floor),hl
    endif
        ld a,h                  ; k, the pages we sit below $D606: our end at the highest $xx80 not above HL, at most
        cp RESEND0/256          ; RESEND0, as Microsoft's (D-M4RELOC, m4_claim_20261216.out)
        jr c,below
        jr nz,place
        ld a,l
        cp RESEND0 and 0FFh
        jr nc,place
below:  ld a,RESEND0/256
        sub h
        ld b,a
        ld a,l
        cp RESEND0 and 0FFh     ; carry: L below $80, one page more
        ld a,b
        adc a,0
        cp KMAX+1
        jp nc,nomem
        call relocate           ; every address of ours below in this file k pages lower (tools/reloc.py)
place:  ld sp,SYSSTK            ; our own stack
        ld a,(wflag)            ; a warm start where MSX-DOS sat elsewhere (($0007) as found, a plausible base):
        or a                    ; COMMAND.COM's cells to here first, before the resident part covers the old ones --
        jr z,cells              ; Microsoft's COMMAND.COM comes back warm after such a move (m4_mmafter_20261216.out)
        ld a,(oldb)
        ld b,a
        cp r_base/256
        jr z,cells
        cp TPAEND0/256+1
        jr nc,cells
        cp TPAEND0/256-KMAX
        jr c,cells
        ld h,b                  ; the cells never overlap: 194 bytes, moved a page or more
        ld l,CK_START and 0FFh
        ld de,CK_START
        ld bc,CELLEND+1-CK_START
        ldir
cells:
        ld hl,resimg            ; the resident part to $D606, but for COMMAND.COM's cells, which a warm start keeps
        ld de,r_base
        ld bc,CK_START-r_base
        ldir
        ld hl,resimg+CELLEND+1-r_base
        ld de,CELLEND+1
        ld bc,r_end-CELLEND-1
        ldir
        ld hl,VARS              ; its variables zero, the JP of cf_jp in place
        ld de,VARS+1
        ld bc,r_vend-VARS-1
        ld (hl),0
        ldir
        ld a,0C3h
        ld (cf_jp),a
        ld hl,rtimg             ; the handler's long texts after the variables
        ld de,rt_base
        ld bc,rt_end-rt_base
        ldir
    if defined STKPAINT
        ld hl,r_fend            ; a measuring build (stack_depth.sh): our free memory up to just below this stack E5h,
        ld de,r_fend+1          ; so the trace can find the lowest address the stack ever reached
        ld bc,SYSSTK-32-r_fend-1
        ld (hl),0E5h
        ldir
        ld hl,RESEND            ; and $DC80-$DCFF, below every floor measured: does anyone write there?
        ld de,RESEND+1
        ld bc,7Fh
        ld (hl),0E5h
        ldir
    endif
    if defined STKPAINT
        ld hl,(floor)           ; kept for the trace: $DC19-$DC1A, inside the first handler text ("Unsupported
        ld (r_vend+1),hl        ; media type"), which this measuring build gives up
    endif
        call r_p0in             ; page 0
        ld hl,r_base
        ld de,RESEND
        call R50A9              ; IX = drive B's DPB (the warm boot calls it again)
        ld hl,r_dskv
        ld (DISKVE),hl
        ld hl,r_brkv
        ld (BREAKV),hl
        ld a,(wflag)
        or a
        ld a,1                  ; the flag set: BASIC's CALL SYSTEM is allowed and comes back warm, and the disk ROM's
        ld (F340),a             ; BASIC start asks no date (the value ours; any non-zero, by effect: m1_basic_20261215.out)
        jp nz,r_load            ; warm: no banner, COMMAND.COM's cells as they are (its warm flag too; moved with us
                                ; above), COMMAND.COM loaded again, as Microsoft's does after CALL SYSTEM
                                ; (handover_20261214.out)
        ld hl,CK_START          ; cold: COMMAND.COM's cells all zero (cold start, no batch, nothing registered)
        ld de,CK_START+1
        ld bc,CELLEND-CK_START
        ld (hl),0
        ldir
        ld de,banner
        ld c,9
        call r_disp
        jp r_load               ; COMMAND.COM, entered at $0100


; nomem: the disk ROM's RAM leaves us more than KMAX pages down: nothing of ours is placed, page 0 is not ours yet.
; The message goes through the main ROM's CHPUT ($00A2), with page 0 switched to the main ROM's slot by a stub copied
; to $8000 (page 2: this code is in page 0, the page it switches), our stack below $C000. Published facts only
; (MSX2 Technical Handbook appendix 1 / 4, as our ENASLT): EXPTBL ($FCC1) the main ROM's slot ID (bit 7 expanded,
; bits 3-2 secondary, 1-0 primary), port A8h, the secondary-slot register at $FFFF read back inverted. Interrupts
; are off but within CHPUT. ($F37D at this point printed nothing: m4_kmax_20261216.out.)
nomem:  di
        ld sp,0C000h
        ld hl,nmst
        ld de,8000h
        ld bc,nmste-nmst
        ldir
        ld hl,memtxt
nm1:    ld a,(hl)
        cp '$'
        jr z,stop
        push hl
        call 8000h
        pop hl
        inc hl
        jr nm1
; the stub, run at $8000 (relative jumps only): A = the character
nmst:   ld e,a
        in a,(0A8h)
        ld d,a                  ; the $A8 to come back to
        ld a,(EXPTBL)
        ld b,a
        and 3
        ld c,a                  ; the main ROM's primary slot
        bit 7,b
        jr z,nm2
        rrca                    ; expanded: page 3 on that primary slot for a moment, to reach its $FFFF
        rrca
        ld h,a
        ld a,d
        and 3Fh
        or h
        out (0A8h),a
        ld a,(0FFFFh)
        cpl
        push af                 ; its secondary register as it was
        and 0FCh
        ld h,a
        ld a,b
        rrca
        rrca
        and 3
        or h
        ld (0FFFFh),a           ; page 0 there: the main ROM's secondary slot
nm2:    ld a,d
        and 0FCh
        or c
        out (0A8h),a            ; page 0: the main ROM's primary slot, pages 1-3 as they were
        ld a,e
        push bc
        push de
        call 00A2h              ; CHPUT
        di
        pop de
        pop bc
        bit 7,b
        jr z,nm3
        ld a,c
        rrca
        rrca
        ld h,a
        ld a,d
        and 3Fh
        or h
        out (0A8h),a
        pop af
        ld (0FFFFh),a           ; its secondary register back
nm3:    ld a,d
        out (0A8h),a
        ret
nmste:
stop:   di
        halt
        jr stop

; ---- page 0, installed here once (Microsoft's MSXDOS.SYS writes no byte of it after its start but $0000-$0002 and
; $0005-$0007, which the warm boot rewrites: m1_p0w_20261215.out) ----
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


; SSW, copied to page 0: B = A8h with page 3 on the slot to change, C = AND mask, D = OR value, H = A8h to restore;
; the secondary-slot register at $FFFF reads back inverted (MSX2 TH appendix 1);
; (FFFFh) := (its value AND C) OR D; returns L = its value before, NZ. Only for a slot page 3 must move to: when
; page 3 is on that primary already, the caller (sswx, in page 3) writes it itself -- here the write could switch
; page 0, this code, away (2026-12-18, m4_p3off_20261218.out)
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
        or 0FFh                 ; NZ: done here
        ret
sswe:

wflag:  db 0                    ; $F340 as the start found it
oldb:   db 0                    ; ($0007) as the start found it
    if defined STKPAINT
floor:  dw 0
    endif

        include "../inc/reloc.inc"

banner: db 13, 10, "MSX-DOS version 1.03", 13, 10, "zerobas-dos, BSD-2-Clause", 13, 10, "$"
memtxt: db "MSXDOS.SYS: not enough memory", 13, 10, "$"

resimg: incbin "../../build/resident.bin"
rtimg:  incbin "../../build/restext.bin"
        ds 128
TMPSTK:                         ; the start's stack until it is placed
reltab: incbin "../../build/msxdos.rel" ; the relocation table, last: tools/reloc.py
