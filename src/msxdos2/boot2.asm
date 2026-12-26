; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The boot sector of our MSX-DOS 2 release disk, from byte 1Eh on; tools/make_release.py puts the disk's parameters in front.
; The disk ROM reads the sector to $C000 and calls $C01E, first with carry clear, then with carry set (published). An
; MSX-DOS 2 kernel loads MSXDOS2.SYS itself, so all that is left to do here is to say so to a machine without one.
; At 20h the volume id, which MSX-DOS 2 knows a disk by, and which UNDEL needs.

        org 0C01Eh
        jr start
        db "VOL_ID",0                   ; 20h; 26h: 0 = no deleted file to bring back lost yet
        db "ZDOS"                       ; 27h: the id
        db 0,0,0,0,0                    ; 2Bh: reserved
start:  ret nc                          ; 30h
        ld de,text
        ld c,9
        call 0F37Dh
        ld c,8                          ; a key, or BASIC clears the screen at once
        call 0F37Dh
        ret                             ; back to the disk ROM, which goes on to BASIC
text:   db 13,10,"This disk needs MSX-DOS 2",13,10
        db "(kernel ROM 2.20 or later).",13,10
        db "Press any key for BASIC $"
        end
