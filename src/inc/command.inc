; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Addresses our COMMAND.COM works with (docs/build-design.md section 4), each from the page that measured it.

; ---- our memory ----
; Every address here is for MSX-DOS at ($0006) = $D606 less SHIFT: the build assembles the shell and the loader again
; one and two pages lower (--equ RSHIFT, tools/reloc.py); the loader moves the shell by ($0006), as Microsoft's
; COMMAND.COM moves with MSXDOS.SYS (D-M4RELOC, m4_cmdplace_20261216.out)
    if defined RSHIFT
SHIFT    equ RSHIFT
    else
SHIFT    equ 0
    endif
CBASE    equ 0C300h-SHIFT     ; the shell's code and constants: the area registered with MSXDOS.SYS (checked after
                        ; every program); the build checks that it ends below VARBASE (Makefile). $C300: COPY's
                        ; buffer ends at $C2FF, as Microsoft's (COPY.md)
; VARBASE: the variables, right after the code -- defined in shell.asm after c_end (an EQU on a label not yet seen
; came out 0 under pasmo 0.5.3, Ubuntu's: m3_pasmo053_20261216.out)
STKTOP   equ 0D600h-SHIFT     ; our own stack top, set before the first $0005 call (entered with SP = $DC00, a BDOS
                        ; call from there does not return under Microsoft's MSXDOS.SYS)      [shell.md]
PROGSP   equ 0D529h-SHIFT     ; a program's SP, $0000 on top: its RET is the warm boot   [program-environment.md]
PROGIY   equ 0DA40h-SHIFT     ; a program's IY at entry, as Microsoft's (moves with ($0006))  [program-environment.md]

; ---- MSXDOS.SYS's cells for COMMAND.COM (shell.md) ----
CK_START equ 0D613h-SHIFT     ; the registered start: where MSXDOS.SYS re-enters after a passing check
CK_LEN   equ 0D615h-SHIFT     ; its length in words (11 or more: entered by a jump)
CK_SUM   equ 0D617h-SHIFT     ; the 16-bit sum of its little-endian words
BATCHF   equ 0D619h-SHIFT     ; a batch file is running
WARMF    equ 0D61Ah-SHIFT     ; COMMAND.COM's warm flag: 0, start as at power-on (banner, date prompt)
; the rest of the batch block, $D61B-$D6D4 (batch.md): ours, laid out as we like but for the FCB, where Microsoft's
; keeps its own (m2_slice4_20261216.out: its batch reads go through $D62F)
BLAST    equ 0D61Bh-SHIFT     ; the last byte a batch line read (at the file's end: CR, then LF)
BBYTE    equ 0D61Ch-SHIFT     ; the DMA a batch line is read into, one byte at a time
BFCB     equ 0D62Fh-SHIFT     ; the batch file's FCB (37 bytes): opened again for every line, its random record the place
BARGS    equ 0D654h-SHIFT     ; the line that started it, to its CR (128 bytes, to $D6D3): %0-%9 are its words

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
CRTCNT   equ 0F3B1h     ; the screen's rows                                  [MSX2 TH appendix 4]
CSRX     equ 0F3DDh     ; the cursor's column, 1 = the left edge             [MSX2 TH appendix 4]
LINL40   equ 0F3AEh     ; the width SCREEN 0 starts with (INITXT)            [MSX2 TH appendix 4]
LINL32   equ 0F3AFh     ; the width SCREEN 1 starts with (INIT32)
EXPTBL   equ 0FCC1h     ; the main ROM's slot (its first byte)               [MSX2 TH appendix 4]

; ---- the BIOS (MSX2 Technical Handbook ch.2 appendix 1), called through page 0's CALSLT under DOS ----
DROMON   equ 0F368h     ; the disk ROM's RAM routine: the disk ROM into page 1               [rom-surface.md]
DRBASIC  equ 4022h      ; the disk ROM's entry to Disk BASIC (BASIC)                         [rom-surface.md]
DRFMT    equ 4025h      ; the disk ROM's FORMAT dialogue, returns                            [rom-surface.md]
CALSLT   equ 001Ch      ; call IX in slot IYH (MSXDOS.SYS's page 0)                         [MSX2 TH ch.3, appx 1]
RDSLT    equ 000Ch      ; read the byte at HL in slot A (MSXDOS.SYS's page 0); interrupts off after [MSX2 TH appx 1, program-environment.md]
INITXT   equ 006Ch      ; SCREEN 0, the width LINL40, the screen cleared
INIT32   equ 006Fh      ; SCREEN 1, the width LINL32, the screen cleared

; ---- BDOS functions (MSX2 Technical Handbook ch.3 4) ----
F_CONIN  equ 01h
F_INNOE  equ 08h      ; console input, no echo
F_DIRIO  equ 06h      ; direct console I/O: E = a character to write (FFh: read)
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
F_SDATE  equ 2Bh        ; HL the year, D the month, E the day: A = 0, or FFh refused
F_GTIME  equ 2Ch        ; H the hour, L the minutes, D the seconds, E the hundredths
F_STIME  equ 2Dh        ; the same in: A = 0, or FFh refused
F_SETVF  equ 2Eh        ; E = 0 verify off, else on
