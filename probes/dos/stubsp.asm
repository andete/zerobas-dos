; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; stubsp -- M2 slice 0 (probes/dos/runs/m2_stub.sh): the M0 stub COMMAND.COM with one change, its own stack below
; $C000 before the first BDOS call (the stub keeps SP = $DC00 as MSXDOS.SYS enters it). Does STROUT then return?

        include "../../src/inc/bdos.inc"

        org 0100h

        ld sp,0C000h
        ld de, banner
        ld c, STROUT
        call BDOS
loop:   ld c, CONIN
        call BDOS
        jr loop

banner: db "zerobas-dos COMMAND.COM stub, own SP", 13, 10, "$"
