; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS -- the start (docs/build-design.md 3.2). Entered at $0100 by any boot sector with interrupts off, page 1
; the disk ROM, pages 0, 2 and 3 RAM, BC = HL = our length; SP, IX and IY are the boot sector's (boot-in.md). This part
; runs once and is overwritten by COMMAND.COM; resident.asm (assembled for $D606, its symbols included here) stays.

        include "../../build/resident.sym"

        org TPA

        di
        ld sp,SYSSTK            ; our own stack at once
        push bc                 ; our length
        ld hl,resimg            ; the resident part to $D606
        ld de,r_base
        ld bc,r_end-r_base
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
        call R50A9              ; IX = drive B's DPB
        ld (r_dpbb),ix
        ld hl,CK_START          ; COMMAND.COM's cells: all zero (cold start, no batch, nothing registered)
        ld de,CK_START+1
        ld bc,CELLEND-CK_START
        ld (hl),0
        ldir
        ld hl,r_dskv
        ld (DISKVE),hl
        ld hl,r_brkv
        ld (BREAKV),hl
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

banner: db "MSX-DOS version 1.03", 13, 10, "zerobas-dos, BSD-2-Clause", 13, 10, "$"
memtxt: db "MSXDOS.SYS: the disk ROM's RAM reaches into ours", 13, 10, "$"

resimg: incbin "../../build/resident.bin"
rtimg:  incbin "../../build/restext.bin"
