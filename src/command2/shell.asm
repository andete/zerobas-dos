; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: the file. The transient part, with the resident part (resident.asm) in it. It runs at $0100, where it
; is loaded, and every program is loaded over it. A copy stands below the resident part: that one checks its sum after
; a program and puts it back, or loads the file again if the copy was overwritten. So nothing in here is ever written
; to: all variables are at VARS, behind it. IY points at the resident part's state everywhere (command2.inc, S_...).

        include "../inc/command2.inc"

        org TR
        jp cold                 ; from the file, or run again as we are in memory
        jp progend              ; from the resident part: a program has ended

        include "cold.asm"
        include "line.asm"
        include "run.asm"
        include "io.asm"
        include "spec.asm"
        include "cmdfile.asm"
        include "cmdcopy.asm"
        include "cmddir.asm"
        include "cmdenv.asm"
        include "cmddate.asm"
        include "cmdmisc.asm"
        include "cmdhelp.asm"

resimg: incbin "../../build/c2res.bin"
restab: incbin "../../build/c2res.rel"
tr_end:
        ds (128-((tr_end-TR) and 127)) and 127
tr_top:                         ; whole 128 bytes, for the sum
TRLEN   equ tr_top-TR           ; (behind the label: pasmo 0.5.3 makes 0 of an EQU on a later one)

        include "vars.asm"
