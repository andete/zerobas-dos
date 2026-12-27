; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS2.SYS: addresses. [P] published, [M] measured (docs/interface/dos2.md).

TPA     equ 0100h
LOADFL  equ 0037h               ; LOAD_FLAG [P Program Interface, 3.5]: every $0005 call clears it [M dos2flag]
; RBASE, the resident part's start, comes from tools/make_sys2.py: $DB00, and the start moves it by whole pages.
; ($0006) = RBASE + 6 while the shell runs; COMMAND2.COM puts its own $0500 lower [M]
HOME    equ 0DDh                ; BIOS / 256 in the file
LOWEST  equ 0C2h                ; the lowest page it goes to [M dos2low]
BELOW   equ 0A07h               ; from BIOS to ($F349), at least [M dos2low]
BIOS    equ RBASE+0200h             ; ($0001) = BIOS + 3 [M]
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
AUXIN   equ 0F371h              ; the kernel's AUX entries (without a driver: 1Ah, nothing) [M; ruling of 2026-12-27, spec-plan.md]
AUXOUT  equ 0F374h
