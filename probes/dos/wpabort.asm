; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; wpabort -- M1 slice 4 (cmd_open_wp): what follows an Abort of a write-protect error. Run from a write-protected disk
; by bdosmap_probe.py --com wpabort.asm --ro. Puts "AAA" into the BIOS's keyboard buffer (KEYBUF $FBF0, PUTPNT $F3F8:
; MSX2 TH appendix 4), as typed-ahead answers, then with ROW ($B000) = 1 makes a new file (FMAKE 16h, which writes
; the directory). If FMAKE returns: ROW = 2, "R" and A printed, then ROW = FFh and RET.
; With COPY = 1 (pasmo --equ COPY=1) first as COPY does: FOPEN SECOND.DAT, SETDTA, RDBLK 128 bytes (m1_wp_20261215.out).
; With COPY = 2 only the keys and ROW = 1, then RET: the AUTOEXEC.BAT line after it (bdosmap_probe --then) is recorded.

    if not defined COPY
COPY    equ 0
    endif

ROW     equ 0B000h
PUTPNT  equ 0F3F8h
KEYBUF  equ 0FBF0h
KEYEND  equ 0FC18h

        org 0100h

start:  xor a
        ld (ROW),a
        di
        ld b,3
        ld hl,(PUTPNT)
put0:   ld (hl),'A'
        inc hl
        ld a,l
        cp KEYEND AND 0FFh
        jr nz,put1
        ld a,h
        cp KEYEND SHR 8
        jr nz,put1
        ld hl,KEYBUF
put1:   djnz put0
        ld (PUTPNT),hl
        ei
        ld a,1
        ld (ROW),a
    if COPY = 2
        ret
    endif
    if COPY = 1
        ld de,src
        ld c,0Fh
        call 0005h
        ld de,buf
        ld c,1Ah
        call 0005h
        ld hl,1
        ld (src+14),hl
        ld de,src
        ld hl,128
        ld c,27h
        call 0005h
    endif
        ld de,fcb
        ld c,16h
        call 0005h
        push af
        ld a,2
        ld (ROW),a
        ld e,'R'
        ld c,2
        call 0005h
        pop af
        add a,'0'
        ld e,a
        ld c,2
        call 0005h
        ld a,0FFh
        ld (ROW),a
        ret

fcb:    db 0,"WPABORT TMP"
        ds 25
src:    db 0,"SECOND  DAT"
        ds 25
buf:    ds 128
