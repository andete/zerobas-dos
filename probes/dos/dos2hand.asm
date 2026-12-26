; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2hand -- D-DOS2SYS: a program's own disk-error and abort routines (functions 64h, 63h) and the CP/M BIOS table.
; On the two-drive machine with NO disk in drive B, so that every search there is a disk error.
; HAND: each part in turn. HAND K: the keyboard entries. HAND X: a search on B: without setting any routine: are the ones of the run before gone?
; Records at $9000 up, 20 bytes each, until a tag 0: tag, a number, AF BC DE HL IX IY AF' BC' DE' (words). Tags: 1 the
; error routine was entered, 2 the abort routine, 3 back after a system call, 4 after a BIOS call (number: its place).
RECS    equ 9000h
NEXT    equ 8FFEh
        org 0100h
        ld hl,(NEXT-2)          ; the records of an earlier run stay: a signature says so
        ld de,5AA5h
        or a
        sbc hl,de
        jr z,known
        ld (NEXT-2),de
        ld hl,RECS
        ld (NEXT),hl
        ld de,RECS+1
        ld bc,0FFFh
        ld (hl),0
        ldir
known:  ld a,(80h)
        or a
        jr z,first
        ld a,(82h)
        cp 'X'
        jr nz,keys
        ld a,20h                ; HAND X
        ld (num),a
        call search
        ld c,0
        jp 5
; HAND K: CONST and CONIN five times (the probe types keys, Ctrl-C and Ctrl-S among them), then two letters by CONOUT:
; to the file, or not, in HAND K >F.TXT
keys:   ld b,5
k1:     push bc
        ld a,30h
        ld (num),a
        ld a,4
        ld (v_t),a
k2:     call regs
        ld bc,0041h
        ld a,6
        call vec
        or a
        jr z,k2
        call rec
        call regs
        ld bc,0041h
        ld a,9
        call vec
        ld hl,num
        inc (hl)
        call rec
        pop bc
        djnz k1
        ld a,'z'
        call con
        ld a,'y'
        call con
        ld c,0
        jp 5
vec:    ld hl,(1)               ; the BIOS entry at offset A of the table
        ld l,a
        jp (hl)
first:  ld de,errs
        ld c,64h
        call 5
        ld de,abrts
        ld c,63h
        call 5
        ld hl,plan
        ld (pp),hl
parts:  ld hl,(pp)
        ld a,(hl)
        cp 0FFh
        jr z,ends
        ld (num),a
        inc hl
        ld (ans),hl
nxt:    ld a,(hl)               ; to behind this part's answers
        inc hl
        cp 0EEh
        jr nz,nxt
        ld (pp),hl
        call search
        jr parts
ends:   ld a,10h                ; a write: a file made on B:
        ld (num),a
        ld hl,a_ign
        ld (ans),hl
        ld de,bfile
        ld bc,0044h
        ld a,0
        call sys
        ld a,11h                ; 62h: the abort routine is called and goes back behind the call
        ld (num),a
        ld bc,5562h
        call sys
        ; the BIOS table, by the address at $0001
        ld b,1                  ; WBOOT is left out
bios:   inc b
        push bc
        ld a,b
        ld (num),a
        cp 3
        jr z,bskip              ; CONIN waits for a key, LIST for a printer
        cp 5
        jr z,bskip
        ld l,a
        add a,a
        add a,l
        ld l,a
        ld a,(2)
        ld h,a
        ld (bcall+1),hl
        call regs
        ld bc,0041h
bcall:  call 0
        ld (v_n),a
        call rec
bskip:  pop bc
        ld a,b
        cp 16
        jr nz,bios
        ld a,9                  ; CONOUT with a tab after "A": where does the next letter go?
        call con
        ld a,'x'
        call con
        ld a,13
        call con
        ld a,10
        call con
        ld a,12h                ; the end: the routine changes the codes, COMMAND2.COM prints them
        ld (num),a
        ld a,1
        ld (final),a
        ld bc,6662h
        call 5
con:    ld c,a
        ld hl,(1)
        ld l,0Ch
        jp (hl)

search: ld de,ball
        ld ix,0A000h
        ld bc,0040h
        xor a
sys:    push af
        exx
        ex af,af'
        ld bc,1111h
        ld de,2222h
        ld hl,3333h
        push bc
        pop af
        ex af,af'
        exx
        pop af
        ld iy,4321h
        call 5
        push af
        ld a,3
        ld (v_t),a
        pop af
        jr rec0
regs:   ld de,0
        ld hl,0
        ld ix,1234h
        ld iy,4321h
        ret
; record: every register as it is, but A for the tag
rec:    push af
        ld a,4
        ld (v_t),a
        ld a,(v_n)
        ld (v_n),a
        pop af
rec0:   ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        push af
        pop hl
        ld (r_af),hl
        ld (r_ix),ix
        ld (r_iy),iy
        ex af,af'
        push af
        ex af,af'
        pop hl
        ld (r_af2),hl
        exx
        ld (r_bc2),bc
        ld (r_de2),de
        exx
        ld a,(num)
        ld (r_num),a
        ld a,(v_t)
        ld (r_tag),a
        ld de,(NEXT)
        ld hl,r_tag
        ld bc,20
        ldir
        ld (NEXT),de
        ld hl,(r_af)
        push hl
        pop af
        ld bc,(r_bc)
        ld de,(r_de)
        ld hl,(r_hl)
        ret

errs:   push af
        ld a,1
        ld (v_t),a
        pop af
        ld ix,0                 ; (what they hold here is the kernel's)
        ld iy,0
        ld hl,0
        exx
        ex af,af'
        ld bc,0
        ld de,0
        push bc
        pop af
        ex af,af'
        exx
        call rec0
        ld e,'e'                ; calls from inside: a letter, a string in page 1, the error of before, the version
        ld c,02h
        call 5
        ld hl,str
        ld de,5000h
        ld bc,8
        ldir
        ld de,5000h
        ld c,09h
        call 5
        ld c,6Fh
        call 5
        ld hl,(ans)
        ld a,(hl)
        inc hl
        ld (ans),hl
        ld ix,9999h
        ret

abrts:  push af
        ld a,2
        ld (v_t),a
        pop af
        call rec0
        ld a,(final)
        or a
        jr nz,abf
        pop hl
        ld a,77h
        ret                     ; behind the call that failed
abf:    ld a,21h                ; the last one: other codes
        ld b,22h
        ret

; a part's number, the error routine's answers one after the other (0 the system asks, 1 abort, 2 retry, 3 ignore)
plan:   db 1,3,3,3,3,0EEh
        db 2,2,2,1,0EEh
        db 3,1,0EEh
        db 4,0,1,1,0EEh         ; the probe types A
        db 5,7,1,1,0EEh         ; no such answer; the probe types A
        db 0FFh
a_ign:  db 3,3,3,3,3,3,1,1,1,1
ball:   db "B:\\*.*",0
bfile:  db "B:\\NEW.TXT",0
str:    db "[p1]",13,10,"$",0
num:    db 0
final:  db 0
v_t:    db 0
v_n:    db 0
pp:     dw 0
ans:    dw a_ign
r_tag:  db 0
r_num:  db 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_ix:   dw 0
r_iy:   dw 0
r_af2:  dw 0
r_bc2:  dw 0
r_de2:  dw 0
