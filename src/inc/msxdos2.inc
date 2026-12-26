; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS2.SYS: addresses. [P] published, [M] measured (docs/interface/dos2.md).

TPA     equ 0100h
RBASE   equ 0DB00h              ; ($0006) = RBASE + 6 while the shell runs; COMMAND2.COM puts its own $0500 lower [M]
BIOS    equ 0DD00h              ; ($0001) = BIOS + 3 [M]
F37D    equ 0F37Dh              ; the kernel's function entry [P]
DISKVE  equ 0F323h              ; holds the address of a word with the disk-error routine's address [M]
BREAKV  equ 0F325h              ; the same, a program's end [M]
WARMF   equ 0F340h              ; 0 when the kernel booted us, not 0 after Disk BASIC ran [M]
KRNLOW  equ 0F349h              ; the lowest address the kernel uses in page 3 [M]: HIMEM as it was at the boot. HIMEM itself
                                ; will not do: BASIC's CLEAR lowers it, and CALL SYSTEM must work after that
EXTBIO  equ 0FFCAh              ; [P] device 4: the mapper support routines
ENASLT  equ 0024h               ; [P]
DOSVER  equ 0230h
CALSLT  equ 001Ch               ; [P] IY high the slot, IX the address
EXPTBL  equ 0FCC1h              ; the main ROM's slot [P]
AUXIN   equ 0F371h              ; the kernel's jumps to the AUX routines ($F327, $F32C; without a driver: 1Ah, nothing) [M]
AUXOUT  equ 0F374h
