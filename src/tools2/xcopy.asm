; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; XCOPY [filespec [filespec]] [/A /E /H /M /P /S /T /V /W]: files, and directories with them (docs/command2/utilities.md)
;
; A directory of the target is made when the first file for it comes, or at once with /E. A target that is there is looked
; at before it is written: a directory, a read-only file, the source itself and a file of this very run stay as they are.

        include "../inc/tools2.inc"
SMALL   equ 0
        org 100h
        call crlf
        call tail
        call getspec
        ld hl,SPEC
        ld de,SSPEC
        call strcpy             ; (the flags are asked again below)
        call tail
        call getspec            ; HL behind the first
        call skpsep
        ld de,TSPEC
        ld (de),a
        jr z,m1
        cp '/'
        jr z,m1
        call getspec
        push hl
        ld hl,SPEC
        ld de,TSPEC
        call strcpy
        pop hl
        jr m2
m1:     xor a
        ld (TSPEC),a
m2:     call options

        ld a,(o_w)
        or a
        call nz,anykey
        ld a,(o_w)
        or a
        call nz,crlf
        ld de,xc_abort          ; whatever ends us: no half a file, VERIFY as it was
        dos 63h
        ld a,(o_v)
        or a
        jr z,m3
        dos 58h
        ld a,b
        or a
        jr nz,m3
        ld e,1
        dos 2Eh
        ld a,1
        ld (vfy),a

; the target: TBASE a directory, TPAT the names in it
m3:     ld hl,TSPEC
        call getspec
        call split
        ld hl,BASE
        ld de,TBASE
        call strcpy
        ld hl,PAT
        ld de,TPAT
        call strcpy
        call basepath
        jp nz,argerr
        ld a,(FFIB+1)           ; its first cluster, from its own "."; the root has none: 0
        cp '.'
        ld hl,0
        jr nz,m4
        ld hl,(FFIB+19)
m4:     ld (tclus),hl
        ld hl,TSPEC
        ex de,hl
        ld b,0
        dos 5Bh
        ld a,c
        ld (tdrv),a
        ld a,(TPAT)
        or a
        jr z,m5
        ld hl,TSPEC             ; a device?
        ex de,hl
        ld hl,anyn
        ld b,16h
        ld ix,FFIB
        dos 40h
        or a
        jr nz,m5
        ld a,(FFIB+14)
        rla
        ld a,E_IDEV
        jp c,argerr
m5:     ld de,TPAT
        ld hl,TMASK
        dos 5Ch
; the source
        ld hl,SSPEC
        call getspec
        call split
        call basepath
        jp nz,argerr
        ld hl,(6)               ; the buffer: from a multiple of 512 to below our stack, in whole 512
        ld de,0-BUF-400h
        add hl,de
        ld l,0
        res 0,h
        ld (bufsize),hl
        ld hl,NAMES
        ld (nmend),hl
        call walk
        call total
        call vfyback
        xor a
        jp err

total:  ld hl,(count)
        ld a,' '
        call putc
        ld b,0
        push hl
        call prnum16
        pop hl
        call prt
        db " file",0
        call plural
        call prt
        db " copied",13,10,0
        ret

xc_abort: push af
        push bc
        ld a,(open)
        or a
        call nz,killdst
        call vfyback
        pop bc
        pop af
        ret
vfyback: ld a,(vfy)
        or a
        ret z
        xor a
        ld (vfy),a
        ld e,a
        dos 2Eh
        ret
killdst: ld b,a
        xor a
        ld (open),a
        dos 45h
        ld de,TFIB
        dos 4Dh
        ret

options: call skpsep
        ret z
        cp '/'
        ld a,E_IPARM
        jp nz,argerr
        inc hl
        ld a,(hl)
        inc hl
        call upper
        ld de,opts
        ld b,a
op1:    ld a,(de)
        inc de
        or a
        ld a,E_IOPT
        jp z,argerr
        dec de
        ld a,(de)
        inc de
        cp b
        jr z,op2
        inc de
        inc de
        jr op1
op2:    ex de,hl
        ld c,(hl)
        inc hl
        ld b,(hl)
        ex de,hl
        ld a,1
        ld (bc),a
        jr options
opts:   db "A"
        dw o_a
        db "E"
        dw o_e
        db "H"
        dw hidden
        db "M"
        dw o_m
        db "P"
        dw o_p
        db "S"
        dw deep
        db "T"
        dw o_t
        db "V"
        dw o_v
        db "W"
        dw o_w
        db 0

; ---- a directory: not the target itself, which may stand in the source ----
ondir:  ld l,(ix+19)
        ld h,(ix+20)
        ld de,(tclus)
        or a
        sbc hl,de
        jr nz,od1
        ld a,(tdrv)
        cp (ix+25)
        jr nz,od1
        or a
        jr nz,od9
od1:    call indent
        ld a,5Ch
        call putc
        ld hl,FPATH
        call puts
        call lvfib
        ld a,(ix+14)
        call notes
        call crlf
        ld a,(level)            ; its place in the target: not made yet
        ld hl,MADE+1
        ld e,a
        ld d,0
        add hl,de
        ld (hl),d
        ld a,(o_e)
        or a
        jr z,od2
        ld a,(level)
        inc a
        call mkdirs
