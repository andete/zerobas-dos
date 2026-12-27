; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; XDIR [filespec] [/H]: the files of a directory and of all directories in it (docs/command2/utilities.md)

        include "../inc/tools2.inc"
SMALL   equ 0
        org 100h
        call tail
        ld (argp),hl
        call getspec
        call options
        call prt
        db "Volume in drive ",0
        ld hl,(argp)            ; its drive
        ld b,0
        ex de,hl
        dos 5Bh
        ld a,c
        ld (drv),a
        ld l,a                  ; is it there?
        ld de,PBUF
        dos 31h
        or a
        jp nz,argerr
        ld a,(drv)
        add a,'A'-1
        call putc
        ld (PBUF),a
        ld hl,':'
        ld (PBUF+1),hl
        ld de,PBUF              ; the disk's name
        ld ix,FFIB
        ld b,8
        dos 40h
        or a
        jr nz,x1
        call prt
        db ": is ",0
        ld hl,FFIB+1
        call puts
        call crlf
        jr x2
x1:     cp E_NOFIL
        jp nz,err
        call prt
        db ": has no name",13,10,0
x2:     call split
        call basepath
        jp nz,argerr
        call prt
        db "X-Directory of ",0
        ld a,(drv)
        add a,'A'-1
        call putc
        call prt
        db ":",5Ch,0
        ld hl,FPATH
        call puts
        call crlf
        call crlf
        ld a,1
        ld (deep),a
        call walk
        ld hl,(sum)
        ld de,(sum+2)
        call prsize
        call prt
        db " in ",0
        ld hl,(count)
        push hl
        call prnum0
        pop hl
        call prt
        db " file",0
        push hl
        call plural
        pop hl
        dec hl
        ld a,h
        or l
        ld a,' '
        call z,putc
        call prt
        db "   ",0
        ld a,(drv)
        ld e,a
        dos 1Bh                 ; HL free clusters of A sectors
        ld c,a
        ld b,0                  ; times A half K, as K
        ld de,0
        ld a,c
        ld b,h
        ld c,l
        ld hl,0
x3:     add hl,bc
        jr nc,x4
        inc de
x4:     dec a
        jr nz,x3
        srl d
        rr e
        rr h
        rr l
        ld b,0
        call prnum
        call prt
        db "K free",13,10,0
        xor a
        jp err

prnum0: ld b,0
        jp prnum16
; DE:HL bytes: under 1024 as they are, else in K
prsize: ld a,h
        and 0FCh
        or d
        or e
        ld b,0
        jr nz,ps1
        push hl
        call prnum
        pop hl
        call prt
        db " byte",0
        jp plural
ps1:    ld b,10
ps2:    srl d
        rr e
        rr h
        rr l
        djnz ps2
        call prnum
        ld a,'K'
        jp putc

options: call skpsep
        ret z
        cp '/'
        ld a,E_IPARM
        jp nz,argerr
        inc hl
        ld a,(hl)
        inc hl
        call upper
        cp 'H'
        ld a,E_IOPT
        jp nz,argerr
        ld (hidden),a
        jr options

onfile: ld a,(FFIB+14)
        rla
        ret c
        call indent
        ld hl,FFIB+1
        call puts
        ld de,FFIB+1
        or a
        sbc hl,de
        ld a,14
        sub l
        ld b,a
        call blanks
        ld a,(FFIB+14)
        rra
        ld b,' '
        jr nc,of2
        rra
        ld c,'r'
        jr nc,of1
        ld b,'h'
        jr of1
of2:    rra
        ld c,' '
        jr nc,of1
        ld c,'h'
of1:    ld a,b
        call putc
        ld a,c
        call putc
        ld hl,(count)
        inc hl
        ld (count),hl
        ld hl,(FFIB+21)
        ld de,(sum)
        add hl,de
        ld (sum),hl
        ld hl,(FFIB+23)
        ld de,(sum+2)
        adc hl,de
        ld (sum+2),hl
        ld hl,(FFIB+21)
        ld de,(FFIB+23)
        ld b,8
        call prnum
        jp crlf

ondir:  call indent
        ld a,5Ch
        call putc
        ld hl,FPATH
        call puts
        bit 1,(ix+14)
        call nz,odhid
        call crlf
        xor a
        ret
odhid:  call prt
        db "        h",0
        ret
onup:   ret

        include "lib.asm"
        include "spec.asm"
        include "walk.asm"

deep:   db 0
hidden: db 0
level:  db 0
pflag:  db 0
count:  dw 0
sum:    dw 0,0
XEND:
drv     equ XEND
argp    equ drv+1
NBUF    equ argp+2
XBUF    equ NBUF+12
SPEC    equ XBUF+64
BASE    equ SPEC+130
PAT     equ BASE+130
PBUF    equ PAT+130
FPATH   equ PBUF+200
FFIB    equ FPATH+130
FIBS    equ FFIB+64
