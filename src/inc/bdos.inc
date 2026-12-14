; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Published BDOS entry and function numbers (MSX2 Technical Handbook, the MSX-DOS 1 function table).

BDOS    equ 0005h       ; the BDOS entry a program calls, function in C
CONIN   equ 01h         ; console input with echo
STROUT  equ 09h         ; print the string at DE up to a '$'
