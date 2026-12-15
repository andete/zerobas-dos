; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The disk-error handler's longer texts (build-design 3.1, 3.3), assembled for RTBASE, after our variables;
; msxdos.asm copies them there at the start. Each ends with bit 7 set on its last character (resident.asm's pstr).

        include "../inc/msxdos.inc"

        org RTBASE

rt_base:
t_um:   db "Unsupported media typ", "e"+80h
t_q:    db "Abort, Retry, Ignore?", " "+80h
t_wp:   db "Write protec", "t"+80h
t_nr:   db "Not read", "y"+80h
rt_end:
