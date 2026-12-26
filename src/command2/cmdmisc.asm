; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: the table of our commands, and those of docs/command2/system.md and utilities.md that need no files.
; Included by shell.asm. A command is entered with HL = what is behind its word; it ends with a RET or a jump to err.

cmd     macro n,name,addr
        db n,name
        dw addr
        endm

cmdtab: cmd 3,"DIR",c_dir
        cmd 4,"TYPE",c_type
        cmd 4,"COPY",c_copy
        cmd 6,"CONCAT",c_conc
        cmd 3,"DEL",c_del
        cmd 3,"ERA",c_del
        cmd 5,"ERASE",c_del
        cmd 3,"REN",c_ren
        cmd 6,"RENAME",c_ren
        cmd 4,"MOVE",c_move
        cmd 6,"ATTRIB",c_attr
        cmd 2,"CD",c_cd
        cmd 5,"CHDIR",c_cd
        cmd 2,"MD",c_md
        cmd 5,"MKDIR",c_md
        cmd 2,"RD",c_rd
        cmd 5,"RMDIR",c_rd
        cmd 5,"RNDIR",c_rndir
        cmd 5,"MVDIR",c_mvdir
        cmd 5,"ATDIR",c_atdir
        cmd 3,"VOL",c_vol
        cmd 4,"ECHO",c_echo
        cmd 3,"REM",c_rem
        cmd 5,"PAUSE",c_pause
        cmd 3,"SET",c_set
        cmd 4,"PATH",c_path
        cmd 4,"EXIT",c_exit
        cmd 4,"DATE",c_date
        cmd 4,"TIME",c_time
        cmd 3,"VER",c_ver
        cmd 3,"CLS",c_cls
        cmd 4,"MODE",c_mode
        cmd 6,"VERIFY",c_verify
        cmd 7,"BUFFERS",c_buff
        cmd 6,"ASSIGN",c_assign
        cmd 7,"RAMDISK",c_ramd
        cmd 6,"FORMAT",c_format
        cmd 5,"BASIC",c_basic
        cmd 4,"HELP",c_help
        db 0

c_echo: ld a,(hl)               ; one separator goes, the rest is the text
        call issep
        jr nz,ec1
        inc hl
ec1:    call puts
        jp crlf

c_pause: call skpsep
        ld a,(hl)
        or a
        jp z,anykey
        call ec1
        jp anykey

c_cls:  call noargs
        ld a,12
        jp putc
c_rem:  ret

c_exit: call skpsep
        ld b,0
        ld a,(hl)
        or a
        jp z,shend
        call getnum
        call noargs
        ld b,e
        ld a,d
        or a
        jp z,shend
badpar: ld a,E_IPARM
        jp err

c_ver:  call noargs
        call prt
        db "MSX-DOS kernel version ",0
        dos 6Fh
        push bc
        ld a,b
        add a,'0'
        call putc
        ld a,'.'
        call putc
        pop bc
        ld a,c                  ; BCD
        rrca
        rrca
        rrca
        rrca
        call vr1
        ld a,c
        call vr1
        call crlf
        ld hl,(1)               ; MSXDOS2.SYS's own line: where it is stands behind its BIOS table
        ld de,33h-3
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call puts
        call prt
        db 13,10,"COMMAND2.COM version 2.31",13,10
        db "Copyright 2026 zerobas-dos (BSD)",13,10,0
        ret
vr1:    and 15
        add a,'0'
        jp putc

; MODE n, 1-80 (1-40 on an MSX1): up to 32 SCREEN 1, above it SCREEN 0, by the main ROM
c_mode: call skpsep
        call needarg
        call getnum
        call noargs
        ld a,d
        or a
        jp nz,badpar
        ld a,e
        dec a
        cp 80
        jp nc,badpar
        inc a
        cp 41
        jr c,mo1
        push de
        ld a,(EXPTBL)
        ld hl,002Dh             ; the MSX version
        call RDSLT
        ei
        pop de
        or a
        jp z,badpar
mo1:    ld a,e
        ld ix,INIT32
        cp 33
        jr c,mo2
        ld (LINL40),a
        ld ix,INITXT
        jr mo3
mo2:    ld (LINL32),a
mo3:    push iy
        ld iy,(EXPTBL-1)        ; IYH the main ROM's slot
        call CALSLT
        ei
        pop iy
        ret

; there must be something at HL
needarg: ld a,(hl)
        or a
        ret nz
        ld a,E_NOPAR
        jp err

c_verify: call skpsep
        ld a,(hl)
        or a
        jr z,vf2
        ld a,(hl)               ; ON, OFF
        call upper
        cp 'O'
        jp nz,badpar
        inc hl
        ld a,(hl)
        call upper
        inc hl
        ld e,1
        cp 'N'
        jr z,vf1
        dec e
        cp 'F'
        jp nz,badpar
        ld a,(hl)
        inc hl
        call upper
        cp 'F'
        jp nz,badpar
vf1:    ld a,(hl)               ; the word ends here
        or a
        jr z,vf1a
        call issep
        jp nz,badpar
vf1a:   call noargs
        dos 2Eh
        ret
vf2:    call prt
        db "VERIFY=",0
        dos 58h
        ld hl,t_on
        ld a,b
        or a
        jr nz,vf3
        ld hl,t_off
vf3:    jp ec1

