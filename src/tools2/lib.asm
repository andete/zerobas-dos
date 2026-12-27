; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The MSX-DOS 2 tools (docs/tools2-build.md): what XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK and UNDEL share -- output,
; questions, the command line; with SMALL = 1 without numbers, error texts and Y/N questions (KMODE). Every call is a published one (Function Specification). Included by each, behind its code.

; A to the output; all registers kept
putc:   push af
        push bc
        push de
        push hl
        ld e,a
        dos 2
        pop hl
        pop de
        pop bc
        pop af
        ret
crlf:   ld a,13
        call putc
        ld a,10
        jr putc
puts:   ld a,(hl)
        or a
        ret z
        call putc
        inc hl
        jr puts
; the string behind the call
prt:    ex (sp),hl
        push af
        call puts
        pop af
        inc hl
        ex (sp),hl
        ret
        if SMALL = 0
; B blanks, 0 none
blanks: inc b
bl1:    dec b
        ret z
        ld a,' '
        call putc
        jr bl1
; HL, or DE:HL, at least B places wide
prnum16: ld de,0
prnum:  push ix
        ld ix,NBUF+11
        ld (ix+0),0
        ld c,0
pn1:    push bc
        ld b,32                 ; DE:HL / 10, A the rest
        xor a
pn2:    add hl,hl
        ex de,hl
        adc hl,hl
        ex de,hl
        rla
        cp 10
        jr c,pn3
        sub 10
        inc l
pn3:    djnz pn2
        pop bc
        add a,'0'
        dec ix
        ld (ix+0),a
        inc c
        ld a,d
        or e
        or h
        or l
        jr nz,pn1
        ld a,b
        sub c
        jr nc,pn4
        xor a
pn4:    ld b,a
        call blanks
        push ix
        pop hl
        pop ix
        jp puts
; "s" unless HL is 1
plural: ld a,h
        or a
        jr nz,pl1
        ld a,l
        dec a
        ret z
pl1:    ld a,'s'
        jp putc
        endif

; an error in the command line: a line more
argerr: push af
        call crlf
        pop af
; the end: with error A, whose text COMMAND2.COM prints; 0 none
err:    ld b,a
        dos 62h
        if SMALL = 0
; " -- text" of error A
prexpl: push af
        call prt
        db " -- ",0
        pop af
        ld b,a
        ld de,XBUF
        dos 66h
        ld hl,XBUF
        jp puts
        endif

        if SMALL = 0
; a key, shown, as a capital in A; a new line behind it
key:    ld a,(oldkey)
        or a
        jr nz,keynow
        dos 0Bh                 ; keys typed before the question do not answer it
        or a
        jr z,keynow
        dos 8
        jr key
keynow: dos 8
        push af
        cp ' '                  ; (a RETURN: just the new line)
        call nc,putc
        call crlf
        pop af
        endif
; A as a capital
upper:  cp 'a'
        ret c
        cp 'z'+1
        ret nc
        sub 32
        ret
        if SMALL = 0
oldkey: db 0                    ; not 0: they do
        endif
        if SMALL = 0
; the question that the routine HL prints, until Y or N: Z for Y
askyn:  push hl
        call jphl
        call prt
        db " (Y/N)? ",0
        call key
        pop hl
        cp 'Y'
        ret z
        cp 'N'
        jr nz,askyn
        or a
        ret
jphl:   jp (hl)
        endif
        if SMALL = 0
anykey: call prt
        db "Press any key to continue... ",0
        jr key
        endif

; ---- the command line ----
; HL at its text, a 0 behind it
tail:   ld hl,80h
        ld e,(hl)
        ld d,0
        inc hl
        push hl
        add hl,de
        ld (hl),0
        pop hl
; HL past the separators, A what is there; Z: the end
skpsep: ld a,(hl)
        or a
        ret z
        call issep
        ret nz
        inc hl
        jr skpsep
issep:  cp ' '
        ret z
        cp 9
        ret z
        cp ','
        ret z
        cp ';'
        ret z
        cp '='
        ret
; A drive and nothing more at HL: its number, 1 up, in A, HL behind it; carry: it is not one
drive:  ld a,(hl)
        call upper
        sub 'A'
        ret c
        cp 26
        ccf
        ret c
        inc a
        ld b,a
        inc hl
        ld a,(hl)
        cp ':'
        scf
        ret nz
        inc hl
        ld a,(hl)
        or a
        jr z,dv1
        cp '/'
        jr z,dv1
        call issep
        scf
        ret nz
dv1:    ld a,b
        or a
        ret
curdrv: dos 19h
        inc a
        ret
