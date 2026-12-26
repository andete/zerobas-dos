; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: the files a command is given -- "spec [/options] + spec ..." -- and the walk through them
; (docs/command2/files.md). Included by shell.asm.

; the options, one bit each
O_H     equ 1                   ; hidden files too
O_P     equ 2                   ; pause at every full screen
O_A     equ 4                   ; text: up to a 1Ah
O_B     equ 8                   ; all bytes
O_V     equ 10h                 ; written and read back
O_T     equ 20h                 ; today's date
O_W     equ 40h                 ; names only
t_opts: db "HPABVTW"

; the option at HL (its /), one of (omask), as a bit in A and in (gopt) or (sopt)
getopt: inc hl
        ld a,(hl)
        call upper
        ld c,a
        ld de,t_opts
        ld b,1
go1:    ld a,(de)
        inc de
        cp c
        jr z,go2
        sla b
        jp p,go1
go3:    ld a,E_IOPT
        jp err
go2:    ld a,(omask)
        and b
        jr z,go3
        inc hl
        ld a,b
        cp O_P
        ret nz
        push hl
        call paging
        pop hl
        ld a,O_P
        ret
; /P: pauses from now on
paging: call scrsiz
        ld a,d
        or a
        ret z
        dec a
        ld (prows),a
        ld a,e
        ld (pcols),a
        xor a
        ld (pgcnt),a
        ld (pgcol),a
        ret
; D = rows, E = columns of where the output goes; 0 none
scrsiz: ld a,4
        ld b,1
        dos 4Bh
        ret

; the options at HL up to the next word: they hold for the whole command. HL at that word, A its first character
gopts:  call skpsep
        cp '/'
        ret nz
        call getopt
        ld b,a
        ld a,(gopt)
        or b
        ld (gopt),a
        jr gopts

; ---- the specs of the line at HL, options A allowed: into SPECS, each its options, its string and a 0, then FFh. HL
; at the next word, (nspec) how many ----
getspecs:
        ld (omask),a
        xor a
        ld (gopt),a
        ld (nspec),a
        call gopts
        ld de,SPECS
gs1:    push de
        call parsew             ; from HL to DE, B the flags, BC its length
        jr nz,gs2
        ld a,(hl)
        cp '+'                  ; an empty one, only in front of a +
        jr z,gs2
        pop de
        ld a,0FFh
        ld (de),a
        ld a,(nspec)
        or a
        ret z
        jp gsmiss
gs2:    pop de
        push de                 ; its options: known behind it
        inc de
        ld a,b
        or c
        jr z,gs3
        ldir
gs3:    xor a
        ld (de),a
        inc de
        ld (sopt),a
gs4:    call skpsep
        cp '/'
        jr nz,gs6
        push de
        call getopt
        pop de
        ld b,a
        and O_H+O_A+O_B
        jr z,gs5
        ld a,(sopt)
        or b
        ld (sopt),a
        jr gs4
gs5:    ld a,(gopt)
        or b
        ld (gopt),a
        jr gs4
gs6:    ld a,(sopt)
        ex (sp),hl
        ld (hl),a
        pop hl
        ld a,(nspec)
        inc a
        ld (nspec),a
        ld a,(hl)
        cp '+'
        jr z,gs7
        ld a,0FFh
        ld (de),a
        ret
gs7:    inc hl
        call skpsep
        or a
        jr nz,gs1
gsmiss: ld a,E_NOPAR
        jp err

; at least one
needspecs:
        call getspecs
        ld a,(nspec)
        or a
        jr z,gsmiss
        ret

; the path at HL: BC its length, Z: none; its flags in (sflag), its drive in (sdrv), its last item at (slast)
parsew: push hl
        ex de,hl
        ld b,0
        dos 5Bh
        ld a,b
        ld (sflag),a
        ld a,c
        ld (sdrv),a
        ld (slast),hl
        pop hl
        ex de,hl
        or a
        sbc hl,de
        ld b,h
        ld c,l
        ex de,hl
        ret

; the next word at HL into ARG: up to a separator. Z: none
getarg: call skpsep
        ld de,ARG
ga1:    ld a,(hl)
        ld (de),a
        or a
        jr z,ga2
        call issep
        jr z,ga2
        inc hl
        inc de
        jr ga1
ga2:    xor a
        ld (de),a
        ld a,(ARG)
        or a
        ret

; ---- every file of SPECS: the routine HL is called with the block FIB; it returns an error in A, shown as
; "NAME -- text", or 0. (dirs) not 0: directories, else files. A spec with none ends the command ----
foreach: ld (handler),hl
        ld hl,SPECS
fe1:    ld a,(hl)
        cp 0FFh
        ret z
        ld (sopt),a
        inc hl
        ld (spec),hl
        call strend
        push hl
        call ffirst
        or a
        jr nz,fenone
fe2:    ld hl,(handler)
        call jphl
        or a
        ld de,FIB
        call nz,nerr
        call fnext
        or a
        jr z,fe2
        pop hl
        jr fe1
fenone: cp E_NOFIL
        jp nz,err
        ld a,(dirs)
        or a
        ld a,E_NOFIL
        jp z,err
        ld a,E_NODIR
        jp err

; the first one of (spec); A the error. (swild): several can match; (sall): all names do
ffirst: ld hl,(spec)
        call parsew
        ld a,(sflag)
        and 20h
        ld (swild),a
        ld hl,NAME11
        ld de,(slast)
        dos 5Ch
        ld a,1
        ld (sall),a
        ld a,(sflag)
        and 58h
        jr z,ff2                ; no name: everything
        ld b,11
ff1:    ld a,(hl)
        inc hl
        cp '?'
        jr nz,ff1a
        djnz ff1
        jr ff3
ff1a:   xor a
        ld (sall),a
        jr ff3
ff2:    inc a
        ld (swild),a
ff3:    ld de,(spec)
        call search
        ret nz
        ld a,(dirs)
        ld b,a
        ld a,(swild)
        or b
        jr nz,filter
        ld a,(FIB+14)
        bit 4,a
        jr z,filter
        call descend            ; a directory: what is in it
        ret nz
        jr filter
fnext:  ld ix,FIB
        dos 41h
        or a
        ret nz
; whether the walk wants what was found; if not, the next
filter: ld a,(FIB+14)
        ld b,a
        bit 1,b
        jr z,fi1
        ld a,(sopt)
        ld c,a
        ld a,(gopt)
        or c
        and O_H
        jr z,fnext
fi1:    ld a,(dirs)
        or a
        ld a,b
        jr nz,fi2
        and 10h
        jr nz,fnext
        ret
fi2:    and 10h
        jr z,fnext
        ld a,(FIB+1)            ; not . and ..
        cp '.'
        jr z,fnext
        xor a
        ret
; the block FIB is a directory: the first entry in it
descend: ld a,1
        ld (sall),a
        ld (swild),a
        ld hl,zero
        ld de,FIB
search: ld ix,FIB
        ld b,12h                ; hidden ones and directories; never a system file, /H or not
        dos 40h
        or a
        ret

; Z: this file's data ends at a 1Ah; (sopt) before (gopt), O_B before O_A; C: what holds without an option
isascii: ld a,(sopt)
isasc1: and O_A+O_B
        jr nz,ia1
        ld a,(gopt)
        and O_A+O_B
        jr nz,ia1
        ld a,c
ia1:    and O_B
        ret
