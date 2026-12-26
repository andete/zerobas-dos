; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; XDIR and XCOPY: the walk through a directory and those in it. In each: the files that match first,
; then every directory. The program has onfile (the block FFIB), ondir (a directory, its block at IX, its path in FPATH; NZ: do
; not go into it) and onup (out of it again).

LEVELS  equ 32                  ; a path has 63 characters at most

walk:   xor a
        ld (level),a
wkdir:  ld hl,PAT
        ld ix,FFIB
        call wfirst
wk2:    jr nz,wk4
        ld a,(FFIB+14)
        ld b,a
        rla
        jr c,wk2a               ; a device
        bit 4,b
        jr nz,wk3
        call visible
        jr nz,wk3
wk2a:   call onfile
wk3:    ld ix,FFIB
        dos 41h
        or a
        jr wk2
wk4:    cp E_NOFIL
        jp nz,err
        ld a,(deep)
        or a
        ret z
        call lvfib
        ld hl,anyn
        call wfirst
wk5:    jr nz,wk9
        call lvfib
        ld b,(ix+14)
        bit 7,b
        jr nz,wk8
        bit 4,b
        jr z,wk8
        ld a,(ix+1)
        cp '.'
        jr z,wk8
        call visible
        jr nz,wk8
        ld a,(level)
        cp LEVELS-1
        jr z,wk8
        call addpath
        call ondir
        jr nz,wk7
        ld hl,level
        inc (hl)
        call wkdir
        ld hl,level
        dec (hl)
        call onup
wk7:    ld hl,FPATH             ; its path without its last name
        ld d,h
        ld e,l
wk7a:   ld a,(hl)
        or a
        jr z,wk7c
        cp 5Ch
        jr nz,wk7b
        ld d,h
        ld e,l
wk7b:   inc hl
        jr wk7a
wk7c:   ld (de),a
wk8:    call lvfib
        dos 41h
        or a
        jr wk5
wk9:    cp E_NOFIL
        jp nz,err
        ret

; IX the block of this level's walk
lvfib:  ld a,(level)
        call fibat
        push hl
        pop ix
        ret
; B an attribute. Z: to be seen
visible: ld a,(hidden)
        or a
        jr nz,vi1
        ld a,b
        and 02h
        ret
vi1:    xor a
        ret
; the name of the block IX behind FPATH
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
        push ix
        pop hl
        inc hl
        jp strcpy
; three blanks a level
indent: ld a,(level)
        ld b,a
        add a,a
        add a,b
        ld b,a
        jp blanks
