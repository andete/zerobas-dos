; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2in -- D-DOS2SIZE, contract A: what an MSXDOS2.SYS finds at its entry.
;
; Put on an emptied COPY of a DOS 2 disk as MSXDOS2.SYS (probes/dos/dos2in_probe.py), so the kernel starts it.
; Published (MSX-DOS 2 System Specification 2.00, 2.2): the file is read to $0100 and jumped to; page 0 has the slot
; and interrupt jumps and a null command line at $0080. Ours; it calls published entries only: $F37D, $0005, EXTBIO
; (device 4: the mapper support routines, Program Interface Specification 5.2) and that jump table's GET_Pn.
;
; The same program runs as a .COM under the original files (dos2in_probe.py --com): what they add to it.
;
; Records at $8000 (page 2, our own segment), written as it goes; REC+4 is the stage reached, REC+5 = 1 when done:
;   +8  AF BC DE HL IX IY SP, +22 AF' BC' DE' HL', +30 I, +31 IFF, +32 port A8h, +33 page 3's secondary register
;   +34 ports FCh-FFh, +38 $0000-$0002, +41 $0005-$0007, +44 $0080-$0083, +48 HIMEM, +50 one bit per published
;       page-0 entry that is not 0 ($000C 14 1C 24 30 38), +51 HOKVLD, +52 the tail marker was loaded (1)
;   +56 EXTBIO 4/1: A, HL; +60 its table's first 8 bytes; +68 EXTBIO 4/2: A, B, C, HL
;   +74 GET_P0..GET_P3
;   +80 tests, 12 bytes each: status (0 returned, 2 did not), fn, AF, BC, DE, HL, IX as found after:
;       $F37D: 6Fh DOSVER, 19h CURDRV, 0Ch CPMVER and the rest of `tests`; then the same through $0005 where it says so
; +400  $0080-$00DF as found (a command line), +496 the cell $F340 (MSX-DOS 1's warm flag, rom-surface.md)
;   +240 ports FCh-FFh and A8h after the tests

REC     equ 8000h
STK     equ 0BF00h

        org 0100h
        ld (REC+20),sp          ; as found; page 2 is ours (the TPA)
        ld sp,STK
        push af
        push bc
        push de
        push hl
        push ix
        push iy
        ex af,af'
        exx
        push af
        push bc
        push de
        push hl
        exx
        ex af,af'
        ld a,i
        push af
        ; clear the record but SP
        ld hl,(REC+20)
        push hl
        ld hl,REC
        ld de,REC+1
        ld bc,511
        ld (hl),0
        ldir
        pop hl
        ld (REC+20),hl
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        pop af
        ld (REC+30),a
        ld a,0
        jp po,i0
        inc a
i0:     ld (REC+31),a
        pop hl
        ld (REC+28),hl          ; HL'
        pop hl
        ld (REC+26),hl          ; DE'
        pop hl
        ld (REC+24),hl          ; BC'
        pop hl
        ld (REC+22),hl          ; AF'
        pop hl
        ld (REC+18),hl          ; IY
        pop hl
        ld (REC+16),hl          ; IX
        pop hl
        ld (REC+14),hl
        pop hl
        ld (REC+12),hl
        pop hl
        ld (REC+10),hl
        pop hl
        ld (REC+8),hl
        in a,(0A8h)
        ld (REC+32),a
        ld a,(0FFFFh)
        cpl
        ld (REC+33),a
        ld hl,REC+34
        call ports
        ld hl,0
        ld de,REC+38
        ld bc,3
        ldir
        ld hl,5
        ld bc,3
        ldir
        ld hl,80h
        ld bc,4
        ldir
        ld hl,80h
        ld de,REC+400
        ld bc,96
        ldir
        ld a,(0F340h)
        ld (de),a
        ld hl,(0FC4Ah)          ; HIMEM (MSX2 TH appendix 4)
        ld (REC+48),hl
        ; which published page-0 entries are filled in (not what they hold)
        ld ix,entries
        ld b,6
        ld c,0
e1:     ld h,0
        ld l,(ix+0)
        inc ix
        ld a,(hl)
        or a
        jr z,e2
        scf
e2:     rl c
        djnz e1
        ld a,c
        ld (REC+50),a
        ld a,(0FB20h)           ; HOKVLD
        ld (REC+51),a
        ld a,(tail)
        cp 5Ah
        jr nz,e3
        ld a,1
        ld (REC+52),a
e3:     ld a,1
        ld (REC+4),a
        ; the mapper support routines; EXTBIO wants the stack in page 3: the one we were given
        ld sp,(REC+20)
        ld de,0401h
        xor a
        call 0FFCAh
        ld (REC+56),a
        ld (REC+57),hl
        or a
        jr z,nomap
        ld de,REC+60
        ld bc,8
        ldir
        ld de,0402h
        xor a
        call 0FFCAh
        ld (REC+68),a
        ld (REC+69),bc          ; C, B
        ld (REC+71),hl
        ld ix,REC+74
        ld de,1Bh
        add hl,de               ; GET_P0; GET_P1.. every 6 bytes
        ld b,4
g1:     push bc
        push hl
        call jphl
        ld (ix+0),a
        inc ix
        pop hl
        ld de,6
        add hl,de
        pop bc
        djnz g1
nomap:  ld sp,STK
        ld a,2
        ld (REC+4),a
next:   ld sp,STK               ; also where the harness resumes after a call that did not return
        ld a,(testi)
        cp ntests
        jr z,done
        ld l,a
        inc a
        ld (testi),a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        push hl
        add hl,hl
        add hl,de               ; * 5
        pop de
        ld bc,tests
        add hl,bc               ; the test's row: how, fn, DE, (spare)
        push hl
        ld a,(testi)
        dec a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl               ; * 4
        ld d,h
        ld e,l
        add hl,hl               ; * 8
        add hl,de               ; * 12
        ld de,REC+80
        add hl,de
        ld (slot),hl
        ld (hl),2
        pop ix
        inc hl
        ld a,(ix+1)
        ld (hl),a
        ld c,a
        ld e,(ix+2)
        ld d,(ix+3)
        ld a,(ix+0)
        ld b,80h                ; FENV's buffer size; no input of the others
        ld hl,buf
        or a
        jr nz,via5
        call 0F37Dh
        jr back
via5:   call 5
back:   ld (r_hl),hl
        push af
        pop hl
        ld (r_af),hl
        ld hl,(slot)
        ld (hl),0
        inc hl
        inc hl
        ld a,(r_af)
        ld (hl),a
        inc hl
        ld a,(r_af+1)
        ld (hl),a
        inc hl
        ld (hl),c
        inc hl
        ld (hl),b
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld a,(r_hl)
        ld (hl),a
        inc hl
        ld a,(r_hl+1)
        ld (hl),a
        jp next
done:   ld hl,REC+240
        call ports
        in a,(0A8h)
        ld (REC+244),a
        ld hl,buf
        ld de,REC+256
        ld bc,128
        ldir
        ld a,1
        ld (REC+5),a
fin:    jr fin

ports:  ld c,0FCh
        ld b,4
p1:     in a,(c)
        ld (hl),a
        inc hl
        inc c
        djnz p1
        ret
jphl:   jp (hl)

magic:  db "D2IN"
entries: db 0Ch,14h,1Ch,24h,30h,38h
testi:  db 0
slot:   dw 0
r_hl:   dw 0
r_af:   dw 0
; how (0 $F37D, 1 $0005), function, DE, spare
tests:  db 0,6Fh,0,0,0          ; DOSVER: BC the kernel's, DE MSXDOS2.SYS's
        db 0,19h,0,0,0          ; CURDRV
        db 0,0Ch,0,0,0          ; CPMVER
        db 0,18h,0,0,0          ; LOGIN
        db 0,57h,0,0,0          ; GETDTA: DE
        db 0,6Dh,1,0,0          ; FENV: the first environment item's name, to buf
        db 0,6Dh,2,0,0          ; the second (over the first)
        db 0,70h,0,0,0          ; REDIR state
        db 0,68h,0FFh,0,0       ; RAMD
        db 1,6Fh,0,0,0          ; the same through $0005, last
        db 1,19h,0,0,0
ntests  equ ($-tests)/5
buf:    ds 128
        ds 4600                 ; larger than the original files (4480, 4870 bytes): is a longer file loaded whole?
tail:   db 5Ah