od2:    xor a
        ret
od9:    or 1
        ret
onup:   ret

; the target's directories down to level A are there
mkdirs: ld b,a
        inc b
        ld c,0                  ; C the level: 0 is there
mk1:    inc c
        dec b
        ret z
        ld hl,MADE
        ld e,c
        ld d,0
        add hl,de
        ld a,(hl)
        or a
        jr nz,mk1
        ld (hl),1
        push bc
        ld a,c                  ; the source's block has its name
        dec a
        push af
        call fibat
        ld de,14
        push hl
        add hl,de
        ld a,(hl)
        and 02h                 ; hidden as it is
        or 10h
        ld (mkattr),a
        pop hl
        pop af
        push af
        push hl
        call tfibat             ; where the new one's block goes
        ex de,hl
        pop hl
        push de
        ld bc,64
        ldir
        pop ix
        pop af
        call tdir
        ld a,(mkattr)
        ld b,a
        dos 42h
        pop bc
        or a
        jr z,mk1
        cp E_DIRX               ; there already: its block came
        jr z,mk1
        jp err
; the block of the target's directory on level A+1
tfibat: ld hl,TFIBS
        jp fa1
; DE, HL for a call: what is in the target's directory on level A, any name
tdir:   or a
        jr z,td1
        dec a
        push ix
        call tfibat
        pop ix
        ex de,hl
        ld hl,anyn
        ret
td1:    ld hl,TBASE
        ld de,PBUF
        call strcpy
        ld de,PBUF
        ld hl,anyn
        ret

; ---- a file ----
onfile: ld a,(o_m)
        ld b,a
        ld a,(o_a)
        or b
        jr z,cf1
        ld a,(FFIB+14)
        and 20h
        ret z
cf1:    ld a,(o_p)
        or a
        jr z,cf2
        ld hl,ask
        call askyn
        ret nz
        jr cf3
cf2:    call name
cf3:    xor a
        ld (msg),a
        call copy
        ld a,(msg)
        or a
        jr nz,cf4
        ld hl,(count)
        inc hl
        ld (count),hl
        ld a,(o_p)
        or a
        ret nz
        jp crlf
cf4:    call prt
        db " -- ",0
        ld hl,(msgp)
        call puts
        jp crlf
ask:    call name
        call prt
        db " - Copy",0
        ret
name:   call indent
        ld hl,FFIB+1
        call puts
        ld a,(FFIB+14)
        rla
        ret c
        rra
; " (hidden,read only)", for an attribute A
notes:  and 3
        ret z
        ld b,a
        call prt
        db " (",0
        bit 1,b
        jr z,no1
        call prt
        db "hidden",0
        bit 0,b
        ld a,','
        call nz,putc
no1:    bit 0,b
        jr z,no2
        call prt
        db "read only",0
no2:    ld a,')'
        jp putc

; not copied, for the reason HL
refuse: ld (msgp),hl
        ld a,1
        ld (msg),a
        ld a,(src)
        ld b,a
        dos 45h
        ret

copy:   ld a,(level)
        call mkdirs
        ld de,FFIB
        ld a,1
        dos 43h
        or a
        jp nz,err
        ld a,b
        ld (src),a
; the name it gets: TNAME, 11 places
        ld a,(FFIB+14)
        rla
        jr nc,cp0
        ld hl,FFIB+1            ; a device has only its own
cp0:    ld de,FFIB+1
        ld hl,TNAME
        dos 5Ch
        ld a,(level)
        or a
        jr nz,cp3
        ld a,(TPAT)
        or a
        jr z,cp3
        ld hl,TMASK             ; from the mask: a ? takes the source's
        ld de,TNAME
        ld b,11
cp1:    ld a,(hl)
        cp '?'
        jr z,cp2
        ld (de),a
cp2:    inc hl
        inc de
        djnz cp1
cp3:    ld hl,TNAME             ; as a name: XNAME
        ld de,XNAME
        ld b,8
        call part
        ld a,(TNAME+8)
        cp ' '
        jr z,cp4
        ld a,'.'
        ld (de),a
        inc de
        ld b,3
        ld hl,TNAME+8
        call part
cp4:    xor a
        ld (de),a
        ld a,(level)            ; written before in this run? only a mask can do that
        or a
        jr nz,cp6
        ld a,(TPAT)
        or a
        jr z,cp6
        ld hl,NAMES
cp5:    ld de,(nmend)
        or a
        sbc hl,de
        add hl,de
        jr z,cp6
        ld de,TNAME
        ld b,11
        ld c,0
cp5a:   ld a,(de)
        sub (hl)
        or c
        ld c,a
        inc hl
        inc de
        djnz cp5a
        or a
        jr nz,cp5
cpdup:  ld hl,t_dup
        jp refuse
