; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; CHKDSK [d:] [/F]: the FAT and the directories against each other (docs/command2/utilities.md, docs/tools2-build.md)
;
; 1. Through every directory: each file's chain is followed and marked in STATE; what is wrong is said and put right -- a
;    directory's sector on the disk, the FAT in memory. The FATs are written behind it, before anything is asked.
; 2. What is in use and was not marked is lost: chains are made of it, and files or free space of those.
; 3. Clusters that two files have: a second walk names every file that has one. Nothing is done about them.
; Without /F all is done alike, but nothing is written.

        include "../inc/tools2.inc"
SMALL   equ 0

; STATE, a byte for each cluster
B_USED  equ 0                   ; a file or a directory has it
B_CROSS equ 1                   ; more than one
B_PATH  equ 2                   ; the lost chain being followed
B_LOST  equ 3                   ; in a lost chain
B_TMP   equ 4
B_PT    equ 5                   ; a lost cluster points at it
B_REC   equ 6                   ; in a chain that was given out

; a level of the walk, at IX
L_CLUS  equ 0                   ; the cluster being read, 0: the root
L_SEC   equ 2                   ; the sector in the buffer
L_LEFT  equ 4                   ; how many follow in this cluster
L_PTR   equ 5                   ; the entry
L_CNT   equ 7                   ; how many entries are left
L_DIRTY equ 8
L_OWN   equ 9                   ; the directory's first cluster
L_LIM   equ 11                  ; clusters left to read
L_BUF   equ 13
L_SIZE  equ L_BUF+512
LEVELS  equ 32

        org 100h
        call tail
        jr z,c1
        cp '/'
        jr z,c0
        call drive
        jp c,bad
        ld (drv),a
        call skpsep
        jr z,c1
        cp '/'
        jp nz,bad
c0:     inc hl
        ld a,(hl)
        call upper
        cp 'F'
        jp nz,bad
        inc hl
        ld (fix),a
        call skpsep
        jp nz,bad
c1:     ld a,(drv)
        or a
        call z,curdrv
        ld (drv),a
        ld hl,(6)               ; room for what we need, and our stack
        ld de,0-HEAP-600h
        add hl,de
        ld a,E_NORAM
        jp nc,err
        call getpars
        xor a
        call fatsec
        ld bc,FATB
        call rdsec
        call crlf
        ld hl,STATE
        ld de,STATE+1
        ld bc,4095
        ld (hl),0
        ldir

        ld a,(PARS+20)
        inc a
        jr nz,c2
        call prt
        db "Disk is not formatted by MSX-DOS2",13,10,13,10,0
c2:
; ---- 1 ----
        call walkall
        ld a,(said)
        or a
        call nz,crlf
; ---- 2 ----
        call findlost
        ld a,(fix)              ; what was cut off is cut off on the disk before we ask
        or a
        call nz,wrfats
        ld hl,(nchain)
        ld a,h
        or l
        call nz,dolost
; ---- 3 ----
        ld a,(crossed)
        or a
        call nz,docross
        call totals
        call forget
        xor a
        jp err
bad:    ld a,E_IPARM
        jp err

; ============================ the walk ============================
walkall: ld ix,LV
        xor a
        ld (FPATH),a
        ld (level),a
        ld hl,0
; the directory whose first cluster is HL, 0 the root; IX its level
wdir:   ld (ix+L_OWN),l
        ld (ix+L_OWN+1),h
        ld (ix+L_CLUS),l
        ld (ix+L_CLUS+1),h
        ld (ix+L_DIRTY),0
        ld a,h
        or l
        jr nz,wd1
        ld hl,(PARS+15)         ; the root: up to the first data sector
        ld de,(PARS+13)
        or a
        sbc hl,de
        ld a,l
        ld bc,1
        jr wd2
wd1:    push hl
        call chainlen
        pop hl
        push bc
        call clsec
        pop bc
        ld a,(PARS+3)
wd2:    ld (ix+L_LIM),c
        ld (ix+L_LIM+1),b
wd3:    ld (ix+L_LEFT),a
wd4:    ld (ix+L_SEC),e
        ld (ix+L_SEC+1),d
        call lbuf
        ld (ix+L_PTR),c
        ld (ix+L_PTR+1),b
        ld (ix+L_CNT),16
        ld h,1
        call rdsec
