; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: DEL, REN, MOVE, ATTRIB, their directory forms, MD, CD, VOL, TYPE (docs/command2/files.md,
; directories.md, system.md). Included by shell.asm.

; DEL files. One spec that means everything: asked first
c_del:  ld a,O_H+O_P
        call needspecs
        call noarg1
        ld hl,h_del
        jp foreach
h_del:  ld a,(nspec)
        dec a
        jr nz,de2
        ld hl,sall
        ld a,(hl)
        ld (hl),0               ; once
        or a
        jr z,de2
        ld hl,t_erase
        call yesno
        jp nz,cmdend
de2:    ld de,FIB
        dos 4Dh
        ret
t_erase: db "Erase all files (Y/N)? ",0

; RD directories
c_rd:   ld a,1
        ld (dirs),a
        ld a,O_H+O_P
        call needspecs
        call noarg1
        ld hl,de2
        jp foreach

; REN files name; RNDIR directories name
c_rndir: ld a,1
        ld (dirs),a
c_ren:  ld a,O_H+O_P
        call needspecs
        call getarg
        jp z,gsmiss
        call noargs
        ld hl,h_ren
        jp foreach
h_ren:  ld de,FIB
        ld hl,ARG
        dos 4Eh
        ret

; MOVE files [path]; MVDIR directories [path]
c_mvdir: ld a,1
        ld (dirs),a
c_move: ld a,O_H+O_P
        call needspecs
        call getarg
        call noargs
        ld hl,h_move
        jp foreach
h_move: ld de,FIB
        ld hl,ARG
        dos 4Fh
        ret

; ATTRIB +R|-R|+H|-H ... files; ATDIR +H|-H directories
c_atdir: ld a,1
        ld (dirs),a
c_attr: ld bc,0                 ; B set, C cleared
at1:    push bc
        call skpsep
        pop bc
        ld d,0
        cp '+'
        jr z,at2
        inc d
        cp '-'
        jr nz,at5
at2:    inc hl
        ld a,(hl)
        inc hl
        call upper
        ld e,2
        cp 'H'
        jr z,at3
        cp 'R'
        jr nz,atbad
        ld a,(dirs)
        or a
        jr nz,atbad
        dec e
at3:    ld a,b                  ; each once
        or c
        and e
        jr nz,atbad
        ld a,e
        dec d
        jr z,at4
        or b
        ld b,a
        jr at1
at4:    or c
        ld c,a
        jr at1
atbad:  ld a,E_IATTR
        jp err
at5:    ld a,b
        or c
        jp z,gsmiss
        ld (atset),bc
        ld a,O_H+O_P
        call needspecs
        call noarg1
        ld hl,h_attr
        jp foreach
h_attr: ld bc,(atset)
        ld a,(FIB+14)
        or b
        cpl
        or c
        cpl
        ld l,a
        ld a,1
        ld de,FIB
        dos 50h
        ret

; MD path
c_md:   call getarg
        jp z,gsmiss
        call noargs
        ld de,ARG
        ld hl,zero
        ld b,10h
        ld ix,FIB
        dos 42h
        jp ckerr

; CD [d:][path]
c_cd:   call getarg
        call noargs
        ld hl,ARG
        call parsew
        ld a,(sflag)
        cp 4
        jr z,cd1
        ld a,(ARG)
        or a
        jr z,cd1
        ld de,ARG
        dos 5Ah
        jp ckerr
cd1:    ld a,(sdrv)
        ld b,a
        call curdir
        jp nz,err
        ld hl,PBUF
        jp ec1

; VOL [d:][name]
c_vol:  call skpsep
        push hl
        ex de,hl
        ld b,8
        dos 5Bh
        pop de
        bit 0,b
        jr nz,vo1               ; a name
        ld a,c
        ld hl,2
        add hl,de               ; behind the drive, if there is one
        bit 2,b
        jr nz,vo0
        ex de,hl
vo0:    push af
        call skpsep
        pop bc
        or a
        ld a,b
        jr z,prvol
vo1:    ld b,8
        ld hl,zero
        ld ix,FIB
        dos 42h
        jp ckerr

; " Volume in drive A: ..." for drive A (1 A:)
prvol:  add a,'A'-1
        ld hl,PBUF
        ld (hl),a
        inc hl
        ld (hl),':'
        inc hl
        ld (hl),0
        ld de,PBUF
        ld b,8
        ld ix,FIB
        dos 40h
        ld hl,FIB+1
        cp E_NOFIL
        jr z,prvol1
        or a
        jp nz,err
; A 0: the disk in the drive of PBUF has the name at HL
prvol1: push hl
        push af
        call prt
        db " Volume in drive ",0
        ld hl,PBUF
        call puts
        pop af
        pop hl
        or a
        jr nz,pv3
        call prt
        db " is ",0             ; 11 places
        ld b,11
pv2:    ld a,(hl)
        or a
        jr nz,pv2a
        dec hl
        ld a,' '
pv2a:   inc hl
        call putc
        djnz pv2
        jp crlf
pv3:    call prt
        db " has no name",13,10,0
        ret

; TYPE files
c_type: ld a,O_H+O_P+O_B+O_A
        call needspecs
        call noarg1
        ld hl,h_type
        jp foreach
h_type: call several
        jr z,ty1
        ld hl,FIB+1             ; the name, underlined
        call ec1
        ld hl,FIB+1
ty0:    ld a,(hl)
        inc hl
        or a
        jr z,ty0a
        ld a,'-'
        call putc
        jr ty0
ty0a:   call crlf
ty1:    ld c,O_A
        call isascii
        ld (raw),a
        ld de,FIB
; the file DE to the screen, as it is if (raw); A the error
tyfile: ld a,1
        dos 43h
        or a
        ret nz
ty2:    push bc
        ld de,CBUF
        ld hl,1800h
        dos 48h
        pop bc
        cp E_EOF
        jr z,ty9
        or a
        jr nz,ty8
        ex de,hl                ; DE how many
        ld hl,CBUF
ty3:    ld a,d
        or e
        jr z,ty2
        dec de
        ld a,(raw)
        or a
        ld a,(hl)
        inc hl
        jr nz,ty5
        cp ' '
        jr nc,ty5
        cp 1Ah
        jr z,ty9
        cp 13
        jr z,ty5
        cp 10
        jr z,ty5
        cp 9
        jr z,ty5
        push af
        ld a,'^'
        call putc
        pop af
        add a,40h
ty5:    call putc
        jr ty3
ty8:    push af
        dos 45h
        pop af
        ret
ty9:    dos 45h
        call crlf
        xor a
        ret

; NZ: the names are shown: several specs, or one for several files, or a directory
several: ld a,(nspec)
        dec a
        ld hl,swild
        or (hl)
        ret
