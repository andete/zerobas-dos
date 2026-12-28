; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- the loader (docs/build-design.md section 4). MSXDOS.SYS loads the whole file at $0100 and enters it
; there, at power-on and at every reload. The loader sets our own stack, copies the shell (shell.asm, assembled for
; CBASE on its own; its symbols included here) to CBASE, registers it, and at power-on does the cold start -- the
; banner, AUTOEXEC.BAT or the date prompt -- here, outside the checked area, before the shell's prompt. After a program, MSXDOS.SYS re-enters the
; shell at CBASE itself while the registered area still sums right; this loader runs only when the file is loaded.

        include "../../build/shell.sym"

        org TPA

        ld a,(7)                ; k, the pages MSX-DOS sits below $D606: we move with it, as Microsoft's COMMAND.COM
        ld b,a                  ; (D-M4RELOC, m4_cmdplace_20261216.out); every address of ours below in this file
        ld a,0D6h               ; k pages lower (tools/reloc.py)
        sub b
        call nz,relocate
        ld sp,STKTOP            ; our own stack before anything (shell.md)
        ld hl,image
        ld de,CBASE
        ld bc,c_end-CBASE
        ldir
        call register           ; at our start and after every reload, as Microsoft's (shell.md)
        ld a,(WARMF)
        or a
        jp nz,warm              ; a reload: straight to the prompt
        inc a
        ld (WARMF),a            ; non-zero: warm from now on
        ld de,t_banner
        call prs
        ld hl,t_auto            ; AUTOEXEC.BAT: run in place of the date prompt (batch.md; shell.md: the FOPEN after
        ld (cmdpos),hl          ; the banner)
        ld de,cmdfcb
        call pfcb
        ld hl,t_bat
        ld de,cmdfcb+9
        ld bc,3
        ldir
        ld de,cmdfcb
        ld c,F_FOPEN
        call BDOS
        inc a
        jr z,cold1
        ld hl,t_autoe           ; no line started it: %0 is empty as well (batch.md, cmd_autoexec)
        ld (cmdpos),hl
        call batini
        jp warm
cold1:  ld a,(CLOCKF)           ; a clock: no date prompt (shell.md)
        or a
        call z,dprompt
        jp warm

; register: the checked area's start, length in words and sum into MSXDOS.SYS's cells (shell.md)
register:
        ld hl,CBASE
        ld (CK_START),hl
        ld bc,CKWORDS
        ld (CK_LEN),bc
        ld de,0
reg1:   ld a,(hl)
        inc hl
        add a,e
        ld e,a
        ld a,(hl)
        inc hl
        adc a,d
        ld d,a
        dec bc
        ld a,b
        or c
        jr nz,reg1
        ld (CK_SUM),de
        ret

t_banner: db 13, 10, "COMMAND version 1.11", 13, 10, "$"   ; (1.11's: one CR LF less than 1.08's, D-CMD111)
t_auto: db "AUTOEXEC"
t_autoe: db 13

        include "../inc/reloc.inc"

image:  incbin "../../build/shell.bin"
reltab: incbin "../../build/command.rel" ; the relocation table, last: tools/reloc.py
