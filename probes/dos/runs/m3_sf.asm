; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; SF.COM (m3_sfdrive.txt): SFIRST for "A:SF.COM", then prints the result + '0' and the DTA's first byte + '0'.
; pasmo m3_sf.asm sf.com; the hex is m3_sfdrive.txt's F: line (m3_reload_drive.sh checks they match).

        org 100h
        ld de,dta
        ld c,1Ah
        call 5
        ld de,fcb
        ld c,11h
        call 5
        add a,'0'               ; '0' found, '/' (FF+'0') not
        ld e,a
        ld c,2
        call 5
        ld a,(dta)
        add a,'0'               ; the DTA's first byte as a digit
        ld e,a
        ld c,2
        jp 5
fcb:    db 1,"SF      COM"
        ds 25,0
dta:
