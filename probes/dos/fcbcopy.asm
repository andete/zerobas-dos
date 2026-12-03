; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; fcbcopy -- completeness map S7: which bytes of a caller's FCB MSXDOS.SYS hands back after an FCB function. Under
; Microsoft's MSX-DOS the ROM works on a copy at $DA40 (phase0-surface.md); this compares, function by function, the
; caller's FCB after `CALL $0005` (MSXDOS.SYS, its copy) with the FCB after the same call through `CALL $F37D` (the
; disk ROM on our FCB directly), each chain on a fresh FCB with the same bytes going in.
;
; A .COM, run from the prompt (probes/dos/fcbcopy_probe.py). Only its own memory: the FCB at $B800, the DTA at $B900.
; FCB going in: drive 0, the name, +12 = 0, +13..+36 = C0h + offset (a pattern any write shows), then sentinels
; 5Ah 5Bh 5Ch at +37..+39. Steps reset fields a call needs: record size 1 and random record 0 before RDBLK / WRBLK,
; the new name at +16..+27 before FREN.
;
; Record at $B000 (its own): "FCBC", run counter +4, done +5 (1), rows +6, then rows from $B010, 44 bytes each:
;   path (1 $0005, 2 $F37D), function, A after, -, the 40 bytes $FCB+0..+39 after the call.

REC     equ 0B000h
ROWS    equ REC+10h
RLEN    equ 44
FCB     equ 0B800h              ; above the record (B010h + 26 rows x 44 bytes ends at B488h)
DTA     equ 0B900h

        org 0100h

start:  ld hl,REC+4
        inc (hl)
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        xor a
        ld (REC+5),a
        ld (REC+6),a
        ld hl,ROWS
        ld (recp),hl
        ld hl,DTA
        ld de,DTA+1
        ld bc,130-1
        ld (hl),'D'
        ldir
        ld a,1
        ld (path),a
        call chain              ; through $0005
        ld a,2
        ld (path),a
        call chain              ; through $F37D
        ld a,1
        ld (REC+5),a
        ret                     ; back to COMMAND.COM

; one chain of steps through the path in (path)
chain:  ld c,1Ah                ; SETDTA, not recorded
        ld de,DTA
        call bdos
        ld hl,steps
ch_lp:  ld a,(hl)
        or a
        ret z
        ld (fn),a
        inc hl
        ld a,(hl)               ; setup kind
        inc hl
        push hl
        call setup
        ld a,(fn)
        ld c,a
        ld de,FCB
        ld hl,1                 ; RDBLK / WRBLK: one record
        call bdos
        ld (result),a
        ; the row: path, function, A, then FCB+0..+39
        ld hl,(recp)
        ld a,(path)
        ld (hl),a
        inc hl
        ld a,(fn)
        ld (hl),a
        inc hl
        ld a,(result)
        ld (hl),a
        inc hl
        ld (hl),0
        inc hl
        ex de,hl
        ld hl,FCB
        ld bc,40
        ldir
        ld (recp),de
        ld hl,REC+6
        inc (hl)
        pop hl
        jr ch_lp

; CALL $0005 or CALL $F37D (C the function), as (path) says
bdos:   ld a,(path)
        cp 1
        jp z,0005h
        jp 0F37Dh

; set the FCB up for a step: 0 none, 1 SIMPLE.BAS, 2 ZZW.TMP, 3 FREN's new name ZZR.TMP, 4 ZZR.TMP, 5 record size 1
; and random record 0
setup:  or a
        ret z
        cp 1
        ld hl,n_read
        jr z,fresh
        cp 2
        ld hl,n_write
        jr z,fresh
        cp 4
        ld hl,n_ren
        jr z,fresh
        cp 3
        jr z,ren
        ld a,1                  ; 5
        ld (FCB+14),a
        xor a
        ld (FCB+15),a
        ld (FCB+33),a
        ld (FCB+34),a
        ld (FCB+35),a
        ld (FCB+36),a
        ret
ren:    xor a
        ld (FCB+16),a
        ld hl,n_ren
        ld de,FCB+17
        ld bc,11
        ldir
        ret
fresh:  push hl
        ld hl,FCB+13
        ld b,24
        ld a,0C0h+13
fr_lp:  ld (hl),a
        inc hl
        inc a
        djnz fr_lp
        ld (hl),5Ah
        inc hl
        ld (hl),5Bh
        inc hl
        ld (hl),5Ch
        xor a
        ld (FCB),a
        ld (FCB+12),a
        pop hl
        ld de,FCB+1
        ld bc,11
        ldir
        ret

; the steps: function, setup kind
steps:  db 0Fh, 1               ; FOPEN SIMPLE.BAS
        db 14h, 0               ; RDSEQ
        db 24h, 0               ; SETRND
        db 21h, 0               ; RDRND
        db 23h, 0               ; FSIZE
        db 27h, 5               ; RDBLK, one 1-byte record
        db 10h, 0               ; FCLOSE
        db 16h, 2               ; FMAKE ZZW.TMP
        db 15h, 0               ; WRSEQ (128 x "D")
        db 26h, 5               ; WRBLK, one 1-byte record
        db 10h, 0               ; FCLOSE
        db 17h, 3               ; FREN ZZW.TMP -> ZZR.TMP
        db 13h, 4               ; FDEL ZZR.TMP
        db 0

magic:  db "FCBC"
n_read: db "SIMPLE  BAS"
n_write: db "ZZW     TMP"
n_ren:  db "ZZR     TMP"
path:   db 0
fn:     db 0
result: db 0
recp:   dw 0

        end start
