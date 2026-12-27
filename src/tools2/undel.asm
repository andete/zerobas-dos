; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; UNDEL [filespec]: deleted files and directories back (docs/command2/utilities.md)
;
; When it deletes, the kernel of MSX-DOS 2 keeps the name's first character in the entry (+12), its first cluster and its
; size; frees its clusters in the first FAT only, so the second still has the chain; and sets the byte behind the volume id's
; name. The next time that disk space is given out, both FATs are the same again and the byte is 0 [M dos2del]. So a file can
; come back as far as its chain in the second FAT is free in the first, and is no other one's.

        include "../inc/tools2.inc"
SMALL   equ 0
        org 100h
        call tail
        call getspec
        call skpsep
        ld a,E_IPARM
        jp nz,err
        ld de,SPEC              ; its drive
        ld b,0
        dos 5Bh
        ld a,c
        ld (drv),a
        call split
        call basepath
        jp nz,err
        ld hl,0                 ; the directory's first cluster, from its own "."; 0 the root
        ld a,(FPATH)
        or a
        jr z,u1
        ld a,(FFIB+1)
        cp '.'
        ld a,E_NODIR
        jp nz,err
        ld hl,(FFIB+19)
u1:     ld (dirc),hl
        ld de,TMASK
        ld hl,PAT
        ex de,hl                ; DE the name, HL its 11 places
        ld a,(PAT)
        or a
        jr nz,u2
        ld b,11
u1a:    ld (hl),'?'
        inc hl
        djnz u1a
        jr u3
u2:     dos 5Ch
u3:     call getpars
        ld a,(PARS+20)
        inc a
        jr z,cant               ; no volume id: the kernel kept nothing
        ld a,(PARS+19)
        or a
        jr z,none
        ld a,(PARS+6)
        cp 2
        jr c,none
        xor a
        call fatsec
        ld bc,FATB
        call rdsec
        ld a,1
        call fatsec
        ld bc,FAT2
        call rdsec
        ld a,2Fh
        call dirio

        call setprev
        ld hl,DIRB
u4:     ld a,(hl)
        or a
        jr z,u9
        cp 0E5h
        call z,try
        ld de,32
        add hl,de
        ld de,(dirend)
        or a
        sbc hl,de
        add hl,de
        jr c,u4
u9:     ld a,(some)
        or a
        jr z,none
        xor a                   ; the first FAT, then the names: stopped between the two, there is lost space, no more
        call fatsec
        ld bc,FATB
        call wrsec
        ld a,30h
        call dirio
        call forget
        call crlf
        xor a
        jp err
none:   ld a,E_NOFIL
        jp err
cant:   call prt
        db 13,10,"*** Can't undelete on this disk",13,10,0
        xor a
        jp err

; the whole directory (dirc) from or to DIRB, for A = 2Fh or 30h; (dirend) behind it
dirio:  ld (how),a
        ld bc,DIRB
        ld hl,(dirc)
        ld a,h
        or l
        jr nz,di1
        ld hl,(PARS+15)
        ld de,(PARS+13)
        or a
        sbc hl,de
        ld a,l
        call dirsecs
        jr di4
di1:    ld de,(maxcl)           ; (a chain can run in a circle)
        ld (left),de
di2:    call valid
        jr nc,di4
        push hl
        call clsec
        ld a,(PARS+3)
        call dirsecs
        pop hl
        call cell
        ld de,(left)
        dec de
        ld (left),de
        ld a,d
        or e
        jr nz,di2
di4:    ld (dirend),bc
        ret
; A sectors from DE on, one at a time, BC along
dirsecs: push af
        push bc
        ld hl,(6)
        push de
        ld de,0-700h
        add hl,de
        pop de
        or a
        sbc hl,bc
        ld a,E_NORAM
        jp c,err
        push de
        ld h,1
        ld a,(how)
        call sec1
        pop de
        pop bc
        inc de
        inc b
        inc b
        pop af
        dec a
        jr nz,dirsecs
        ret

; the deleted entry at HL: back, if it is wanted and can be. HL kept
try:    push hl
        call try1
        pop hl
        ret
try1:   push hl
        pop iy
        ld a,(iy+12)
        or a
        ret z
        bit 3,(iy+11)
        ret nz
        ld de,NAME11            ; its name
        ld (de),a
        inc hl
        inc de
        ld bc,10
        ldir
        ld hl,NAME11
        ld de,TMASK
        ld b,11
ty1:    ld a,(de)
        cp '?'
        jr z,ty2
        cp (hl)
        ret nz
ty2:    inc hl
        inc de
        djnz ty1
        ld l,(iy+26)
        ld h,(iy+27)
        call valid
        ret nc
        call cand               ; its first cluster: free, and nothing goes on into it
        ret z
        call prev
        ld a,d
        or e
        ret nz
        ld bc,0
ty3:    inc bc                  ; its chain, up to where it is no longer its own
        ld (curc),hl
        call cell2              ; HL the next
        call isend
        jr z,ty4
        call valid
        jr nc,ty3a
        call cand
        jr z,ty3a
        call prev
        push hl
        ld hl,(curc)
        or a
        sbc hl,de
        pop hl
        jr z,ty3
ty3a:   ld hl,(curc)
        ld de,FAT2
        ld (fatp),de
        ld de,0FFFh
        call setcell
        ld de,FATB
        ld (fatp),de
ty4:    ld (clus),bc
        ld l,(iy+26)            ; into the first FAT
        ld h,(iy+27)
