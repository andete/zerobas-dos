; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Output and numbers. Included by shell.asm. A BDOS call keeps no register, so these keep theirs where they say.

; pfiles: "N file" and an 's' unless N (HL) is 1, right-aligned in 8 columns (DIR, COPY)
pfiles: push hl
        ld b,8
        call dec16
        ld de,t_file
        call prs
        pop hl
        dec hl
        ld a,h
        or l
        ret z
        ld a,'s'
        ; fall into pch

; pch: print A (BC, DE, HL kept)
pch:    push hl
        push de
        push bc
        ld e,a
        ld (outf),a             ; printed (any character is non-zero but NUL, which is never printed)
        ld c,F_CONOUT
        call BDOS
        pop bc
        pop de
        pop hl
        ret

; prs: print the '$'-ended text at DE (BC, HL kept)
prs:    push hl
        push bc
        push af
        ld a,d                  ; printed (D: the text's page, never 0)
        ld (outf),a
        pop af
        ld c,F_STROUT
        call BDOS
        pop bc
        pop hl
        ret

; newl: end the row unless the cursor is already at the start of one (a row exactly the line width wraps by itself:
; DIR's 29-character rows on the CF-3300; m2_dirp_20261215.out)
newl:   ld a,(CSRX)
        dec a
        ret z
        jr crlf

; rowend: DIR's row end as COMMAND.COM 1.11: at a row's start (the row wrapped by itself) the cursor up first --
; ESC A by DIRIO, 06h -- then CR LF in any case (D-CMD111; 1.08: newl)
rowend: ld a,(CSRX)
        dec a
        jr nz,crlf
        ld a,'A'
        call esc2
        ; fall into crlf

crlf:   ld a,13
        call pch
        ld a,10
        jr pch

pspace: ld a,' '
        jr pch

; pname: the 8 + 3 characters of a name at HL, a space between; HL past them
pname:  ld b,8
        call pstrn
        call pspace
        ld b,3
        ; fall into pstrn

; pstrn: print B characters from HL; HL past them
pstrn:  ld a,(hl)
        call pch
        inc hl
        djnz pstrn
        ret

; pnum2: A (0-99) as two digits, the tens digit C when it is 0 (' ' or '0'); B used
pnum2:  ld b,'0'-1
pn1:    inc b
        sub 10
        jr nc,pn1
        add a,10+'0'
        push af
        ld a,b
        cp '0'
        jr nz,pn2
        ld a,c
pn2:    call pch
        pop af
        jr pch

; dec16: HL in decimal, right-aligned in B columns (no padding when it is wider)
dec16:  ld (num32),hl
        ld hl,0
        ld (num32+2),hl
        ; fall into dec32

; dec32: the 32-bit num32 in decimal, right-aligned in B columns; num32 is used up
dec32:  push bc
        ld de,numbuf
        ld c,0
dc1:    push bc
        call div10              ; (DE kept)
        pop bc
        add a,'0'
        ld (de),a
        inc de
        inc c
        ld hl,(num32)
        ld a,h
        or l
        ld hl,(num32+2)
        or h
        or l
        jr nz,dc1
        pop af                  ; A = the width (pushed as B)
        sub c
        jr c,dc3
        jr z,dc3
        ld b,a
dc2:    call pspace
        djnz dc2
dc3:    ld b,c
dc4:    dec de
        ld a,(de)
        call pch
        djnz dc4
        ret

; dsearch: SFIRST / SNEXT (C) for dirfcb, the DMA set to dta first, as Microsoft's DIR and COPY (their calls)
dsearch:
        push bc
        ld de,dta
        ld c,F_SETDTA
        call BDOS
        pop bc
        ld de,dirfcb
        jp BDOS

; div10: num32 divided by 10 in place; A = the remainder
div10:  ld hl,num32+3
        ld b,4
        xor a
dv1:    ld c,(hl)
        push bc
        ld b,8
dv2:    sla c
        rla
        cp 10
        jr c,dv3
        sub 10
        inc c
dv3:    djnz dv2
        ld (hl),c
        dec hl
        pop bc
        djnz dv1
        ret

; mul16: num32 = HL x DE (HL a cluster count: by repeated addition)
mul16:  ld b,h
        ld c,l
        ld hl,0
        ld (num32),hl
        ld (num32+2),hl
ml1:    ld a,b
        or c
        ret z
        ld hl,(num32)
        add hl,de
        ld (num32),hl
        jr nc,ml2
        ld hl,(num32+2)
        inc hl
        ld (num32+2),hl
ml2:    dec bc
        jr ml1
