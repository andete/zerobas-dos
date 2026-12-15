; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS -- the start (docs/build-design.md 3.2). Entered at $0100 by any boot sector with interrupts off, page 1
; the disk ROM, pages 0, 2 and 3 RAM, BC = HL = our length; SP, IX and IY are the boot sector's (boot-in.md). This part
; runs once and is overwritten by COMMAND.COM; resident.asm (assembled for $D606, its symbols included here) stays.

        include "../../build/resident.sym"

        org TPA

start:  di                      ; (session_probe --trace: a label here)
        ld sp,SYSSTK            ; our own stack at once
        push bc                 ; our length
        ld a,(F340)             ; the disk ROM's warm flag: 0 after its own cold start, non-zero when its CALL SYSTEM
        ld (wflag),a            ; starts us again (m1_f346_20261215.out: Microsoft's start reads and writes it)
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
        call r_p0in             ; page 0
        pop bc
        ld hl,0F1C9h            ; Microsoft's registers (rom-surface.md, the start calls)
        call R4030              ; HL = the bottom of the disk ROM's RAM
    if defined STKPAINT
        ld (r_vend+1),hl        ; kept for the trace: $DC19-$DC1A, inside the first handler text ("Unsupported
                                ; media type"), which this measuring build gives up
    endif
        ld de,RESEND
        or a
        sbc hl,de
        jr c,nomem              ; it reaches into our part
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
        jp nz,r_load            ; warm: no banner, COMMAND.COM's cells as they are (its warm flag too), COMMAND.COM
                                ; loaded again, as Microsoft's does after CALL SYSTEM (handover_20261214.out)
        ld hl,CK_START          ; COMMAND.COM's cells: all zero (cold start, no batch, nothing registered)
        ld de,CK_START+1
        ld bc,CELLEND-CK_START
        ld (hl),0
        ldir
        ld de,banner
        ld c,9
        call r_disp
        jp r_load               ; COMMAND.COM, entered at $0100

nomem:  ld de,memtxt
        ld c,9
        call r_disp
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

wflag:  db 0                    ; $F340 as the start found it

banner: db 13, 10, "MSX-DOS version 1.03", 13, 10, "zerobas-dos, BSD-2-Clause", 13, 10, "$"
memtxt: db "MSXDOS.SYS: the disk ROM's RAM reaches into ours", 13, 10, "$"

resimg: incbin "../../build/resident.bin"
rtimg:  incbin "../../build/restext.bin"
