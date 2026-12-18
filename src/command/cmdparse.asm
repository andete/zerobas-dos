; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The command line's parse (docs/interface/program-environment.md, "The FCBs and the tail"): the command's name, the
; tail at $0080, the first two parameters as FCBs at $005C / $006C. Included by shell.asm.

; skipsp: HL past spaces and tabs
skipsp: ld a,(hl)
        cp ' '
        jr z,skp1
        cp 9
        ret nz
skp1:   inc hl
        jr skipsp

; issep: Z if A separates parameters: space, ',', ';', '=', '+', or any control character (tab; CR, the line's end;
; ^B, ^\, ^_ ... end a word too, but skipsp skips only space and tab: a name or a parameter that starts with one is
; empty -- the line does nothing, DIR lists every file: m3_ctlname_20261216.out)
issep:  cp ' '+1
        jr nc,iss1
        cp a                    ; Z
        ret
iss1:   cp ','
        ret z
        cp ';'
        ret z
        cp '='
        ret z
        cp '+'
        ret

; isterm: Z if A ends a name or an extension: a separator, '/', '.'
isterm: call issep
        ret z
        cp '/'
        ret z
        cp '.'
        ret

; wordend: HL past the command's name -- it ends at a separator or '/' (ARGS,X and ARGS/SW keep ',' and '/' in the
; tail: program-environment.md)
wordend:
        ld a,(hl)
        call issep
        ret z
        cp '/'
        ret z
        inc hl
        jr wordend

; upcase: A upper-cased
upcase: cp 'a'
        ret c
        cp 'z'+1
        ret nc
        sub 20h
        ret

; settail: $0080 = the length, then the line from tailpos to its CR as typed, then CR
settail:                        ; (HL = tailpos: docmd's)
        ld de,TAIL+1
        ld b,0
stl1:   ld a,(hl)
        ld (de),a
        cp 13
        jr z,stl2
        inc hl
        inc de
        inc b
        ld a,b
        cp 127
        jr c,stl1
        ld a,13
        ld (de),a
stl2:   ld a,b
        ld (TAIL),a
        ret

; setfcbs: $005C-$007C cleared (blank names), then the first two parameters of the tail parsed into $005C, $006C;
; a '"' as the first parameter leaves both blank (program-environment.md)
setfcbs:
        ld de,FCB1
        call fcbclr             ; DE = FCB1+16: FCB2
        call fcbclr             ; DE = FCB1+32, A = 0
        ld (de),a
        ld hl,(tailpos)
        call skipargs           ; (A = the character at HL)
        cp '"'
        ret z
        ld de,FCB1
        call pfcbx
        ld de,FCB2
        jr pfcbx

; fcbclr: the FCB at DE: drive 0, name and extension blank, +12..+15 zero
fcbclr: xor a
        ld (de),a
        inc de
        ld b,11
        ld a,' '
fcl1:   ld (de),a
        inc de
        djnz fcl1
        xor a
        ld b,4
fcl2:   ld (de),a
        inc de
        djnz fcl2
        ret

; skipargs: HL past separators; a '/' is skipped with the character after it (/SW gives W: program-environment.md);
; a control character other than tab is not skipped: the parameter there is empty (m3_ctlname: DIR^AT1.TXT lists all)
skipargs:
        ld a,(hl)
        cp 13
        ret z
        cp '/'
        jr z,ska2
        cp 9
        jr z,ska1
        cp ' '
        ret c
        call issep
        ret nz
ska1:   inc hl
        jr skipargs
ska2:   inc hl
        ld a,(hl)
        cp 13
        ret z
        jr ska1

; pfcbx: skip separators, then parse one parameter into the FCB at DE (already cleared); HL past it
pfcbx:  call skipargs
        cp 13
        ret z
        ; fall into pfcb

; pfcb: a name at HL into the FCB at DE: an optional drive ("A:" 1, "B:" 2, a drive past SELDSK's count FFh --
; drvok, m2_seldsk_20261215.out; no LOGIN call, shell.md),
; upper-cased, cut to 8.3, '*' filling the rest of its field with '?'; HL past it (a second '.' ends it)
pfcb:   push de
        call fcbclr
        pop de
        inc hl
        ld a,(hl)
        dec hl
        cp ':'
        jr nz,pf2
        ld a,(hl)
        call upcase
        sub 'A'
        jr c,pf0
        cp 8
        jr nc,pf0
        push de
        ld e,a
        call drvok              ; (HL kept)
        ld a,e
        pop de
        jr c,pf0
        inc a                   ; 1 = A:
        jr pf1
pf0:    ld a,0FFh
pf1:    ld (de),a
        inc hl
        inc hl
pf2:    push de
        inc de
        ld b,8
        call pfield
        pop de
        ld a,(hl)
        cp '.'
        ret nz
        inc hl
        ex de,hl
        ld bc,9
        add hl,bc
        ex de,hl
        ld b,3                  ; on into pfield (DE past the FCB's extension then: every caller sets it again)

; pfield: up to B characters at HL into DE until a terminator; '*' fills the rest with '?'; characters past the field
; are skipped up to the terminator
pfield: ld a,(hl)
        call isterm
        ret z
        cp '*'
        jr z,pfd2
        inc hl
        inc b
        dec b
        jr z,pfield             ; the field is full: skip
        call upcase
        ld (de),a
        inc de
        dec b
        jr pfield
pfd2:   inc hl
        ld a,b
        or a
        jr z,pfield
        ld a,'?'
pfd3:   ld (de),a
        inc de
        djnz pfd3
        jr pfield

; getword: the command's name (cmdpos..tailpos) upper-cased into cmdword, 0-ended (at most 12 characters kept);
; B = the number kept
getword:
        ld hl,(tailpos)
        ld de,(cmdpos)
        or a
        sbc hl,de               ; the name's length
        ld a,h
        or a
        jr nz,gw0
        ld a,l
        cp 13
        jr c,gw1
gw0:    ld a,12
gw1:    ld b,a
        ld c,a
        ex de,hl                ; HL = the name
        ld de,cmdword
        or a
        jr z,gw3
gw2:    ld a,(hl)
        call upcase
        ld (de),a
        inc hl
        inc de
        djnz gw2
gw3:    xor a
        ld (de),a
        ld b,c
        ret