wd5:    call getiy
        ld a,(iy+0)
        or a
        jr z,wd9
        cp 0E5h
        jr z,wd6
        call entry
        jr wd7
wd6:    ld a,(fix)              ; a deleted one: the clusters are no longer where UNDEL would look, as both FATs are
        or a                    ; written; as the original it takes away what UNDEL goes by [M d2_chkund]
        jr z,wd7
        ld a,(iy+12)
        or a
        jr z,wd7
        ld (iy+12),0
        ld (ix+L_DIRTY),1
wd7:    ld l,(ix+L_PTR)
        ld h,(ix+L_PTR+1)
        ld de,32
        add hl,de
        ld (ix+L_PTR),l
        ld (ix+L_PTR+1),h
        dec (ix+L_CNT)
        jr nz,wd5
        call lflush
        ld e,(ix+L_SEC)
        ld d,(ix+L_SEC+1)
        inc de
        dec (ix+L_LEFT)
        jr nz,wd4
        ld l,(ix+L_CLUS)        ; the next cluster
        ld h,(ix+L_CLUS+1)
        ld a,h
        or l
        ret z
        ld c,(ix+L_LIM)
        ld b,(ix+L_LIM+1)
        dec bc
        ld (ix+L_LIM),c
        ld (ix+L_LIM+1),b
        ld a,b
        or c
        ret z
        call cell
        call valid
        ret nc
        ld (ix+L_CLUS),l
        ld (ix+L_CLUS+1),h
        call clsec
        ld a,(PARS+3)
        jp wd3
wd9:    call lflush
        ret

lbuf:   push ix
        pop hl
        ld bc,L_BUF
        add hl,bc
        ld b,h
        ld c,l
        ret
getiy:  ld l,(ix+L_PTR)
        ld h,(ix+L_PTR+1)
        push hl
        pop iy
        ret
lflush: ld a,(ix+L_DIRTY)
        or a
        ret z
        ld (ix+L_DIRTY),0
        ld a,(fix)
        or a
        ret z
        call lbuf
        ld e,(ix+L_SEC)
        ld d,(ix+L_SEC+1)
        ld h,1
        jp wrsec

; how many different clusters the chain from HL on has: BC, 1 at least
chainlen: push hl
        ld bc,0
cl1:    call valid
        jr nc,cl2
        push hl
        call stat
        bit B_TMP,(hl)
        set B_TMP,(hl)
        pop hl
        jr nz,cl2
        inc bc
        call cell
        jr cl1
cl2:    pop hl
        push bc
cl3:    ld a,b
        or c
        jr z,cl4
        push hl
        call stat
        res B_TMP,(hl)
        pop hl
        call cell
        dec bc
        jr cl3
cl4:    pop bc
        ld a,b
        or c
        ret nz
        inc bc
        ret
; where the state of cluster HL stands: HL. DE, BC kept
stat:   push de
        ld de,STATE
        add hl,de
        pop de
        ret

; one entry, at IY in the buffer of level IX
entry:  bit 3,(iy+11)           ; the disk's name
        ret nz
        ld a,(iy+0)
        cp '.'
        ret z
        call addpath
        call entry1
; the path without its last name
        ld hl,FPATH
        ld d,h
        ld e,l
cu1:    ld a,(hl)
        or a
        jr z,cu3
        cp 5Ch
        jr nz,cu2
        ld d,h
        ld e,l
cu2:    inc hl
        jr cu1
cu3:    ld (de),a
        ret

entry1: ld l,(iy+26)
        ld h,(iy+27)
        ld (first),hl
        ld a,(pass2)
        or a
        jp nz,entry2
        ld hl,nfiles
        bit 4,(iy+11)
        jr z,en1
        ld hl,ndirs
en1:    ld e,(hl)
        inc hl
        ld d,(hl)
        inc de
        ld (hl),d
        dec hl
        ld (hl),e
        xor a
        ld (cross),a
        ld bc,0                 ; how many are its own
        ld hl,(first)
        ld a,h
        or l
        jr z,en5
        call valid
        jr c,en2
        ld hl,0
        ld (first),hl
        ld (iy+26),l
        ld (iy+27),h
        ld (ix+L_DIRTY),1
        ld hl,m_first
        call report
        ld bc,0
        jr en5
en2:    push hl                 ; its chain
        call stat
        bit B_USED,(hl)
        jr z,en3
        set B_CROSS,(hl)
        pop hl
        ld a,1
        ld (cross),a
        ld (crossed),a
        jr en5
