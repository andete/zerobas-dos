; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: SET and PATH (docs/command2/environment.md). Included by shell.asm.

c_set:  call skpsep
        ld a,(hl)
        or a
        jr nz,se10
        ld de,1                 ; all of them
sl1:    push de
        ld hl,PBUF
        ld b,255
        dos 6Dh
        ld hl,PBUF
        ld a,(hl)
        or a
        pop de
        ret z
        inc de
        push de
        push hl
        call puts
        ld a,'='
        call putc
        pop hl
        call getenv
        call ec1
        pop de
        jr sl1
se10:   ld de,PBUF              ; the name
se11:   ld a,(hl)
        ld (de),a
        or a
        jr z,se12
        call issep
        jr z,se12
        inc hl
        inc de
        jr se11
se12:   xor a
        ld (de),a
        call skpbl
        ld a,(hl)
        or a
        jr z,se13
        call skpsep             ; the value; none after a separator: the item goes
        ex de,hl
        ld hl,PBUF
        call setenv
        ret z
        jp err
se13:   ld hl,PBUF
        ld de,ENVV
        ld b,255
        dos 6Bh
        or a
        jp nz,err
        ld hl,ENVV
pr_nz:  ld a,(hl)
        or a
        ret z
        jp ec1

; PATH [+|-] [path ...]. The item is "; path; path": the current directory comes first
c_path: ld a,(hl)
        or a
        jr nz,pa1
pa0:    ld hl,n_path
        call getenv
        jr pr_nz
pa1:    call skpsep
        ld a,(hl)
        or a
        jr z,pa0                ; separators only
        cp '+'
        jr z,pa2
        cp '-'
        jr z,pa2
        ld de,';'               ; (E, and a 0)
        ld (ENVV),de
        xor a
        jr pa3
pa2:    inc hl
        push af
        push hl
        ld hl,n_path
        call getenv
        pop hl
        pop af
pa3:    ld (sign),a
pa4:    call skpsep
        ld a,(hl)
        or a
        jr z,pa9
        ld de,PBUF              ; one path, in capitals
        xor a
        ld (kflag),a
pa5:    ld a,(hl)
        or a
        jr z,pa6
        call issep
        jr z,pa6
        push hl
        push de
        call chkchr
        pop de
        pop hl
        ld a,(chr)
        ld (de),a
        inc hl
        inc de
        jr pa5
pa6:    xor a
        ld (de),a
        push hl
        call pathdel
        jr z,pa7
        ld a,(sign)
        cp '-'
        ld a,E_IPATH
        jp z,err
pa7:    ld a,(sign)
        cp '-'
        jr z,pa8
        ld hl,ENVV              ; at the end
        call strend
        dec hl
        ex de,hl
        ld a,e
        cp ENVV and 255
        jr nz,pa7a
        ld a,d
        cp ENVV/256
pa7a:   ld hl,t_semi
        jr z,pa7b
        push de
        dec de
        ld a,(de)
        pop de
        cp ';'
        jr nz,pa7b
        inc hl
pa7b:   call pathcat
        ld hl,PBUF
        call pathcat
pa8:    pop hl
        jr pa4
pa9:    ld hl,n_path
        ld de,ENVV
        call setenv
        ret z
        jp err
; the string at HL to DE in ENVV, which holds 255
pathcat: ld a,(hl)
        ld (de),a
        or a
        ret z
        inc hl
        inc de
        push hl
        ld hl,ENVV+255
        or a
        sbc hl,de
        pop hl
        jr nz,pathcat
        ld a,0BFh               ; "Environment string too long"
        jp err

; the path in PBUF out of the list in ENVV; NZ: it is not in it
pathdel: ld hl,ENVV
pd1:    ld (tptr),hl            ; from here on it goes, with its separators in front
        call skpsep
        ld a,(hl)
        or a
        jr nz,pd2
        inc a
        ret
pd2:    ld de,PBUF
pd3:    ld a,(de)
        or a
        jr z,pd5
        call upper
        ld c,a
        ld a,(hl)
        call upper
        cp c
        jr nz,pd4
        inc hl
        inc de
        jr pd3
pd5:    ld a,(hl)
        or a
        jr z,pd6
        call issep
        jr z,pd6
pd4:    ld a,(hl)               ; another one: to its end
        or a
        jr z,pd1
        call issep
        jr z,pd1
        inc hl
        jr pd4
pd6:    ld de,(tptr)
        call strcpy
        xor a
        ret
t_semi: db "; ",0
