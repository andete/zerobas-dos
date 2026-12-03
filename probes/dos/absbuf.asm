; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; absbuf -- absolute sector I/O through $0005 under MSX-DOS, the buffer in each page (D-P0ABSBUF).
;
; Run from AUTOEXEC.BAT on a copy of the oracle disk, under Microsoft's MSXDOS.SYS / COMMAND.COM. For each buffer
; ($C000 page 3, $8000 page 2, $4000 page 1, $2000 page 0 -- safest first): SETDTA, RDABS sector 1 (the first FAT
; sector) and, only when that read returned A=0 and the buffer starts F9 FF FF, WRABS the same bytes back.
; Records at $0400 (the probe's own); never returns to COMMAND.COM. A row that does not return is resumed by the
; harness (probes/dos/absbuf_probe.py) at hang_res.
; Assemble: pasmo absbuf.asm ABSBUF.COM absbuf.sym

BDOS    equ 0005h
REC     equ 0400h               ; "ABSB", prog, done, -, -, then 4 rows of 16 bytes from REC+8
; row: +0 buffer (word), +2 RDABS A, +3 RDABS F, +4 WRABS A, +5 WRABS F, +6 status (0 both returned, 1 write
;      skipped, 2 read hung, 3 write hung), +7 -, +8 first 4 bytes after the read, +12 16-bit sum of 512 bytes

        org 0100h

start:  ld sp,stack              ; our own stack, inside the program
        ld hl,REC
        ld de,REC+1
        ld bc,8+4*16-1
        ld (hl),0
        ldir
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        xor a
        ld (rowi),a
rowlp:  ld a,(rowi)
        cp 4
        jp z,done
        ld hl,REC+4
        inc (hl)
        ; row record
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,REC+8
        add hl,de
        ld (recp),hl
        ld a,(rowi)
        add a,a
        ld e,a
        ld d,0
        ld hl,bufs
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (buf),de
        ld ix,(recp)
        ld (ix+0),e
        ld (ix+1),d
        ; say which row on the screen, so a prompt shows its context
        ld a,(rowi)
        add a,'0'
        ld (rowmsg+4),a
        ld de,rowmsg
        ld c,09h
        call BDOS
        ; clear the buffer to 55h so a read that did nothing shows
        ld hl,(buf)
        ld d,h
        ld e,l
        inc de
        ld bc,511
        ld (hl),55h
        ldir
        ld de,(buf)
        ld c,1Ah                ; SETDTA
        call BDOS
        ld a,2
        ld (stat),a
        ld (row_sp),sp
        ld de,1                 ; sector 1
        ld hl,0100h             ; H = 1 sector, L = drive A
        ld c,2Fh                ; RDABS
        call BDOS
        ld ix,(recp)
        ld (ix+2),a
        push af
        pop bc
        ld (ix+3),c
        ld hl,(buf)
        ld a,(hl)
        ld (ix+8),a
        inc hl
        ld a,(hl)
        ld (ix+9),a
        inc hl
        ld a,(hl)
        ld (ix+10),a
        inc hl
        ld a,(hl)
        ld (ix+11),a
        ; sum
        ld hl,(buf)
        ld bc,512
        ld de,0
sum:    ld a,(hl)
        add a,e
        ld e,a
        jr nc,sum1
        inc d
sum1:   inc hl
        dec bc
        ld a,b
        or c
        jr nz,sum
        ld (ix+12),e
        ld (ix+13),d
        ; write back only a real FAT read
        ld a,(ix+2)
        or a
        jr nz,skipwr
        ld a,(ix+8)
        cp 0F9h
        jr nz,skipwr
        ld a,(ix+9)
        cp 0FFh
        jr nz,skipwr
        ld a,(ix+10)
        cp 0FFh
        jr nz,skipwr
        ld a,3
        ld (stat),a
        ld (row_sp),sp
        ld de,1
        ld hl,0100h
        ld c,30h                ; WRABS
        call BDOS
        ld ix,(recp)
        ld (ix+4),a
        push af
        pop bc
        ld (ix+5),c
        ld (ix+6),0
        jr next
skipwr: ld ix,(recp)
        ld (ix+6),1
next:   ld hl,rowi
        inc (hl)
        jp rowlp

; the harness sets PC here when a call has not returned for 10 s
hang_res:
        ld sp,(row_sp)
        ld ix,(recp)
        ld a,(stat)
        ld (ix+6),a
        jr next

done:   ld a,1
        ld (REC+5),a
        ld de,donemsg
        ld c,09h
        call BDOS
fin:    jr fin

bufs:   dw 0C000h, 8000h, 4000h, 2000h
magic:  db "ABSB"
rowmsg: db "ROW  ",13,10,"$"
donemsg: db "ABSBUF DONE",13,10,"$"
rowi:   db 0
recp:   dw 0
buf:    dw 0
stat:   db 0
row_sp: dw 0
        ds 64
stack:

        end start
