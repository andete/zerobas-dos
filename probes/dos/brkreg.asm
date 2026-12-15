; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; brkreg -- M1 slice 4: the registers MSXDOS.SYS re-enters the shell with, after a program's RET and after a Ctrl-C.
; It registers a 4-byte resident block at $B000 the way COMMAND.COM registers its own ($D613 start, $D615 length in
; words, $D617 the word sum; shell.md), a jump to `regs` below (the TPA is not reloaded while the check passes). Then:
;   default   CONIN (01h): a Ctrl-C there goes through the ROM to MSXDOS.SYS's $F325 handler
;   RETONLY   RET at once: the passing warm boot
; `regs` prints "IN AF= BC= DE= HL= IX= IY= SP=" (the interface crossing's registers, ours to record) and stays.
;   then each of $D613-$D658 that changed since the program started: " C" + its address ($D619 / $D61A, the
;   batch flag and the warm flag, shell.md, with their value)
; Run: probes/dos/runs/m1_brkreg.sh

        org 0100h

start:  ld hl,0D613h            ; the interface cells, as they are now (shell.md: $D613-$D658)
        ld de,cells
        ld bc,NCELL
        ldir
        ld hl,resblk
        ld de,0B000h
        ld bc,4
        ldir
        ld hl,(0B000h)
        ld de,(0B002h)
        add hl,de
        ld (0D617h),hl
        ld hl,0B000h
        ld (0D613h),hl
        ld hl,2
        ld (0D615h),hl
    ifdef RETONLY
        ret
    else
        ld c,1
        call 0005h
        ld e,'?'                ; a key other than Ctrl-C came back
        ld c,2
        jp 0005h
    endif

resblk: jp regs
        db 0

regs:   ld (rsp),sp
        ld sp,stack
        push iy
        push ix
        push hl
        push de
        push bc
        push af
        ld de,s_in
        ld c,9
        call 0005h
        ld hl,names
        ld (np),hl
        ld a,6
        ld (cnt),a
r1:     ld de,(np)
        ld c,9
        call 0005h
        ld hl,(np)
        ld de,5
        add hl,de
        ld (np),hl
        pop hl                  ; AF first, then BC DE HL IX IY
        call pw
        ld hl,cnt
        dec (hl)
        jr nz,r1
        ld de,s_sp
        ld c,9
        call 0005h
        ld hl,(rsp)
        call pw
        ld hl,0D613h            ; each interface cell that changed: " C" and its address (the batch cells
        ld de,cells             ; $D619 / $D61A also with their value)
        ld b,NCELL
c1:     ld a,(de)
        cp (hl)
        jr z,c2
        push bc
        push de
        push hl
        ld e,' '
        ld c,2
        call 0005h
        ld e,'C'
        ld c,2
        call 0005h
        pop hl
        push hl
        call pw
        pop hl
        push hl
        ld a,h
        cp 0D6h
        jr nz,c3
        ld a,l
        cp 19h
        jr z,c4
        cp 1Ah
        jr nz,c3
c4:     ld e,'='
        ld c,2
        call 0005h
        pop hl
        push hl
        ld a,(hl)
        call phex
c3:     pop hl
        pop de
        pop bc
c2:     inc hl
        inc de
        djnz c1
        ld de,s_bang
        ld c,9
        call 0005h
stay:   jr stay

pw:     ld a,h
        call phex
        ld a,l
phex:   push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,nib1
        add a,7
nib1:   push hl
        ld e,a
        ld c,2
        call 0005h
        pop hl
        ret

s_in:   db "IN$"
names:  db " AF=$"
        db  " BC=$"
        db  " DE=$"
        db  " HL=$"
        db  " IX=$"
        db  " IY=$"
s_sp:   db " SP=$"
s_bang: db " !$"
NCELL   equ 0D659h-0D613h
rsp:    dw 0
np:     dw 0
cnt:    db 0
        ds 64
stack:
cells:  ds NCELL
        end start