en3:    set B_USED,(hl)
        inc bc
        pop hl
        push hl
        call cell
        call isend
        jr z,en4
        call valid
        jr nc,en3a
        pop de
        jr en2
en3a:   pop hl
        ld de,0FFFh
        call setcell
        push bc
        ld hl,m_cont
        call report
        pop bc
        jr en5
en4:    pop hl
en5:    ld (own),bc
        bit 4,(iy+11)
        jr z,ensize
        ld hl,(dclus)
        add hl,bc
        ld (dclus),hl
        call dots
        or a
        jr z,descend
        dec a
        jr nz,en6
        ld hl,m_corr
        call report
        jr descend
en6:    ld a,(iy+11)            ; no directory: a file, then
        and 0EFh
        or 20h
        ld (iy+11),a
        ld (ix+L_DIRTY),1
        ld hl,m_conv
        call report
ensize: ld a,(cross)            ; its size: only when it has all its clusters for itself
        or a
        ret nz
        call getiy
        ld l,(iy+28)
        ld h,(iy+29)
        ld e,(iy+30)
        ld d,(iy+31)
        call toclus
        ld de,(own)
        or a
        sbc hl,de
        ret z
        ex de,hl
        call tobytes
        ld (iy+28),l
        ld (iy+29),h
        ld (iy+30),e
        ld (iy+31),d
        ld (ix+L_DIRTY),1
        ld hl,m_size
        jp report

; into the directory (first): never into one that we are in
descend: ld a,(level)
        cp LEVELS-1
        ret nc
        inc a
        ld b,a
        ld de,(first)
        ld hl,LV+L_OWN
de1:    ld a,(hl)
        inc hl
        cp e
        jr nz,de2
        ld a,(hl)
        cp d
        ret z
de2:    push de
        ld de,L_SIZE-1
        add hl,de
        pop de
        djnz de1
        ld hl,level
        inc (hl)
        push ix
        ld de,L_SIZE
        add ix,de
        ld hl,(first)
        call wdir
        pop ix
        ld hl,level
        dec (hl)
        ret

; the first two entries of the directory (first): A = 0 good, 1 they pointed wrong (now right), 2 it is no directory
dots:   ld hl,(first)
        call valid
        ld a,2
        ret nc
        call clsec
        push de
        ld bc,DBUF
        ld h,1
        call rdsec
        pop de
        ld hl,DBUF
        ld a,'.'
        call dot1
        ld a,2
        ret nz
        ld hl,DBUF+32
        ld a,(hl)
        cp '.'
        ld a,2
        ret nz
        inc hl
        ld a,'.'
        call dot2
        ld a,2
        ret nz
        push de
        ld c,0
        ld hl,(DBUF+26)
        ld de,(first)
        call dot5
        ld (DBUF+26),de
        ld hl,(DBUF+58)
        ld e,(ix+L_OWN)
        ld d,(ix+L_OWN+1)
        call dot5
        ld (DBUF+58),de
        pop de
        ld a,c
        or a
        ret z
        ld a,(pass2)
        or a
        jr nz,do9
        ld a,(fix)
        or a
        jr z,do9
        ld bc,DBUF
        ld h,1
        call wrsec
do9:    ld a,1
        ret
dot5:   or a
        sbc hl,de
        ret z
        ld c,1
        ret
; Z: HL is ". " and blanks, or from its second place on; and a directory's entry
dot1:   cp (hl)
        ret nz
        inc hl
        ld a,' '
dot2:   cp (hl)
        ret nz
        inc hl
        ld b,9
do1:    ld a,(hl)
        cp ' '
        ret nz
        inc hl
        djnz do1
        ld a,(hl)
        and 18h
        cp 10h
        ret

; ---- the second walk: the files that share a cluster, into the heap ----
entry2: ld hl,(first)
        ld bc,(maxcl)           ; (a chain can run in a circle)
e21:    call valid
        jr nc,e23
        push hl
        call stat
        bit B_CROSS,(hl)
        pop hl
        jr nz,e22
        call cell
        dec bc
        ld a,b
        or c
        jr nz,e21
        jr e23
e22:    call note
e23:    bit 4,(iy+11)
        ret z
        call dots
        cp 2
        ret z
        jp descend

; the path and cluster HL in front of the others
note:   push hl
        ld hl,FPATH
        ld bc,0
