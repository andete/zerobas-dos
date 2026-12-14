; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS.SYS -- M0 stub (docs/build-design.md section 5). Entered at $0100 by the boot sector with interrupts off
; and page 1 the disk ROM (docs/interface/boot-in.md); there is no BDOS yet, so it does nothing visible: it sets
; its own stack (3.2 step 1) and stops. M1 replaces it with the kernel of build-design section 3.

        org 0100h

        di
        ld sp, 0DC00h           ; our own stack at once: SP, IX, IY at entry belong to the boot sector
stop:   halt                    ; interrupts off: the machine stays here
        jr stop