; what has that name now
cp6:    call target
        ld b,16h
        dos 40h
        or a
        jr nz,cp7
        ld a,(TFIB+14)
        ld hl,t_dir
        bit 4,a
        jp nz,refuse
        ld a,(src)              ; the source itself?
        ld b,a
        ld de,TFIB
        dos 4Ch
        ld a,b
        or a
        jr nz,cpdup
        ld a,(TFIB+14)
        ld hl,t_ro
        bit 0,a
        jp nz,refuse
        ld hl,t_sys
        bit 2,a
        jp nz,refuse
        jr cp8
cp7:    cp E_NOFIL
        jp nz,err
; the first piece, then the file, then the rest
cp8:    call read
        call target
        ld b,0
        push hl
        ld hl,anyn              ; (the name stands in the block)
        dos 42h
        pop hl
        or a
        jp nz,err
        ld de,TFIB
        ld a,2
        dos 43h
        or a
        jp nz,err
        ld a,b
        ld (open),a
cp9:    ld hl,(got)
        ld a,h
        or l
        jr z,cp10
        ld de,BUF
        ld a,(open)
        ld b,a
        dos 49h
        or a
        jp nz,err               ; (xc_abort takes the piece away)
        ld hl,(got)
        ld de,(bufsize)
        sbc hl,de
        jr nz,cp10
        call read
        jr cp9
cp10:   ld a,(o_t)
        or a
        jr nz,cp11
        ld a,(FFIB+14)
        rla
        jr c,cp11
        ld a,(open)
        ld b,a
        ld a,1
        ld ix,(FFIB+15)
        ld hl,(FFIB+17)
        dos 56h
cp11:   ld a,(open)
        ld b,a
        dos 45h
        or a
        jp nz,err
        xor a
        ld (open),a
        ld a,(src)
        ld b,a
        dos 45h
        ld a,(FFIB+14)
        rla
        jr c,cp13
        ld a,(FFIB+14)          ; hidden and read only as it is
        or 20h
        ld l,a
        ld de,TFIB
        ld a,1
        dos 50h
        or a
        jp nz,err
        ld a,(o_m)
        or a
        jr z,cp13
        ld a,(FFIB+14)
        and 0DFh
        ld l,a
        ld de,FFIB
        ld a,1
        dos 50h
        or a
        jp nz,err
cp13:   ld a,(level)            ; remember the name
        or a
        ret nz
        ld a,(TPAT)
        or a
        ret z
        ld de,(nmend)
        ld hl,NAMESEND-11
        or a
        sbc hl,de
        ret c
        ld hl,TNAME
        ld bc,11
        ldir
        ld (nmend),de
        ret

read:   ld a,(src)
        ld b,a
        ld de,BUF
        ld hl,(bufsize)
        dos 48h
        cp E_EOF
        jr nz,rd1
        ld hl,0
        xor a
rd1:    ld (got),hl
        or a
        jp nz,err
        ret

; DE, HL, IX of the target file: its directory, its name, its block, with the name in it
target: ld hl,XNAME
        ld de,TFIB+1
        call strcpy
        ld a,(level)
        or a
        jr z,tg1
        call tdir
        ld hl,XNAME
        ld ix,TFIB
        ret
tg1:    ld hl,TBASE
        ld de,PBUF
        call strcpy
        dec de
        ld hl,XNAME
        call strcpy
        ld de,PBUF
        ld hl,anyn
        ld ix,TFIB
        ret
; B places at HL, without blanks, to DE
part:   ld a,(hl)
        inc hl
        cp ' '
        jr z,pa1
        ld (de),a
        inc de
pa1:    djnz part
        ret

t_dup:  db "Duplicate destination filename",0
t_dir:  db "Cannot copy onto sub-directory",0
t_ro:   db "Cannot copy onto read only file",0
t_sys:  db "Cannot copy onto system file",0     ; [M gaps]

        include "lib.asm"
        include "spec.asm"
        include "walk.asm"

o_a:    db 0
o_e:    db 0
hidden: db 0
o_m:    db 0
o_p:    db 0
deep:   db 0
o_t:    db 0
o_v:    db 0
o_w:    db 0
vfy:    db 0
open:   db 0
level:  db 0
pflag:  db 0
count:  dw 0
XEND:
src     equ XEND
msg     equ src+1
msgp    equ msg+1
got     equ msgp+2
bufsize equ got+2
nmend   equ bufsize+2
tclus   equ nmend+2
tdrv    equ tclus+2
mkattr  equ tdrv+1
TMASK   equ mkattr+1
TNAME   equ TMASK+11
XNAME   equ TNAME+11
NBUF    equ XNAME+13
XBUF    equ NBUF+12
SPEC    equ XBUF+64
SSPEC   equ SPEC+130
TSPEC   equ SSPEC+130
TBASE   equ TSPEC+130
TPAT    equ TBASE+130
BASE    equ TPAT+130
PAT     equ BASE+130
PBUF    equ PAT+130
FPATH   equ PBUF+200
FFIB    equ FPATH+130
TFIB    equ FFIB+64
MADE    equ TFIB+64
FIBS    equ MADE+LEVELS+1
TFIBS   equ FIBS+LEVELS*64
NAMES   equ TFIBS+LEVELS*64     ; 11 places each, of this run, where a mask made them
NAMESEND equ NAMES+11*300
BUF     equ (NAMESEND+511)/512*512