nt1:    ld a,(hl)
        inc hl
        inc bc
        or a
        jr nz,nt1
        ex de,hl                ; DE behind its 0, BC its length
        ld hl,(heap)
        or a
        sbc hl,bc
        push de
        ld de,HEAP+2
        sbc hl,de
        pop de
        jr nc,nt2
        push bc                 ; full: those we have, now
        push de
        push ix
        push iy
        call prheap
        pop iy
        pop ix
        pop de
        pop bc
nt2:    ld hl,(heap)
        ex de,hl
        dec hl
        dec de
        lddr
        ex de,hl
        pop de
        ld (hl),d
        dec hl
        ld (hl),e
        ld (heap),hl
        ret
hpinit: ld hl,(6)
        ld de,0-500h
        add hl,de
        ld (heaptop),hl
        ld (heap),hl
        ret
prheap: ld hl,(heap)
ph1:    ld de,(heaptop)
        or a
        sbc hl,de
        add hl,de
        jr z,hpinit
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push de
        ld a,5Ch
        call putc
        call puts
        inc hl
        ex (sp),hl
        push hl
        call prt
        db 13,10,"   Is cross linked at cluster ",0
        pop hl
        call prnum0
        ld a,'.'
        call putc
        call crlf
        pop hl
        jr ph1
docross: call hpinit
        ld a,1
        ld (pass2),a
        call walkall
        call prheap
        jp crlf

; the name of the entry IY behind the path
addpath: ld hl,FPATH
        ld a,(hl)
        or a
        jr z,ap2
ap1:    inc hl
        ld a,(hl)
        or a
        jr nz,ap1
        ld (hl),5Ch
        inc hl
ap2:    ex de,hl
        push iy
        pop hl
        ld a,(hl)
        cp 5                    ; a first character E5h is kept so
        jr nz,ap3
        ld a,0E5h
ap3:    ld b,8
        jr ap5
ap4:    ld a,(hl)
ap5:    inc hl
        cp ' '
        jr z,ap6
        ld (de),a
        inc de
ap6:    djnz ap4
        ld a,(hl)
        cp ' '
        jr z,ap8
        ld a,'.'
        ld (de),a
        inc de
        ld b,3
ap7:    ld a,(hl)
        inc hl
        cp ' '
        jr z,ap7a
        ld (de),a
        inc de
ap7a:   djnz ap7
ap8:    xor a
        ld (de),a
        ret

; what is wrong with the file FPATH: the text HL. IX, IY kept
report: push ix
        push hl
        call head
        ld a,1
        ld (said),a
        ld a,5Ch
        call putc
        ld hl,FPATH
        call puts
        call prt
        db 13,10,"   ",0
        pop hl
        call would
        call crlf
        pop ix
        jp getiy
; before the first: that nothing is written
head:   ld a,(headed)
        or a
        ret nz
        inc a
        ld (headed),a
        ld a,(fix)
        or a
        ret nz
        call prt
        db "Errors found but /F option not given.",13,10
        db "Disk will not be corrected.",13,10,13,10,0
        ret
; the text HL; a 1 in it is "would be ", without /F
would:  ld a,(hl)
        inc hl
        or a
        ret z
        dec a
        jr z,wo1
        inc a
        call putc
        jr would
wo1:    ld a,(fix)
        or a
        jr nz,would
        call prt
        db "would be ",0
        jr would

m_first: db "First cluster number is invalid, entry ",1,"truncated.",0
m_cont: db "Contains invalid cluster, entry ",1,"truncated.",0
m_size: db "Allocation error, file size ",1,"adjusted.",0
m_conv: db "Invalid sub-directory ",1,"converted to file.",0
m_corr: db "Invalid sub-directory ",1,"corrected.",0

; ============================ what is lost ============================
; every cluster in use that no file has, as chains without a circle, a cluster of a file or a bad one in them
findlost: ld hl,2
fl1:    push hl
        call isfree             ; nor used, nor seen
        jr z,fl9
        pop hl
        push hl
        ld (start),hl
fl2:    push hl                 ; along the chain
        call stat
        set B_PATH,(hl)
        pop hl
        ld (at),hl
        call cell
        call isend
        jr z,fl5
        call valid
        jr nc,fl4
        push hl
        call stat
        ld a,(hl)
        pop hl
        bit B_LOST,a            ; into one we have
        jr nz,fl5
        and 1+4                 ; into a file, or into itself
        jr nz,fl4
        push hl
        call cell
        ld a,h
        cp 0Fh
        ld a,l
        pop hl
        jr nz,fl2
        cp 0F7h
        jr nz,fl2
