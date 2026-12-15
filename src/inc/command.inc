; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Addresses our COMMAND.COM works with (docs/build-design.md section 4), each from the page that measured it.

; ---- our memory ----
CBASE    equ 0C300h     ; the shell's code and constants: the area registered with MSXDOS.SYS (checked after
                        ; every program); the build checks that it ends below VARBASE (Makefile). $C300: COPY's
                        ; buffer ends at $C2FF, as Microsoft's (COPY.md)
VARBASE  equ 0D300h     ; variables, buffers and our stack: not checked, so they may change   [build-design.md 4]
STKTOP   equ 0D600h     ; our own stack top, set before the first $0005 call (entered with SP = $DC00, a BDOS
                        ; call from there does not return under Microsoft's MSXDOS.SYS)      [shell.md]
PROGSP   equ 0D529h     ; a program's SP, $0000 on top: its RET is the warm boot   [program-environment.md]

; ---- MSXDOS.SYS's cells for COMMAND.COM (shell.md) ----
CK_START equ 0D613h     ; the registered start: where MSXDOS.SYS re-enters after a passing check
CK_LEN   equ 0D615h     ; its length in words (11 or more: entered by a jump)
CK_SUM   equ 0D617h     ; the 16-bit sum of its little-endian words
BATCHF   equ 0D619h     ; a batch file is running
WARMF    equ 0D61Ah     ; COMMAND.COM's warm flag: 0, start as at power-on (banner, date prompt)

; ---- page 0 (program-environment.md) ----
BDOS     equ 0005h
FCB1     equ 005Ch      ; the first parameter as an FCB
FCB2     equ 006Ch      ; the second
TAIL     equ 0080h      ; the command tail: length, text, CR; also the default DMA
TPA      equ 0100h

; ---- the disk ROM's and the BIOS's cells ----
DATFMT   equ 0F30Eh     ; the date format: 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY             [shell.md]
CLOCKF   equ 0F338h     ; non-zero: a clock, no date prompt at the cold start             [shell.md]
LINLEN   equ 0F3B0h     ; the line width                                    [MSX2 TH appendix 4]
CRTCNT   equ 0F3B1h     ; the screen's rows
CSRX     equ 0F3DDh     ; the cursor's column, 1 = the left edge

; ---- BDOS functions (MSX2 Technical Handbook ch.3 4) ----
F_CONIN  equ 01h
F_CONOUT equ 02h
F_STROUT equ 09h
F_BUFIN  equ 0Ah
F_SELDSK equ 0Eh
F_FOPEN  equ 0Fh
F_FCLOSE equ 10h
F_SFIRST equ 11h
F_SNEXT  equ 12h
F_FDEL   equ 13h
F_RDSEQ  equ 14h
F_FMAKE  equ 16h
F_FREN   equ 17h
F_LOGIN  equ 18h
F_CURDRV equ 19h
F_SETDTA equ 1Ah
F_ALLOC  equ 1Bh
F_WRBLK  equ 26h
F_RDBLK  equ 27h
F_GDATE  equ 2Ah