c_buff: call skpsep
        ld a,(hl)
        or a
        jr z,bu1
        call getnum
        call noargs
        ld a,d
        or a
        jp nz,badpar
        ld b,e
        ld a,e
        or a
        ret z
        dos 69h
ckerr:  or a
        ret z
        jp err
bu1:    call prt
        db "BUFFERS=",0
        ld b,0
        dos 69h
        ld l,b
        ld h,0
        call prnum16
        jp crlf

; ASSIGN [d: [d:]]
c_assign: call skpsep
        ld bc,0
        ld d,b
        ld a,(hl)
        or a
        jr z,as2                ; nothing: all as they were
        call getdrv
        ld b,c
        push bc
        call skpsep
        pop bc
        ld a,(hl)
        or a
        jr nz,as1
        push bc
        ld d,0FFh
        dos 6Ah
        pop bc
        or a
        jp nz,err
        ld a,b
        call prdrv
        ld a,'='
        call putc
        ld a,d
        call prdrv
        jp crlf
as1:    push bc
        call getdrv
        call noargs
        ld d,c
        pop bc
as2:    dos 6Ah
        jr ckerr
prdrv:  add a,'A'-1
        call putc
        ld a,':'
        jp putc
; C = the drive "d:" at HL, HL behind it; anything else is no drive
getdrv: ex de,hl
        ld b,0
        dos 5Bh
        ex de,hl
        ld a,b
        cp 4
        ret z
        ld a,E_IDRV
        jp err

; RAMDISK [n[K]] [/D]
c_ramd: call skpsep
        ld a,(hl)
        or a
        jr nz,ra2
        call ramsiz
        ld a,E_NRAMD
        jp z,err
        push hl
        call prt
        db "RAMDISK=",0
        pop hl
        call prnum16
        ld a,'K'
        call putc
        jp crlf
ra2:    xor a
        ld (optd),a
        ld bc,0                 ; B the size in 16K
ra3:    push bc
        call skpsep
        pop bc
        ld a,(hl)
        or a
        jr z,ra6
        cp '/'
        jr nz,ra4
        inc hl
        ld a,(hl)
        inc hl
        call upper
        cp 'D'
        ld a,E_IOPT
        jp nz,err
        ld (optd),a
        jr ra3
ra4:    call getnum             ; (B, C stay)
        ld a,(hl)
        call upper
        cp 'K'
        jr nz,ra5
        inc hl
ra5:    ld a,(hl)
        or a
        jr z,ra5a
        cp '/'
        jr z,ra5a
        call issep
        jp nz,badnum
ra5a:   push hl
        ld hl,-4065
        add hl,de
        jp c,badpar
        ld hl,15
        add hl,de
        ld b,4
ra5b:   srl h
        rr l
        djnz ra5b
        ld b,l
        pop hl
        inc c
        ld a,c
        dec a
        ld a,E_INP
        jp nz,err
        jr ra3
ra6:    push bc
        call ramsiz
        jr z,ra7
        ld a,(optd)
        or a
        jr nz,ra7
        ld hl,t_destr
        call yesno
        pop bc
        ret nz
        push bc
ra7:    ld b,0
        dos 68h
        pop bc
        ld a,b
        or a
        ret z
        dos 68h
        jp ckerr
; HL = the RAM disk's size in K; Z: none
ramsiz: ld b,255
        dos 68h
        ld l,b
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,b
        or a
        ret
t_destr: db "Destroy all data on RAM disk (Y/N)? ",0

; FORMAT [d:]
c_format: call skpsep
        ld a,(hl)
        or a
        jr z,fo1
        ex de,hl
        ld b,0
        dos 5Bh
        ld a,b
        cp 4
        jp nz,badpar
        ex de,hl
        call noargs
        ld b,c
        jr fo5
fo1:    call prt                ; which drives can be formatted
        db "Drive name? ",0
        ld b,1
        ld c,'('
fo2:    push bc
        xor a
        dos 67h
        pop bc
        or a
        jr nz,fo3
        ld a,c
        call putc
        ld a,b
        add a,'A'-1
        call putc
        ld c,','
fo3:    inc b
        ld a,b
        cp 9
        jr nz,fo2
        call prt
        db ") ",0
        call key
        call upper
        sub 'A'-1
        ld b,a
fo5:    push bc
        xor a
        dos 67h
        or a
        jp nz,err
        ld a,h                  ; the disk ROM's choices; its text starts with a new line
        or l
        ld a,1
        jr z,fo8
fo6:    ld a,b
        push bc
        push hl
        call RDSLT
        ei
        pop hl
        pop bc
        or a
        jr z,fo7
        call putc
        inc hl
        jr fo6
fo7:    call prt
        db "? ",0
        call key
        call crlf
        sub '0'
        jp z,badpar
        cp 10
        jp nc,badpar
fo8:    pop bc
        push af
        push bc
        call prt
        db "All data on drive ",0
        ld a,b
        call prdrv
        call prt
        db " will be destroyed",13,10,0
        call anykey
        pop bc
        pop af
        ld hl,CBUF
        push hl
        ex de,hl
        ld hl,(cend)
        or a
        sbc hl,de
        ex de,hl
        pop hl
        ld (iy+S_DIRTY),1
        dos 67h
        jp ckerr
; a key, shown, and a new line
key:    call nokeys
        dos 1
        jp crlf

; BASIC [file]: by the disk ROM, with the FCBs and the tail as for a program
c_basic: call settail
        ld de,0
        dos 63h
        call DROMON
        jp DRBASIC
