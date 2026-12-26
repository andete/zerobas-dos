; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: DIR (docs/command2/directories.md). Included by shell.asm.

c_dir:  ld a,O_H+O_P+O_W
        call getspecs
        call noarg1
        ld a,(nspec)
        or a
        jr nz,di1
        ld hl,0                 ; none: one that is empty
        ld (SPECS),hl
        ld a,0FFh
        ld (SPECS+2),a
di1:    xor a
        ld h,a
        ld l,a
        ld (dcnt),hl
        ld (dsum),hl
        ld (dsum+2),hl
        ld (dhead),a
        ld (dcol),a
        call dform
        call scrsiz
        ld a,e
        or a
        jr nz,di2
        ld a,80
di2:    ld (dcols),a
        add a,4                 ; /W: how many in a line
        ld b,-1
di3:    inc b
        sub 16
        jr nc,di3
        ld a,b
        or a
        jr nz,di4
        inc a
di4:    ld (dwide),a
        ld hl,SPECS
di5:    ld a,(hl)
        cp 0FFh
        jr z,dtotal
        ld (sopt),a
        inc hl
        ld (spec),hl
        call strend
        push hl
        call dfirst
        push af
        cp E_NOFIL
        jr z,di6
        or a
        jp nz,err
di6:    ld a,(dhead)
        or a
        call z,dirhead
        pop af
di7:    or a
        jr nz,di8
        call dentry
        ld ix,FIB
        dos 41h
        jr di7
di8:    cp E_NOFIL
        jp nz,err
        pop hl
        jr di5

dtotal: ld a,(dcol)
        or a
        call nz,crlf
        ld a,' '
        call putc
        ld hl,(dsum)
        ld de,(dsum+2)
        call prsize
        jr dt2
; DEHL bytes: under 1024 as they are, else in K
prsize: ld a,h
        and 0FCh
        or d
        or e
        ld b,0
        jr nz,dt1
        push hl
        call prnum
        pop hl
        call prt
        db " byte",0
        dec hl
        ld a,h
        or l
        ret z
        ld a,'s'
        jp putc
dt1:    ld b,10                 ; from 1024 on in K
dt1a:   srl d
        rr e
        rr h
        rr l
        djnz dt1a
        call prnum
        ld a,'K'
        jp putc
dt2:    call prt
        db " in ",0
        ld hl,(dcnt)
        push hl
        call prnum16
        call prt
        db " file",0
        pop hl
        dec hl
        ld a,h
        or l
        jr z,dt3
        call prt
        db "s",9,0
        jr dt4
dt3:    call prt
        db "   ",0
dt4:    ld a,(ddrv)
        ld e,a
        push iy
        dos 1Bh                 ; HL free clusters of A sectors; it gives something in IY too
        pop iy
        ld b,a
        ex de,hl
        ld hl,0
        ld a,l                  ; A:HL
dt5:    add hl,de
        adc a,0
        djnz dt5
        add hl,hl               ; sectors: in bytes
        adc a,a
        ld d,a
        ld e,h
        ld h,l
        ld l,0
        call prsize
        call prt
        db " free",13,10,0
        ret

; the first entry of (spec): a directory by its name is gone into; a name without extension has all of them, one that
; starts with a dot any name. FIB, A the error
dfirst: ld hl,(spec)
        call parsew
        ld a,(dhead)
        or a
        jr nz,df10
        ld a,(sdrv)             ; the heading's drive; its disk is looked at first
        ld (ddrv),a
        ld hl,PBUF
        add a,'A'-1
        ld (hl),a
        inc hl
        ld (hl),':'
        inc hl
        ld (hl),0
        ld de,PBUF
        ld b,8
        ld ix,FIB2
        dos 40h
        ld (dvol),a
        or a
        jr z,df10
        cp E_NOFIL
        jp nz,err
df10:   ld a,(sflag)
        and 58h
        jr z,df20
        ld de,(spec)
        call search
        jr nz,df11
        ld a,(sflag)
        and 20h
        jr nz,df12
        ld a,(FIB+14)
        bit 4,a
        jp nz,descend
        jr df12
df11:   cp E_NOFIL
        ret nz
df12:   ld hl,(slast)           ; the last item: has it a dot?
        ld a,(hl)
        cp '.'
        jr z,df14
df13:   ld a,(hl)
        inc hl
        or a
        jr z,df14
        cp '.'
        jr nz,df13
df20:   ld de,(spec)            ; as it is
        jp search
df14:   push af                 ; Z and A = 0: no extension; A = '.': no name
        ld hl,(spec)
        ld de,PBUF