ty5:    push hl
        call cell2
        ex de,hl
        pop hl
        call setcell
        ex de,hl
        call isend
        jr nz,ty5
        ld a,1
        ld (some),a
        push iy                 ; what is said first is the name it had
        ld hl,NAME11
        call pname
        pop iy
        xor a
        ld (fileno),a
        ld (fileno+1),a
ty6:    call inuse              ; is the name in use?
        jr nz,ty7
        call udlname
        ld a,1
        ld (fresh),a
        jr ty6
ty7:    ld a,(fresh)
        or a
        jr z,ty8
        push iy
        call prt
        db "  renamed as ",0
        ld hl,NAME11
        call pname
        pop iy
        xor a
        ld (fresh),a
ty8:    push iy
        pop de
        ld hl,NAME11
        ld bc,11
        ldir
        ld (iy+12),0
        res 1,(iy+11)           ; a hidden one can be seen again, as with the original
        bit 4,(iy+11)
        jr nz,ty9
        ld l,(iy+28)
        ld h,(iy+29)
        ld e,(iy+30)
        ld d,(iy+31)
        call toclus
        ld de,(clus)
        or a
        sbc hl,de
        jp z,crlf
        ex de,hl
        call tobytes
        ld (iy+28),l
        ld (iy+29),h
        ld (iy+30),e
        ld (iy+31),d
        call prt
        db "  file size adjusted",13,10,0
        ret
ty9:    call prt
        db "  (sub-directory)",13,10,0
        ret
; NZ: cluster HL can come back: free, and the second FAT has something for it. HL, DE, BC kept
cand:   push hl
        call cell
        ld a,h
        or l
        pop hl
        jr z,ca1
        xor a
        ret
ca1:    push hl
        call cell2
        ld a,h
        or l
        pop hl
        ret
; DE = the cluster that goes on in cluster HL, 0: none. HL, BC kept
prev:   push hl
        add hl,hl
        ld de,PREVS
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        pop hl
        ret
; PREVS: of more than one, the last. So each cluster belongs to one chain, and no chain is a circle [M d2_undelx]
setprev: ld hl,PREVS
        ld de,PREVS+1
        ld bc,2*4096-1
        ld (hl),0
        ldir
        ld hl,2
pv1:    call cand
        jr z,pv2
        push hl
        ld d,h
        ld e,l
        call cell2
        call valid
        jr nc,pv3
        add hl,hl
        ld bc,PREVS
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),d
pv3:   pop hl
pv2:    inc hl
        call valid
        jr c,pv1
        ret
; the second FAT's cell of cluster HL. DE, BC kept
cell2:  push de
        ld de,FAT2
        ld (fatp),de
        call cell
        ld de,FATB
        ld (fatp),de
        pop de
        ret

; Z: a file or directory in DIRB has the name NAME11
inuse:  ld hl,DIRB
iu1:    ld a,(hl)
        or a
        jr z,iu4
        push hl
        ld de,NAME11
        ld b,11
iu2:    ld a,(de)
        cp (hl)
        jr nz,iu3
        inc hl
        inc de
        djnz iu2
iu3:    pop hl
        ret z
        ld de,32
        add hl,de
        ld de,(dirend)
        or a
        sbc hl,de
        add hl,de
        jr c,iu1
iu4:    or 1
        ret
; the next name FILEnnnn.UDL
udlname: ld hl,t_udl
        ld de,NAME11
        ld bc,11
        ldir
        ld hl,(fileno)
        inc hl
        ld (fileno),hl
        ld de,NAME11+7
        ld b,4
ud1:    push bc
        ld bc,10
        xor a
        ld b,16
ud2:    add hl,hl
        rla
        cp c
        jr c,ud3
        sub c
        inc l
ud3:    djnz ud2
        pop bc
        add a,'0'
        ld (de),a
        dec de
        djnz ud1
        ret
t_udl:  db "FILE0000UDL"

; the 11 places at HL as a name, 12 wide
pname:  ld bc,0C08h             ; B what is left of the 12, C the 8
        push hl
pm1:    ld a,(hl)
        inc hl
        cp ' '
        jr z,pm2
        call putc
        dec b
pm2:    dec c
        jr nz,pm1
        pop hl
        ld de,8
        add hl,de
        ld a,(hl)
        cp ' '
        jp z,blanks
        ld a,'.'
        call putc
        dec b
        ld c,3
pm3:    ld a,(hl)
        inc hl
        cp ' '
        jr z,pm4
        call putc
        dec b
pm4:    dec c
        jr nz,pm3
        jp blanks

        include "lib.asm"
        include "spec.asm"
        include "fat.asm"

drv:    db 0
some:   db 0
fresh:  db 0
level:  db 0
pflag:  db 0
XEND:
how     equ XEND
dirc    equ how+1
dirend  equ dirc+2
left    equ dirend+2
clus    equ left+2
fileno  equ clus+2
maxcl   equ fileno+2
curc    equ maxcl+2
NAME11  equ curc+2
TMASK   equ NAME11+11
PARS    equ TMASK+11
NBUF    equ PARS+32
XBUF    equ NBUF+12
SPEC    equ XBUF+64
BASE    equ SPEC+130
PAT     equ BASE+130
PBUF    equ PAT+130
FPATH   equ PBUF+200
FFIB    equ FPATH+130
FIBS    equ FFIB                ; (only level 0 is looked at)
FATB    equ FFIB+64
FAT2    equ FATB+FATMAX*512
PREVS   equ FAT2+FATMAX*512
DIRB    equ PREVS+2*4096
