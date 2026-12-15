; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- the loader (docs/build-design.md section 4). MSXDOS.SYS loads the whole file at $0100 and enters it
; there, at power-on and at every reload. The loader sets our own stack, copies the shell (shell.asm, assembled for
; CBASE on its own; its symbols included here) to CBASE and starts it. After a program, MSXDOS.SYS re-enters the
; shell at CBASE itself while the registered area still sums right; this loader runs only when the file is loaded.

        include "../../build/shell.sym"

        org TPA

        ld sp,STKTOP            ; our own stack before anything (shell.md)
        ld hl,image
        ld de,CBASE
        ld bc,c_end-CBASE
        ldir
        jp c_start

image:  incbin "../../build/shell.bin"