fl4:    ld hl,(at)
        ld de,0FFFh
        call setcell
fl5:    ld hl,(start)           ; done: they are lost ones
fl6:    push hl
        call stat
        bit B_PATH,(hl)
        res B_PATH,(hl)
        jr z,fl7
        set B_LOST,(hl)
        pop hl
        push hl
        ld hl,(nlost)
        inc hl
        ld (nlost),hl
        pop hl
        call cell
        call valid
        jr c,fl6
        push hl
fl7:    pop hl
fl9:    pop hl
        call next
        jr c,fl1
; which of them another one points at; the rest begin a chain
        ld hl,2
fm1:    push hl
        call stat
        bit B_LOST,(hl)
        pop hl
        push hl
        jr z,fm2
        call cell
        call valid
        jr nc,fm2
        call stat
        set B_PT,(hl)
fm2:    pop hl
        call next
        jr c,fm1
        ld hl,2
fm3:    push hl
        call ishead
        jr nz,fm4
        ld hl,(nchain)
        inc hl
        ld (nchain),hl
fm4:    pop hl
        call next
        jr c,fm3
        ret
; HL to the next cluster; carry: there is one
next:   inc hl
        jp valid
; Z: a lost chain begins at cluster HL
ishead: call stat
        ld a,(hl)
        and 28h
        cp 8
        ret
; Z: cluster HL is nothing for us: free, bad, a file's, or seen
isfree: push hl
        call stat
        ld a,(hl)
        pop hl
        and 9
        jr nz,if1
        call cell
        ld a,h
        or l
        ret z
        ld a,h
        cp 0Fh
        ret nz
        ld a,l
        cp 0F7h
        jr z,if2
        ret
if1:    xor a
        ret
if2:    ld hl,(nbad)
        inc hl
        ld (nbad),hl
        xor a
        ret

dolost: call head
        ld hl,(nlost)
        push hl
        call prnum0
        call prt
        db " lost cluster",0
        pop hl
        call plural
        call prt
        db " found in ",0
        ld hl,(nchain)
        push hl
        call prnum0
        call prt
        db " chain",0
        pop hl
        call plural
        call prt
        db ".",13,10,0
        ld a,1                  ; a key that was already waiting does answer, as with the original [M wkchk]
        ld (oldkey),a
        ld hl,q_conv
        call askyn
        push af
        call crlf
        pop af
        jr z,recover
; given back
        ld hl,(nlost)
        ld (freed),hl
        ld a,(fix)
        or a
        ret z
        ld hl,2
lo1:    push hl
        call stat
        bit B_LOST,(hl)
        pop hl
        ld de,0
        call nz,setcell
        call next
        jr c,lo1
        jp wrfats
q_conv: ld hl,(nchain)
        ld a,h
        or a
        jr nz,qc1
        dec l
        jr nz,qc1
        call prt
        db "Convert lost chain to a file",0
        ret
qc1:    call prt
        db "Convert lost chains to files",0
        ret

; a file for each, from the last cluster down
recover: ld de,(PARS+13)
        ld bc,ROOTB
        call rootn
        call rdsec
        ld hl,1
        ld (fileno),hl
        ld hl,(maxcl)
re1:    push hl
        call ishead
        pop hl
        push hl
        jr nz,re8
        ld (start),hl
        call newname
        call slot               ; (without /F none is filled, so one will do, as in the original)
        jr c,re9
re2:    call cutout             ; BC its clusters
        ld hl,(recov)
        add hl,bc
        ld (recov),hl
        ld hl,(nrecov)
        inc hl
        ld (nrecov),hl
        ld a,(fix)
        or a
        push bc
        call nz,fill
        ld a,5Ch
        call putc
        ld hl,CHKNAME
        ld b,8
        call pname
        call prt
        db ".CHK ",0
        ld hl,m_rec
        call would
        pop hl
        call prk
        call crlf
re8:    pop hl
        dec hl
        call valid
        jr c,re1
        jr re10
re9:    pop hl
        call prt
        db "Root directory full, cannot recover remaining file",0
        ld hl,(nchain)
        ld de,(nrecov)
        or a
        sbc hl,de
        call plural
        call prt
        db ".",13,10,0
