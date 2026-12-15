; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- M0 stub (docs/build-design.md section 5). Entered at $0100 as a program; prints one line through
; the BDOS and then reads keys (CONIN) for ever. M2 replaces it with the shell of build-design section 4.
; Its own stack first: entered with SP = $DC00, a BDOS call from there never returned under Microsoft's MSXDOS.SYS (its
; line showed again every 13 s; m2_stub_20261215.out).

        include "../inc/bdos.inc"

        org 0100h

        ld sp, 0C000h
        ld de, banner
        ld c, STROUT
        call BDOS
loop:   ld c, CONIN
        call BDOS
        jr loop

banner: db "zerobas-dos COMMAND.COM stub", 13, 10, "$"
