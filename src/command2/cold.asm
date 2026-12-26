; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: its start and its end (docs/interface/dos2.md, D; docs/command2/environment.md). Included by shell.asm.

cold:   ld a,(LOADFL)
        ld (loaded),a
        ld sp,VARSTK
        ; the environment as we find it, saved: name, 0, value, 0, ..., 0; it comes back when we end
        ld hl,SAVEAT
        ld de,1
co1:    push de
        push hl
        ld b,255
        dos 6Dh
        pop hl
        ld a,(hl)
        or a
        jr z,co2
        ld d,h
        ld e,l
        call strend             ; HL behind the name's 0
        push hl
        ex de,hl
        ld b,255
        dos 6Bh
        pop hl
        call strend
        pop de
        inc de
        jr co1
co2:    pop de
        inc hl                  ; HL = its end
        ld de,SAVEAT
        or a
        sbc hl,de
        ld b,h                  ; BC = its length; whole pages for it, one at least
        ld c,l
        dec hl
        ld a,h
        add a,RSIZE/256+1
        ld d,a
        ld hl,(6)
        ld a,l
        sub 6
        ld l,a                  ; HL = MSXDOS2.SYS's six bytes, or the outer shell's
        push hl
        ld a,h
        sub d
        ld h,a                  ; HL = our resident part
        cp 80h                  ; the BIOS and the mapper need the stack above page 1. (Room for our copy and SAVEAT:
        jr nc,co3               ; CBUF+STKGAP+TRLEN is below that)
        ld b,E_NORAM            ; too many shells inside each other
        dos 62h
co3:    pop de                  ; from here on the stack is in page 3: BIOS and mapper calls follow
        ld sp,hl
        push de
        ld de,9
        push hl
        add hl,de
        push hl
        pop iy
        pop hl
        ; the resident part to its place, the saved environment above it
        push hl
        push bc
        ex de,hl
        ld hl,resimg
        ld bc,RSIZE
        ldir                    ; DE = right above it
        pop bc
        ld hl,SAVEAT
        ldir
        pop de                  ; DE = its start: the bytes of the table, moved by whole pages from $D600
        ld a,d
        sub 0D6h
        ld c,a
        push de
        ld hl,restab
co4:    ld a,(hl)               ; how far to the next one; 0 ends it
        inc hl
        or a
        jr z,co5
        add a,e
        ld e,a
        jr nc,co4a
        inc d
co4a:   ld a,(de)
        add a,c
        ld (de),a
        jr co4
co5:    pop de
        ld a,d
        pop hl
        ld bc,6
        ldir                    ; the six bytes in front of the entry
        ld (iy+S_PAGE),a
        ld hl,(6)
        ld (iy-2),l
        ld (iy-1),h
        ld hl,(1)
        ld (iy+S_BIOS),l
        ld (iy+S_BIOS+1),h
        inc hl
        ld a,(hl)
        ld (iy+S_VEC),a
        inc hl
        ld a,(hl)
        ld (iy+S_VEC+1),a
        ld de,0401h             ; the mapper: its slot, its routines, the segments of the TPA
        xor a
        push iy
        call EXTBIO
        pop iy
        ld (iy+S_SLOT),a
        ld de,0402h
        push iy
        call EXTBIO
        pop iy
        ld de,18h               ; PUT_P0
        add hl,de
        ld (iy+S_PUT),l
        ld (iy+S_PUT+1),h
        ld e,3                  ; GET_P0, P1, P2
        add hl,de
        call jphl
        ld (iy+S_SEG),a
        ld e,6
        add hl,de
        call jphl
        ld (iy+S_SEG+1),a
        add hl,de
        call jphl
        ld (iy+S_SEG+2),a
        ld (iy+S_CHK),TRLEN/128
        push iy
        pop hl
        ld de,0-9-STKGAP-TRLEN
        add hl,de
        ld (iy+S_COPY),l
        ld (iy+S_COPY+1),h
        call mkcopy
        ld hl,co6
        push hl
        push iy
        pop hl
        ld de,S_CSUM
        add hl,de
        push hl
        ld hl,TR
        ret
co6:    ld (iy+S_SUM),l
        ld (iy+S_SUM+1),h
        call ready
        ; the environment's items that are not there yet
        ld a,(loaded)
        or a
        jr z,co8
        ld hl,n_prog            ; loaded: SHELL is the file we came from
        call getenv
        jr nz,co7
        call curdrv
        ld de,ENVV
        ld (de),a
        inc de
        ld hl,v_shell
        call strcpy