re10:   call crlf
        ld hl,(nlost)
        ld de,(recov)
        or a
        sbc hl,de
        ld (still),hl
        ld a,(fix)
        or a
        ret z
        call wrfats             ; the FAT first: until the root is there too, they are lost, no more
        ld de,(PARS+13)
        ld bc,ROOTB
        call rootn
        jp wrsec
m_rec:  db 1,"recovered, size ",0
; the root's sectors: H, 32 of them at most
rootn:  ld hl,(PARS+15)
        push de
        ld de,(PARS+13)
        or a
        sbc hl,de
        pop de
        ld h,l
        ld a,32
        cp h
        ret nc
        ld h,a
        ret
pname:  ld a,(hl)
        inc hl
        call putc
        djnz pname
        ret

; the chain from (start) on for itself: up to what another one took. BC its length
cutout: ld bc,0
        ld hl,(start)
ct1:    push hl
        call stat
        set B_REC,(hl)
        pop hl
        ld (at),hl
        inc bc
        call cell
        call valid
        ret nc
        push hl
        call stat
        bit B_REC,(hl)
        pop hl
        jr z,ct1
        ld hl,(at)
        ld de,0FFFh
        jp setcell

; the next name FILEnnnn.CHK that is not in the root: CHKNAME
newname: ld hl,(fileno)
        inc hl
        ld (fileno),hl
        dec hl
        ld de,CHKNAME+7
        ld b,4
nn1:    push bc
        ld bc,10
        xor a                   ; HL / 10
        ld b,16
nn2:    add hl,hl
        rla
        cp c
        jr c,nn3
        sub c
        inc l
nn3:    djnz nn2
        pop bc
        add a,'0'
        ld (de),a
        dec de
        djnz nn1
        call eachent
nn4:    ld a,(hl)
        or a
        ret z
        push hl
        push bc
        ld de,CHKNAME
        ld b,11
nn5:    ld a,(de)
        cp (hl)
        jr nz,nn6
        inc hl
        inc de
        djnz nn5
nn6:    pop bc
        pop hl
        jr z,newname
        ld de,32
        add hl,de
        dec bc
        ld a,b
        or c
        jr nz,nn4
        ret
; HL the root's first entry, BC how many
eachent: call rootn
        ld l,h
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        ld hl,ROOTB
        ret
; a free place in the root: HL, (place); carry: none
slot:   call eachent
sl1:    ld a,(hl)
        or a
        jr z,sl2
        cp 0E5h
        jr z,sl3
        ld de,32
        add hl,de
        dec bc
        ld a,b
        or c
        jr nz,sl1
        scf
        ret
sl2:    dec bc                  ; the first never used: the one behind it is, from now on
        ld a,b
        or c
        jr z,sl3
        push hl
        ld de,32
        add hl,de
        ld (hl),0
        pop hl
sl3:    ld (place),hl
        or a
        ret
; the entry of the chain (start) of BC clusters
fill:   push bc
        ld de,(place)
        ld hl,CHKNAME
        ld bc,11
        ldir
        ld a,20h
        ld (de),a
        inc de
        ld b,10
        xor a
fi1:    ld (de),a
        inc de
        djnz fi1
        push de
        dos 2Ch
        ld a,h                  ; hhhhhmmm mmmsssss
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        srl d
        ld e,a
        ld a,l
        or d
        ld l,a
        ld a,e
        add a,a
        add a,a
        add a,a
        or h
        ld h,a
        ex (sp),hl
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        push hl
        dos 2Ah
        ld bc,0-1980            ; yyyyyyym mmmddddd
        add hl,bc
        ld a,l
        add a,a
        ld h,a
        ld a,d
        rrca
        rrca
        rrca
        ld b,a
        and 0E0h
        or e
        ld l,a
        ld a,b
        and 1
        or h
        ld h,a
        ex (sp),hl
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld de,(start)
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ex (sp),hl              ; HL its clusters
        call tobytes
        ld b,h
        ld c,l
        pop hl
        ld (hl),c
        inc hl
        ld (hl),b
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        ret

; ============================ the sums ============================
totals: ld hl,(maxcl)
        dec hl
        push hl
        call prline
        call prt
        db " total disk space",13,10,0
        ld hl,(nbad)
        call ifline
        jp z,to1
        call prt
        db " in bad clusters",13,10,0
