; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2call -- D-DOS2SYS, contract C: a table of $0005 calls, each made with its data at LOC, for six LOCs: page 0, page 1,
; twice across $4000, page 2, page 3 (the last in a run of its own: the records would not fit); with LOC in page 1 the stack is in page 1 too. A program under the original COMMAND2.COM,
; run once under each MSXDOS2.SYS (dos2call_probe.py builds the table, `rows`, and compares). Our files only.
;
; A row, 18 bytes: fn, A, B, flags, DE, HL, IX, S1 (a string's address, copied to LOC+0; 0 none), S2 (to LOC+$40), S3 (to
; LOC+$80). flags: bit 0 DE + LOC, 1 HL + LOC, 2 IX + LOC, 3 B = the last handle opened, 4 keep B as the last handle,
; 5 fill LOC+$80..$1BF with $EE first
; A record at $A000 up, 16 bytes: AF BC DE HL IX IY, 1 if the alternate registers came back, $0004, a checksum of LOC..+$1BF

RECS     equ 0A000h
        org 0100h
        ld (sp0),sp
        ld hl,RECS
        ld (respt),hl
        ld hl,locs
nloc:   ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (nextl),hl
        ld a,d
        or e
        jp z,fin
        ld (loc),de
        ld sp,(sp0)
        ld a,d
        cp 48h
        jr nz,n1
        ld sp,7F00h
n1:     ld hl,(loc)             ; what earlier programs left there
        ld d,h
        ld e,l
        inc de
        ld bc,1BFh
        ld (hl),0
        ldir
        ld hl,rows
row:    ld a,(hl)
        cp 0FFh
        jr nz,r1
        ld hl,(nextl)
        jr nloc
r1:     ld de,cur
        ld bc,18
        ldir
        ld (nextr),hl
        ld a,(c_fl)
        bit 5,a
        jr z,r2
        ld hl,(loc)
        ld de,80h
        add hl,de
        ld d,h
        ld e,l
        inc de
        ld bc,13Fh
        ld (hl),0EEh
        ldir
r2:     ld hl,(c_s1)
        ld de,0
        call strin
        ld hl,(c_s2)
        ld de,40h
        call strin
        ld hl,(c_s3)
        ld de,80h
        call strin
        ld a,(c_fl)
        ld c,a
        ld hl,c_de
        call rel
        ld hl,c_hl
        call rel
        ld hl,c_ix
        call rel
        ld a,(c_b)
        rrc c
        jr nc,r3
        ld a,(hndl)
r3:     ld b,a
        ld a,(c_fn)
        ld c,a
        exx
        ld bc,1234h
        ld de,5678h
        ld hl,9ABCh
        exx
        ex af,af'
        ld a,5Ah
        ex af,af'
        ld a,(c_a)
        ld de,(c_de)
        ld hl,(c_hl)
        ld ix,(c_ix)
        ld iy,4321h
thecall: call 5
        ld (s_hl),hl
        ld (s_de),de
        ld (s_bc),bc
        ld (s_ix),ix
        ld (s_iy),iy
        push af
        pop hl
        ld (s_af),hl
        ld a,(c_fl)
        bit 4,a
        jr z,r4
        ld a,b
        ld (hndl),a
r4:     exx                     ; the alternate registers
        push hl
        push de
        push bc
        exx
        ex af,af'
        ld l,0
        cp 5Ah
        jr nz,unst3
        pop bc
        ld a,b
        cp 12h
        jr nz,unst2
        ld a,c
        cp 34h
        jr nz,unst2
        pop de
        ld a,d
        cp 56h
        jr nz,unst1
        pop bc
        ld a,b
        cp 9Ah
        jr nz,unst0
        inc l
        jr unst0
unst3:   pop bc
unst2:   pop bc
unst1:   pop bc
unst0:   ld a,(4)
        ld h,a
        ld (s_alt),hl
        ld a,(c_fl)
        bit 6,a
        jr z,r5
        ld hl,(loc)
        ld de,0C0h
        add hl,de
        ld bc,100h
        xor a
        cpir
clr:    ld a,b
        or c
        jr z,r5
        ld (hl),0
        inc hl
        dec bc
        jr clr
r5:     ld hl,(loc)             ; the checksum
        ld bc,1C0h
        ld de,0
ck:     ld a,e
        rlca
        rl d
        rla
        rrca
        ld e,a
        ld a,(hl)
        inc hl
        add a,e
        ld e,a
        ld a,d
        adc a,0
        ld d,a
        dec bc
        ld a,b
        or c
        jr nz,ck
        ld (s_ck),de
        ld hl,s_af
        ld de,(respt)
        ld bc,16
        ldir
        ld (respt),de
        ld hl,(nextr)
        jp row
fin:    ld sp,(sp0)
        ld a,1
        ld (RECS-1),a
        ld c,9
        ld de,rdy
        call 5
        ret

rel:    rrc c                   ; (HL) += LOC when the next flag is set
        ret nc
        push bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        push hl
        ld hl,(loc)
        add hl,de
        ex de,hl
        pop hl
        ld (hl),d
        dec hl
        ld (hl),e
        pop bc
        ret
strin:  ld a,h                  ; HL a string of ours: a length byte, then its bytes
        or l
        ret z
        push hl
        ld hl,(loc)
        add hl,de
        ex de,hl
        pop hl
        ld c,(hl)
        ld b,0
        inc hl
        ldir
        ret

rdy:    db "CALLS DONE",13,10,"$"
locs:   dw 3000h,4800h,3F20h,3FF8h,9000h,0,0
sp0:    dw 0
respt:    dw 0
nextl:  dw 0
nextr:  dw 0
loc:    dw 0
hndl:   db 0
cur:
c_fn:   db 0
c_a:    db 0
c_b:    db 0
c_fl:   db 0
c_de:   dw 0
c_hl:   dw 0
c_ix:   dw 0
c_s1:   dw 0
c_s2:   dw 0
c_s3:   dw 0
        dw 0
s_af:   dw 0
s_bc:   dw 0
s_de:   dw 0
s_hl:   dw 0
s_ix:   dw 0
s_iy:   dw 0
s_alt:  dw 0
s_ck:   dw 0
rows:                           ; the probe appends the rows, FFh, and the strings
