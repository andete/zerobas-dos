; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2shell -- D-DOS2SYS, contract D: what MSXDOS2.SYS gives the command interpreter it starts.
;
; On a COPY of a DOS 2 disk as COMMAND2.COM (dos2shell_probe.py), under the MSXDOS2.SYS being asked. It records what it
; finds at its entry and leaves the way HOW says; MSXDOS2.SYS should start a shell again, so it records again, at most
; NREC times. Only published calls ($0005). Records at $8000, 1024 bytes each, the count at $BFFE (page 2, the TPA;
; a signature before it says that a first start has cleared it).
;   +0 AF BC DE HL IX IY SP, +14 the word at SP, +16 $0000-$0007, +24 $005C-$00FF (164 bytes), +188 DMA (57h),
;   +190 the drive (19h), +191 the cell $F340, +192.. the environment: name 0 value 0 ... 0, +768 function 5Eh's
; string, +832 its error, +833 the lowest free handle, +834 the parent's process number,
; +835 what 65h gave first of all, +836 for the pages 14h-CFh how many bytes were not zero (at most 255; only a count, never
; the bytes). At $9800, at the first start: a copy of $F100-$FFFE, the machine's variables;
; at $A700 $0000-$005B, at $A760 the counts for the pages D0h-DAh,
; at $A780 the byte $0037 after two calls; +818 1 when this copy in memory has run before (not loaded
; again), +819 the byte $0037 at the entry, +820 HL and DE after 5Eh, less where its string went.

REC     equ 8000h
CNT     equ 0BFFEh
NREC    equ 6

        org 0100h
        jp start
how:    db 0                    ; patched by the probe: 0 RET, 1 JP 0, 2 62h with code 40, 3 00h, 4 wait for a key by
                                ; 08h (Ctrl-C there), then RET, 5 set SHELL first, then JP 0,
                                ; 6 choose drive B, JP 0; 7 rename COMMAND2.COM, then JP 0, or 62h with code 8Ch if CODE is that; 8 a file search, then RET (the
                                ; probe takes the disk out: a disk error); 9 leave a handle open, 62h with CODE
code:   db 40                   ; 62h's code
shval:  db "A:\\OTHER.COM",0
        ds 16
msg:    db "shell "
mnum:   db "0",13,10,"$"
start:  push af
        ld a,(37h)
        ld (s_37),a
        pop af
        ld (s_hl),hl
        ld (s_sp),sp
        ld (s_ix),ix
        ld (s_iy),iy
        ld (s_de),de
        ld (s_bc),bc
        push af
        pop hl
        ld (s_af),hl
        ld hl,(CNT-2)
        ld de,5AA5h
        or a
        sbc hl,de
        jr z,known
        ld (CNT-2),de
        ld hl,0
        ld (CNT),hl
known:  ld hl,(CNT)
        ld a,l
        cp NREC
done:   jr nc,done
        inc a
        ld l,a
        ld (CNT),hl
        add a,'0'
        ld (mnum),a
        ld a,l
        dec a
        add a,a
        add a,a
        add a,REC/256
        ld d,a
        ld e,0
        push de
        pop ix                  ; this record
        push de
        call survey
        pop de
        ld hl,s_af
        ld bc,14
        ldir
        ld hl,(s_sp)
        ldi
        ldi
        ld hl,0
        ld bc,8
        ldir
        ld hl,5Ch
        ld bc,164
        ldir
        push de
        push ix
        ld c,65h                ; the error of the call before we were started
        call 5
        ld a,b
        ld (perr),a
        pop ix
        push ix                 ; first of all calls: the whole path (5Eh) of what was opened last
        pop hl
        ld de,768
        add hl,de
        ex de,hl
        ld (wp),de
        ld c,5Eh
        call 5
        push de
        ld (err5e),a
        ld de,(wp)
        or a
        sbc hl,de
        ld b,h
        ld c,l
        pop hl
        or a
        sbc hl,de               ; DE - the string's place
        push hl
        ld hl,51
        add hl,de
        dec hl
        ld a,(again)
        ld (hl),a
        ld a,1
        ld (again),a
        inc hl
        ld a,(s_37)
        ld (hl),a
        inc hl
        ld a,(37h)              ; and now, after two calls
        ld (s_37+1),a
        ld a,55h                ; so that the next record shows who sets it
        ld (37h),a
        ld (hl),c
        inc hl
        ld (hl),b
        inc hl
        pop bc
        ld (hl),c
        inc hl
        ld (hl),b
        ld hl,64
        add hl,de
        ld a,(err5e)
        ld (hl),a               ; its error, then the lowest free handle (45h of a duplicate) and the parent's process
        inc hl
        push hl
        ld bc,0147h             ; duplicate handle 1: the new one is the lowest free
        call 5
        pop hl
        ld (hl),b
        inc hl
        push hl
        ld c,45h
        call 5
        ld c,60h
        call 5
        pop hl
        ld (hl),b
        inc hl
        ld a,(perr)
        ld (hl),a
        ld a,(s_37+1)
        ld (0A780h),a
        ld c,61h
        call 5
        ld c,57h
        call 5
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        push hl
        ld c,19h
        call 5
        pop hl
        ld (hl),a
        inc hl
        ld a,(0F340h)
        ld (hl),a
        inc hl
        ; the environment
        ld de,1
