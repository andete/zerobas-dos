; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- M0 stub (docs/build-design.md section 5). Entered at $0100 as a program; prints one line through
; the BDOS and then reads keys (CONIN) for ever. M2 replaces it with the shell of build-design section 4.
; Under Microsoft's MSXDOS.SYS its line shows again about every 10 s with no key typed (subject_smoke_20261214.out):
; something starts it again; not yet understood.

        include "../inc/bdos.inc"

        org 0100h

        ld de, banner
        ld c, STROUT
        call BDOS
loop:   ld c, CONIN
        call BDOS
        jr loop

banner: db "zerobas-dos COMMAND.COM stub", 13, 10, "$"