co7:    ld a,(ENVV)
        ld (iy+S_DRV),a
        ld hl,n_shell
        ld de,ENVV
        call setenv
        jr co10
co8:    ld hl,n_shell           ; run again in memory: SHELL only if it is still there
        call getenv
        jr nz,co9
        call curdrv
co9:    ld (iy+S_DRV),a
co10:   ld hl,dflts
co11:   ld a,(hl)
        or a
        jr z,co14
        push hl
        call getenv
        pop hl
        ld d,h
        ld e,l
        push af
        call strend             ; HL the value
        pop af
        jr nz,co13
        push hl
        push de
        ld de,ENVV
        ld a,(hl)
        cp ':'                  ; a path: on our drive
        jr nz,co12
        ld a,(iy+S_DRV)
        ld (de),a
        inc de
co12:   call strcpy
        pop hl
        push hl
        ld a,(ENVV)
        cp '#'                  ; the date's form: the country's
        call z,country
        pop hl
        ld de,ENVV
        call setenv
        pop hl
co13:   call strend
        jr co11
co14:   call delprog
        ; the command we were given, if any: it runs, and the shell ends
        ld hl,TAIL
        ld a,(hl)
        ld (hl),0
        or a
        jp z,prompt
        ld (iy+S_ONCE),1
        inc hl
        ld c,a
        ld b,0
        ld de,LBUF+2
        ldir
        xor a
        ld (de),a
        jp typed

; the date's form of the machine's country, the main ROM's $002B bits 4-6
country: call cform
        ld de,ENVV
        jp strcpy
cform:  ld a,(EXPTBL)          ; HL that form
        ld hl,002Bh
        call RDSLT
        ei
        and 70h
        ld hl,t_ymd
        ret z
        ld hl,t_mdy
        cp 10h
        ret z
        ld hl,t_dmy
        ret

; HL behind the 0 of the string at HL
strend: ld a,(hl)
        inc hl
        or a
        jr nz,strend
        ret
; the string at HL to DE, with its 0; HL behind it, DE at it
strcpy: ld a,(hl)
        ld (de),a
        inc hl
        or a
        ret z
        inc de
        jr strcpy
jphl:   jp (hl)
curdrv: dos 19h                 ; A = the current drive's letter
        add a,'A'
        ret

; the defaults, in the order they are made: ':' the drive we came from in front; '#' the country's
n_prog: db "PROGRAM",0
n_parm: db "PARAMETERS",0
n_shell: db "SHELL",0
v_shell: db ':\COMMAND2.COM',0
dflts:
n_help: db "HELP",0,':\HELP',0
        db "KHELP",0,':\KHELP',0
n_temp: db "TEMP",0,':\',0
n_date: db "DATE",0,"#",0
n_time: db "TIME",0,"12",0
n_path: db "PATH",0,";",0
n_prmt: db "PROMPT",0,"OFF",0
n_echo: db "ECHO",0
t_off:  db "OFF",0
n_uppr: db "UPPER",0,"OFF",0
n_red:  db "REDIR",0
t_on:   db "ON",0,0
t_ymd:  db "yy-mm-dd",0
t_mdy:  db "mm-dd-yy",0
t_dmy:  db "dd-mm-yy",0

; ---- the end: B the code ----
; $8C (the command we were given has run) leaves the environment as it is; every other end puts the saved one back
shend:  ld sp,VARSTK
        push bc
        ld a,b
        cp E_OKCMD
        jr z,se5
se1:    ld de,1                 ; every item off
        ld hl,PBUF
        ld b,255
        dos 6Dh
        ld hl,PBUF
        ld a,(hl)
        or a
        jr z,se2
        call delenv
        jr se1
se2:    ld a,(iy+S_PAGE)        ; the saved ones, the last first: a new item goes in front
        add a,RSIZE/256
        ld h,a
        ld l,0
        ld c,l
se3:    ld a,(hl)               ; C = how many
        or a
        jr z,se4
        call strend
        call strend
        inc c
        jr se3
se4:    ld a,c
        or a
        jr z,se5
        dec c
        push bc
        ld a,(iy+S_PAGE)
        add a,RSIZE/256
        ld h,a
        ld l,0
se4a:   ld a,c
        or a
        jr z,se4b
        call strend
        call strend
        dec c
        jr se4a
se4b:   ld d,h
        ld e,l
        call strend
        ex de,hl
        dos 6Ch
        pop bc
        jr se4
se5:    ld de,0                 ; (after $8C and $8E MSXDOS2.SYS enters us again at $0100, without loading)
        dos 63h
        pop bc
        dos 62h
