; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Addresses MSXDOS.SYS works with, each from the page that measured it (docs/interface/*.md) or published.

; ---- our memory (docs/build-design.md 3.1) ----
; Every address of ours is for MSX-DOS at $D606 less SHIFT: the build assembles it again one and two pages lower
; (--equ RSHIFT=100h / 200h, tools/reloc.py) and lists the bytes that differ; the start moves the resident part down
; by whole pages when the disk ROM's RAM starts below RESEND0, as Microsoft's does (D-M4RELOC, m4_claim_20261216.out)
    if defined RSHIFT
SHIFT    equ RSHIFT
    else
SHIFT    equ 0
    endif
TPAEND0  equ 0D606h     ; ($0006) unmoved
RESEND0  equ 0DC80h     ; the end of our part unmoved: the start compares $4030's answer with it (never moved)
KMAX     equ 40h        ; the most pages we move down (MSX-DOS at $9606, COMMAND.COM's shell at $8300); fewer
                        ; left: not enough memory. Ours: Microsoft's lowest not measured
TPAEND   equ 0D606h-SHIFT     ; ($0006), the BDOS entry: our resident part starts here      [program-environment.md]
CK_START equ 0D613h-SHIFT     ; checksum: start of the registered area, the re-entry address  [shell.md]
CK_LEN   equ 0D615h-SHIFT     ;           its length in words
CK_SUM   equ 0D617h-SHIFT     ;           the 16-bit sum of its little-endian words
BATCHF   equ 0D619h-SHIFT     ; a batch is running (COMMAND.COM's)
WARMF    equ 0D61Ah-SHIFT     ; COMMAND.COM's warm flag (0: start as at power-on)
CELLEND  equ 0D6D4h-SHIFT     ; the last of COMMAND.COM's cells, $D613-$D6D4: its batch area reaches $D6D4 (a full
                        ; command line, m1_batcharea_20261215.out)                      [build-design.md 3.2]
SYSSTK   equ 0DC00h-SHIFT     ; our stack top; COMMAND.COM is entered with SP here            [shell.md]
VARS     equ 0DC00h-SHIFT     ; our variables, $DC00-$DC5A (spare: nothing else writes there)  [build-design.md 3.1]
RTBASE   equ 0DC18h-SHIFT     ; the disk-error handler's long texts, copied there at the start (restext.asm)
LDFCB    equ 0DC5Bh-SHIFT     ; the FCB COMMAND.COM is loaded with (IY at its entry)          [shell.md, rom-surface.md]
RESEND   equ 0DC80h-SHIFT     ; the end of our part, as passed to $50A9 (DE)                  [rom-surface.md]
CODEEND  equ 0DB34h-SHIFT     ; the resident code must end below this: the stack grows down from SYSSTK (measured
                        ; to $DB48, stack_depth_more_20261215.out: 20 bytes left)

; ---- the disk ROM: published RAM cells and de-facto entries (rom-surface.md) ----
DISKVE   equ 0F323h     ; pointer to a word holding the disk-error handler's address
BREAKV   equ 0F325h     ; pointer to a word holding the Ctrl-C handler's address
ROMP1    equ 0F368h     ; page 1 to the disk ROM (through page-0 ENASLT)
RAMP1    equ 0F36Bh     ; page 1 to page 3's RAM slot
F306     equ 0F306h     ; set to 01h before each entry by RET; if the ROM's handler leaves it set, the caller gets
                        ; HL = B, A (as through $F37D)                                    [rom-surface.md]
F340     equ 0F340h     ; MSX-DOS's warm flag: 0 after the disk ROM's cold start; non-zero, the start is a restart
                        ; (BASIC's CALL SYSTEM): no banner, COMMAND.COM warm  [shell.md, m1_f346_20261215.out]
F37D     equ 0F37Dh     ; the disk ROM's BDOS entry for Disk BASIC (C = function)
R4030    equ 4030h      ; returns HL = the bottom of the disk ROM's RAM
R50A9    equ 50A9h      ; HL = $D606, DE = $DC80: returns IX = DE = drive B's DPB

; ---- BIOS (MSX2 Technical Handbook appendix 1 / 4) ----
EXPTBL   equ 0FCC1h     ; the main ROM's slot

; ---- page 0 (program-environment.md) ----
SSW      equ 0040h      ; our secondary-slot switcher, copied into page 0 (runs while page 3 is switched)
DEFDMA   equ 0080h
TPA      equ 0100h
