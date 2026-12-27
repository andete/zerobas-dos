; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; DISKCOPY [d: [d:]] [/X]: every sector of a disk onto another of the same format (docs/command2/utilities.md)
;
; The target keeps its boot sector, and so its own volume id: the kernel knows a disk by that. Only the byte that says that
; UNDEL can find something goes along [M dos2del].

        include "../inc/tools2.inc"
SMALL   equ 0
        org 100h
        ld hl,(6)               ; whole sectors between us and our stack
        ld de,0-BUF-400h
        add hl,de
        srl h
        ld a,h
        ld (nsec),a
        call tail
        jr z,d3
        cp '/'
        jr z,d1
        call drive
        jr c,bad
        ld (from),a
        call skpsep
        jr z,d3
        cp '/'
        jr z,d1
        call drive
        jr c,bad
        ld (to),a
d1:     call skpsep
        jr z,d3
        cp '/'
        jr nz,bad
        inc hl
        ld a,(hl)
        inc hl
        call upper
        cp 'X'
        ld a,E_IOPT
        jp nz,argerr
        ld (quiet),a
        jr d1
bad:    ld a,E_IPARM
        jp argerr

d3:     ld a,(from)
        or a
        jr nz,d4
        ld hl,t_src
        call askdrv
        ld (from),a
        ld hl,t_tgt
        call askdrv
        ld (to),a
d4:     ld a,(to)
        or a
        call z,curdrv
        ld (to),a
        ld hl,from
        cp (hl)
        jr nz,again
        ld hl,t_self
        jr saybad

again:  ld a,(quiet)
        or a
        jr nz,d5
        call crlf
        call prt
        db "Insert source disk in drive ",0
        ld a,(from)
        call dname
        call prt
        db "Insert target disk in drive ",0
        ld a,(to)
        call dname
        call anykey
d5:     ld a,(from)
        ld de,PARS
        call dparm
        ld a,(to)
        ld de,PART
        call dparm
        ld hl,PARS+1            ; everything that says how the disk is laid out
        ld de,PART+1
        ld b,18
d6:     ld a,(de)
        inc de
        cp (hl)
        inc hl
        jr nz,d7
        djnz d6
        jr d8
d7:     ld hl,t_inc
saybad: call crlf
        call puts
        call crlf
        xor a
        jp err

d8:     call forget
        ld hl,1                 ; the boot sector stays
        ld (sect),hl
d9:     ld hl,(PARS+9)
        ld de,(sect)
        or a
        sbc hl,de
        jr z,d12
        ld a,h
        or a
        jr nz,d10
        ld a,(nsec)
        cp l
        jr c,d10
        ld a,l
        jr d11
d10:    ld a,(nsec)
d11:    ld (some),a
        ld de,BUF
        dos 1Ah
        ld a,(from)
        call regs
        dos 2Fh
        or a
        jp nz,err
        ld a,(to)
        call regs
        dos 30h
        or a
        jp nz,err
        ld hl,(sect)
        ld a,(some)
        ld e,a
        ld d,0
        add hl,de
        ld (sect),hl
        jr d9
; what UNDEL can do goes along, where both disks have a volume id
d12:    ld a,(PARS+20)
        inc a
        jr z,d14
        ld a,(PART+20)
        inc a
        jr z,d14
        ld de,BUF
        dos 1Ah
        ld hl,0
        ld (sect),hl
        ld a,1
        ld (some),a
        ld a,(to)
        call regs
        dos 2Fh
        or a
        jp nz,err
        ld hl,BUF+20h
        ld de,t_vol
        ld b,6
d13:    ld a,(de)
        cp (hl)
        jr nz,d14
        inc hl
        inc de
        djnz d13
        ld a,(PARS+19)
        cp (hl)
        jr z,d14
        ld (hl),a
        ld a,(to)
        call regs
        dos 30h
        or a
        jp nz,err
d14:    call forget
        call prt
        db 13,10,"Diskcopy finished ok",13,10,0
        ld a,(quiet)
        or a
        jr nz,d15
        ld hl,t_more
        call askyn
        jp z,again
d15:    call crlf
        xor a
        jp err

; the kernel's buffers: written, and empty
forget: ld b,0FFh
        ld d,b
        dos 5Fh
        ret
; H, L, DE for a sector call on drive A
regs:   dec a
        ld l,a
        ld a,(some)
        ld h,a
        ld de,(sect)
        ret
dparm:  ld l,a
        dos 31h
        or a
        ret z
        jp err
dname:  add a,'A'-1
        call putc
        ld a,':'
        call putc
        jp crlf
; a drive's letter, after the text HL
askdrv: push hl
        call puts
        call key
        pop hl
        sub 'A'
        cp 26
        jr nc,askdrv
        inc a
        ret

t_src:  db "Source drive? ",0
t_tgt:  db "Target drive? ",0
t_self: db "*** Can't copy disk onto itself",0
t_inc:  db "*** The two disks are incompatible with each other",0
t_more: call prt
        db "Copy more disks",0
        ret
t_vol:  db "VOL_ID"

        include "lib.asm"

from:   db 0
to:     db 0
quiet:  db 0
XEND:
nsec    equ XEND
sect    equ nsec+1
some    equ sect+2
PARS    equ some+1
PART    equ PARS+32
NBUF    equ PART+32
XBUF    equ NBUF+12
BUF     equ (XBUF+64+511)/512*512
