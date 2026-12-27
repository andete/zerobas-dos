; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The MSX-DOS 2 tools: error codes [P Program Interface, 7], and the call.

E_IOPT  equ 88h
E_NOPAR equ 89h
E_INP   equ 8Ah
E_IPARM equ 8Bh
E_IDEV  equ 0C1h
E_EOF   equ 0C7h
E_SYSX  equ 0CDh
E_FILRO equ 0D1h
E_DIRX  equ 0CCh
E_NODIR equ 0D6h
E_NOFIL equ 0D7h
E_IDRV  equ 0DBh
E_NORAM equ 0DEh
E_IFORM equ 0F0h
E_NDOS  equ 0F6h

dos     macro f
        ld c,f
        call 5
        endm