env:    push de
        push hl
        ld c,6Dh
        ld b,0FFh
        call 5
        pop hl
        ld a,(hl)
        or a
        jr z,envx
        push hl
        xor a
e1:     cp (hl)
        inc hl
        jr nz,e1
        ex de,hl                ; DE: the value's place
        pop hl
        push de
        ld c,6Bh
        ld b,0FFh
        call 5
        pop hl
        xor a
e2:     cp (hl)
        inc hl
        jr nz,e2
        pop de
        inc de
        jr env
envx:   pop de
        ld de,msg
        ld c,9
        call 5
        ld a,(how)
        or a
        jr z,h0
        dec a
        jp z,0
        dec a
        jr z,h2
        dec a
        jr z,h3
        dec a
        jr z,h4
        dec a
        jr z,h5
        dec a
        jr z,h6
        dec a
        jr z,h7
        dec a
        jr nz,h9
        ld c,8                  ; a key first: the disk is out by then
        call 5
        ld de,allf
        ld ix,0B000h
        ld bc,40h
        call 5
        jr h0
h9:     ld bc,0147h             ; a second handle for the console, left open
        call 5
        jr h2
h6:     ld e,1
        ld c,0Eh
        call 5
        jp 0
h7:     ld de,cname
        ld hl,nname
        ld c,4Eh
        call 5
        ld a,(code)
        cp 8Ch                  ; with code 8Ch: end so
        jr z,h2
        jp 0
h5:     ld hl,shnam
        ld de,shval
        ld c,6Ch
        call 5
        jp 0
h0:     ld sp,(s_sp)
        ret
h2:     ld bc,(code-1)
        ld c,62h
        call 5
h3:     ld c,0
        call 5
h4:     ld c,8
        call 5
        jr h0
survey: ld hl,836
        add hl,de
        ex de,hl
        ld hl,1400h
sv1:    ld bc,0                 ; B: 256 bytes, C: how many are not zero
sv2:    ld a,(hl)
        or a
        jr z,sv3
        inc c
        jr nz,sv3
        dec c
sv3:    inc hl
        djnz sv2
        ld a,c
        ld (de),a
        inc de
        ld a,h
        cp 0D0h
        jr nz,sv1
        ld a,(CNT)
        dec a
        ret nz
        ld hl,0F100h
        ld de,9800h
        ld bc,0EFFh
        ldir
        ld hl,0
        ld de,0A700h
        ld bc,5Ch
        ldir
        ld de,0A760h
        ld hl,0D000h
sv4:    ld bc,0
sv5:    ld a,(hl)
        or a
        jr z,sv6
        inc c
        jr nz,sv6
        dec c
sv6:    inc hl
        djnz sv5
        ld a,c
        ld (de),a
        inc de
        ld a,h
        cp 0DBh
        jr nz,sv4
        ret
wp:     dw 0
perr:   db 0
err5e:  db 0
again:  db 0
s_37:   db 0,0
shnam:  db "SHELL",0
allf:   db "A:\*.*",0
cname:  db "\COMMAND2.COM",0
nname:  db "GONE.COM",0
s_af:   dw 0
s_bc:   dw 0
s_de:   dw 0
s_hl:   dw 0
s_ix:   dw 0
s_iy:   dw 0
s_sp:   dw 0