df15:   ld bc,(slast)
        or a
        sbc hl,bc
        add hl,bc
        jr z,df16
        ldi
        jr df15
df16:   pop af
        push af
        or a
        jr z,df17
        ld a,'*'
        ld (de),a
        inc de
df17:   call strcpy
        pop af
        or a
        jr nz,df18
        ld hl,t_any
        call strcpy
df18:   ld de,PBUF
        jp search
t_any:  db ".*",0

; the heading: the disk's name, and the directory of the first spec
dirhead: ld a,1
        ld (dhead),a
        ld de,FPATH+3           ; at once: the kernel keeps it for the search before only
        dos 5Eh
        ld de,FPATH+3           ; without its last item, and the \ in front of that
        or a
        sbc hl,de
        add hl,de
        jr z,dh1
        dec hl
dh1:    ld (hl),0
        ld a,(ddrv)
        ld hl,FPATH
        add a,'A'-1
        ld (hl),a
        inc hl
        ld (hl),':'
        inc hl
        ld (hl),5Ch
        ld a,(ddrv)
        add a,'A'-1
        ld (PBUF),a
        ld hl,':'               ; (and a 0)
        ld (PBUF+1),hl
        ld a,(dvol)
        ld hl,FIB2+1
        call prvol1
        call prt
        db " Directory of ",0
        ld hl,FPATH
        call ec1
        jp crlf

; a row, if it is to be shown
dentry: ld a,(FIB+14)
        bit 7,a
        ret nz
        bit 1,a
        jr z,dn1
        ld a,(sopt)
        ld c,a
        ld a,(gopt)
        or c
        and O_H
        ret z
dn1:    ld a,(gopt)
        and O_W
        ld b,a
        ld a,(FIB+14)
        and 10h
        jr z,dn2
        ld a,b                  ; /W: no directories
        or a
        ret nz
dn2:    ld hl,(dcnt)
        inc hl
        ld (dcnt),hl
        ld hl,(FIB+21)
        ld de,(dsum)
        add hl,de
        ld (dsum),hl
        ld hl,(FIB+23)
        ld de,(dsum+2)
        adc hl,de
        ld (dsum+2),hl
        ld a,b
        or a
        jp nz,dwrow
        ld de,FIB+1             ; NAME     EXT
        ld hl,NAME11
        dos 5Ch
        call prname
        ld a,' '
        call putc
        call prext
        ld a,(dcols)
        cp 14
        jp c,crlf
        ld a,(FIB+14)
        rra
        ld b,' '
        ld c,'h'
        jr nc,dn3
        ld b,'h'
        ld c,'r'
dn3:    rra
        jr c,dn4
        ld b,' '
        ld a,c
        cp 'r'
        jr z,dn4
        ld c,' '
dn4:    ld a,b
        call putc
        ld a,c
        call putc
        ld a,(dcols)
        cp 23
        jp c,crlf
        ld a,(FIB+14)
        and 10h
        jr z,dn5
        call prt
        db "  <dir> ",0
        jr dn6
dn5:    ld hl,(FIB+21)
        ld de,(FIB+23)
        ld b,8
        call prnum
dn6:    ld a,(dcols)
        cp 32
        jp c,crlf
        ld de,(FIB+17)          ; no date: none shown
        ld a,d
        or e
        jp z,crlf
        ld a,' '
        call putc
        ld a,e
        and 31
        ld c,a                  ; the day
        ld a,d
        srl a
        ld l,a                  ; the year, from 1980
        rr e
        srl e
        srl e
        srl e
        srl e
        ld d,e                  ; the month
        ld e,c
        ld h,0
        ld bc,1980
        add hl,bc
        xor a
        call prdate
        ld a,(dcols)
        cp 39
        jp c,crlf
        ld a,' '
        call putc
        ld hl,(FIB+15)
        ld a,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        ld l,h                  ; minutes, with the hour's bits above
        srl a
        srl a
        srl a
        ld h,a
        ld a,l
        and 63
        ld l,a
        xor a
        call prtime
        jp crlf

dwrow:  ld de,FIB+1
        ld hl,NAME11
        dos 5Ch
        call prname
        ld a,(NAME11+8)
        cp ' '
        jr z,dw1
        ld a,'.'
dw1:    call putc
        call prext
        ld hl,dcol
        inc (hl)
        ld a,(dwide)
        cp (hl)
        jr z,dw2
        ld b,4
        jp blanks
dw2:    ld (hl),0
        jp crlf

prname: ld hl,NAME11
        ld b,8
        jr pn11
prext:  ld hl,NAME11+8
        ld b,3
pn11:   ld a,(hl)
        inc hl
        call putc
        djnz pn11
        ret
