; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; XDIR, XCOPY and UNDEL: a file specification, as a directory (BASE) and what is wanted in it (PAT)

; the specification at HL: SPEC, its flags in (pflag); HL behind it
getspec: ld de,SPEC
gsp0:   push de
        push hl
        ex de,hl
        ld b,0
        dos 5Bh
        ld a,b
        ld (pflag),a
        pop hl
        ex de,hl                ; HL its end, DE its start
        push hl
        or a
        sbc hl,de
        ld b,h
        ld c,l
        pop hl
        ex (sp),hl              ; HL where to, its end kept
        ex de,hl
        ld a,b
        or c
        jr z,gsp1
        ldir
gsp1:   xor a
        ld (de),a
        pop hl
        ret

; SPEC as a directory, BASE, and what is wanted in it, PAT: "" everything
split:  ld a,(pflag)
        and 58h                 ; a name, or . or ..
        jr z,sp8
        and 40h
        jr nz,sp6
        ld a,(pflag)
        and 20h
        jr nz,sp1               ; wildcards
        ld de,SPEC
        ld hl,SPEC
        ld b,16h
        ld ix,FFIB
        dos 40h
        or a
        jr nz,sp1
        ld a,(FFIB+14)
        rla
        jr c,sp1
        and 20h
        jr nz,sp6               ; a directory: all that is in it
sp1:    ld hl,SPEC
        ld de,SPEC
        ld bc,0
sp2:    ld a,(hl)               ; DE behind the last \ or :
        inc hl
        or a
        jr z,sp4
        cp 5Ch
        jr z,sp3
        cp ':'
        jr nz,sp2
sp3:    ld d,h
        ld e,l
        jr sp2
sp4:    push de
        ld hl,SPEC
        ex de,hl
        or a
        sbc hl,de
        ld b,h
        ld c,l
        ex de,hl
        ld de,BASE
        ld a,b
        or c
        jr z,sp5
        ldir
sp5:    xor a
        ld (de),a
        pop hl
        ld de,PAT
        jp strcpy
sp6:    ld hl,SPEC
        ld de,BASE
        call strcpy
        dec de                  ; its 0; is a \ needed?
        dec de
        ld a,(de)
        inc de
        cp 5Ch
        jr z,sp9
        ld a,5Ch
        ld (de),a
        inc de
        xor a
        ld (de),a
        jr sp9
sp8:    ld hl,SPEC
        ld de,BASE
        call strcpy
sp9:    xor a
        ld (PAT),a
        ret
; HL to DE with its 0; DE behind that
strcpy: ld a,(hl)
        ld (de),a
        inc hl
        inc de
        or a
        jr nz,strcpy
        ret

; the path of BASE from the root, no drive and no \ in front, into FPATH; A the error of looking there
basepath: ld hl,anyn
        ld ix,FFIB
        xor a
        ld (level),a
        call wfirst
        push af
        ld de,FPATH
        dos 5Eh                 ; HL at its last item
        ld de,FPATH
        or a
        sbc hl,de
        add hl,de
        jr z,bp1
        dec hl
bp1:    ld (hl),0
        pop af
        cp E_NOFIL
        jr nz,bp2
        xor a
bp2:    or a
        ret

; the first of (HL) in the directory we are in, into the block IX. A the error
wfirst: ld a,(level)
        or a
        jr z,wf1
        push ix
        push hl
        dec a
        call fibat
        ex de,hl
        pop hl
        pop ix
        jr wf2
wf1:    push hl
        ld hl,BASE
        ld de,PBUF
        call strcpy
        dec de
        pop hl
        call strcpy
        ld de,PBUF
wf2:    ld b,16h
        dos 40h
        or a
        ret
fibat:  ld hl,FIBS
fa1:    ld de,64
        inc a
fa2:    dec a
        ret z
        add hl,de
        jr fa2
anyn:   db 0
