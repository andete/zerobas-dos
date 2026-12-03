; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; bdosmap -- completeness map S7: every MSX-DOS 1 function once through $0005, under Microsoft's MSX-DOS, so the
; tracer (probes/dos/bdosmap_probe.py) can record which ROM entries MSXDOS.SYS's resident code calls for each.
;
; Before each call it writes the row number (the index into `rows` below) to ROW ($B000, its own cell); the tracer
; groups the calls by it and reads each row's function from this table. Files: SECOND.DAT (4 records) is read;
; NEWFILE.TMP made, written, renamed, deleted. When done, ROW = FFh and it returns.

ROW     equ 0B000h
FCB     equ 005Ch
DMA     equ 0080h
BUF     equ 0B100h              ; block / sector buffer (page 2)

        org 0100h

start:  ld hl,rows
next:   ld a,(hl)
        cp 0FFh
        jr z,fin
        ld (rowp),hl
        ld a,(rowi)
        ld (ROW),a
        inc a
        ld (rowi),a
        ld ix,(rowp)
        ld a,(ix+2)             ; prep: 0 none, 1-4 FCB name index, 5 rename NEWFILE.TMP -> RENAMED.TMP
        or a
        call nz,setfcb
        ld ix,(rowp)
        bit 0,(ix+3)            ; flags: 1 FCB record size 64
        jr z,nrs
        ld a,64
        ld (FCB+14),a
        xor a
        ld (FCB+15),a
nrs:    bit 1,(ix+3)            ; flags: 2 random record := rr
        jr z,nrr
        ld a,(ix+4)
        ld (FCB+33),a
        xor a
        ld (FCB+34),a
        ld (FCB+35),a
        ld (FCB+36),a
nrr:    ld e,(ix+6)             ; DE literal
        ld d,(ix+7)
        ld a,(ix+1)             ; DE kind: 0 literal, 1 FCB, 2 DMA, 3 BUF, 4 string
        cp 1
        jr nz,k2
        ld de,FCB
k2:     cp 2
        jr nz,k3
        ld de,DMA
k3:     cp 3
        jr nz,k4
        ld de,BUF
k4:     cp 4
        jr nz,k5
        ld de,str
k5:     ld l,(ix+8)             ; HL
        ld h,(ix+9)
        ld c,(ix+0)             ; function
        call 0005h
        ld hl,(rowp)
        ld de,10
        add hl,de
        jr next
fin:    ld a,0FFh
        ld (ROW),a
        ret

setfcb: push af
        ld hl,FCB
        ld (hl),0
        ld de,FCB+1
        ld bc,36
        ldir
        pop af
        cp 5
        jr nz,sf1
        ld a,3
        ld de,FCB+1
        call cpname
        ld a,4
        ld de,FCB+17
        jr cpname
sf1:    ld de,FCB+1
cpname: dec a
        ld l,a
        ld h,0
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,bc
        add hl,bc
        add hl,bc
        ld bc,names
        add hl,bc
        ld bc,11
        ldir
        ret

names:  db "????????DAT", "SECOND  DAT", "NEWFILE TMP", "RENAMED TMP"
str:    db "MAP$"
rowi:   db 0
rowp:   dw 0

; func, DE kind, prep, flags, rr, pad, DE literal (word), HL (word)
rows:   db 0Ch,0,0,0,0,0
        dw 0,0
        db 19h,0,0,0,0,0
        dw 0,0
        db 18h,0,0,0,0,0
        dw 0,0
        db 0Eh,0,0,0,0,0
        dw 0,0
        db 1Ah,2,0,0,0,0
        dw 0,0
        db 2Ah,0,0,0,0,0
        dw 0,0
        db 2Ch,0,0,0,0,0
        dw 0,0
        db 2Eh,0,0,0,0,0
        dw 0,0
        db 0Bh,0,0,0,0,0
        dw 0,0
        db 02h,0,0,0,0,0
        dw 'M',0
        db 09h,4,0,0,0,0
        dw 0,0
        db 06h,0,0,0,0,0
        dw 0FFh,0
        db 1Bh,0,0,0,0,0
        dw 0,0
        db 11h,1,1,0,0,0
        dw 0,0
        db 12h,1,0,0,0,0
        dw 0,0
        db 0Fh,1,2,0,0,0
        dw 0,0
        db 14h,1,0,0,0,0
        dw 0,0
        db 23h,1,0,0,0,0
        dw 0,0
        db 24h,1,0,0,0,0
        dw 0,0
        db 21h,1,0,2,1,0
        dw 0,0
        db 1Ah,3,0,0,0,0        ; (not a numbered row of its own in the header list: SETDTA to BUF)
        dw 0,0
        db 27h,1,0,3,0,0
        dw 0,3
        db 1Ah,2,0,0,0,0
        dw 0,0
        db 10h,1,0,0,0,0
        dw 0,0
        db 16h,1,3,0,0,0
        dw 0,0
        db 15h,1,0,0,0,0
        dw 0,0
        db 1Ah,3,0,0,0,0
        dw 0,0
        db 26h,1,0,3,0,0
        dw 0,2
        db 1Ah,2,0,0,0,0
        dw 0,0
        db 22h,1,0,2,5,0
        dw 0,0
        db 28h,1,0,2,7,0
        dw 0,0
        db 10h,1,0,0,0,0
        dw 0,0
        db 17h,1,5,0,0,0
        dw 0,0
        db 13h,1,4,0,0,0
        dw 0,0
        db 1Ah,3,0,0,0,0
        dw 0,0
        db 2Fh,0,0,0,0,0
        dw 1,0100h
        db 30h,0,0,0,0,0
        dw 1,0100h
        db 1Ah,2,0,0,0,0
        dw 0,0
        db 2Bh,0,0,0,0,0
        dw 0C1Fh,1999
        db 2Dh,0,0,0,0,0
        dw 3800h,0C22h
        db 0Dh,0,0,0,0,0
        dw 0,0
        db 0FFh

        end start