to1:    ld hl,(freed)
        call ifline
        jp z,to2
        call prt
        db " disk space ",0
        ld hl,m_freed
        call would
to2:    ld hl,(recov)
        call ifline
        jp z,to3
        call prt
        db " ",0
        ld hl,m_in
        call would
        ld hl,(nrecov)
        push hl
        call prnum0
        call prt
        db " recovered file",0
        pop hl
        call plural
        call crlf
to3:    ld hl,(still)
        call ifline
        jp z,to4
        ld hl,m_still
        ld a,(fix)
        or a
        jr nz,to3a
        ld hl,m_wstill
to3a:   call puts
to4:    ld hl,2                 ; what is free now
        ld bc,0
to5:    push hl
        call cell
        ld a,h
        or l
        pop hl
        jr nz,to6
        inc bc
to6:    call next
        jr c,to5
        ld (avail),bc
        pop hl                  ; the files have the rest
        ld de,(avail)
        call minus
        ld de,(nbad)
        call minus
        ld de,(recov)
        call minus
        ld de,(still)
        call minus
        ld de,(dclus)
        call minus
        ld de,(freed)
        ld a,(fix)
        or a
        call z,minus            ; (with /F they are free by now)
        ld de,(nfiles)
        ld a,d
        or e
        jp z,to7
        call prline
        call prt
        db " in ",0
        ld hl,(nfiles)
        push hl
        call prnum0
        call prt
        db " user file",0
        pop hl
        call plural
        call crlf
to7:    ld hl,(ndirs)
        ld a,h
        or l
        jp z,to9
        ld hl,(dclus)
        call prline
        call prt
        db " in ",0
        ld hl,(ndirs)
        push hl
        call prnum0
        pop hl
        call prt
        db " director",0
        dec hl
        ld a,h
        or l
        jp z,to8
        call prt
        db "ies",13,10,0
        jr to9
to8:    call prt
        db "y",13,10,0
to9:    ld hl,(avail)
        call prline
        call prt
        db " available disk space",13,10,13,10,0
        ret
minus:  or a
        sbc hl,de
        ret
m_still: db " still in lost clusters",13,10,0
m_wstill: db " would still be in lost clusters",13,10,0
m_freed: db 1,"freed",13,10,0
m_in:   db 1,"in ",0
; HL clusters in K, 8 places wide; ifline: Z and nothing when it is none
ifline: ld a,h
        or l
        ret z
        call prline
        or 1
        ret
prline: ld b,8
        jr prk1
prk:    ld b,0
prk1:   call inhalf
        push bc
        push af
        call prnum
        pop af
        pop bc
        jr nc,pk2
        call prt
        db ".5K",0
        ret
pk2:    ld a,'K'
        call putc
        ld a,b
        or a
        ret z
        ld a,(PARS+3)
        dec a
        ret nz
        call prt
        db "  ",0
        ret
; HL clusters as K: DE:HL, carry: and a half
inhalf: ld de,0
        ld a,(PARS+3)
ih1:    srl a
        jr c,ih2
        add hl,hl
        rl e
        jr ih1
ih2:    srl e
        rr h
        rr l
        ret
prnum0: ld b,0
        jp prnum16

        include "lib.asm"
        include "fat.asm"

CHKNAME: db "FILE0000CHK"
drv:    db 0
fix:    db 0
said:   db 0
headed: db 0
pass2:  db 0
crossed: db 0
nfiles: dw 0
ndirs:  dw 0
dclus:  dw 0
nlost:  dw 0
nchain: dw 0
nbad:   dw 0
recov:  dw 0
nrecov: dw 0
freed:  dw 0
still:  dw 0
XEND:
STATE   equ XEND
level   equ STATE+4096
cross   equ level+1
first   equ cross+1
own     equ first+2
start   equ own+2
at      equ start+2
avail   equ at+2
place   equ avail+2
fileno  equ place+2
maxcl   equ fileno+2
heap    equ maxcl+2
heaptop equ heap+2
PARS    equ heaptop+2
NBUF    equ PARS+32
XBUF    equ NBUF+12
FPATH   equ XBUF+64
DBUF    equ FPATH+500
FATB    equ DBUF+512
LV      equ FATB+FATMAX*512
ROOTB   equ LV
HEAP    equ LV+LEVELS*L_SIZE
