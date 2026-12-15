; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; TYPE, DEL / ERASE, REN / RENAME (docs/command/TYPE.md, DEL.md, REN.md) and, until slice 3, a plain COPY of one file
; to another name (COPY.md's first row). Included by shell.asm. The names come parsed in the default FCBs: $005C
; the first parameter, $006C the second (program-environment.md).

; ---- TYPE: the file's bytes up to a Ctrl-Z or its end ---------------------------------------------------------------
type:   call opensrc
        jp z,nofile
typ1:   call rdblk              ; HL bytes at dta, Z at the end
        ret z
        ld b,l
        ld hl,dta
typ2:   ld a,(hl)
        cp 1Ah
        ret z
        push hl
        push bc
        ld e,a
        ld c,F_CONOUT           ; the console's own handling of tabs and control characters (TYPE.md)
        call BDOS
        pop bc
        pop hl
        inc hl
        djnz typ2
        jr typ1

; opensrc: the first parameter into srcfcb and opened (the first match of a wildcard: TYPE.md), read one byte at a
; time from record 0. NZ if open
opensrc:
        ld hl,FCB1
        ld de,srcfcb
        call fcbcopy
        ld a,(srcfcb+1)
        cp ' '
        ret z                   ; no name
        ld de,srcfcb
        ld c,F_FOPEN
        call BDOS
        inc a
        ret z
        ld hl,1
        ld (srcfcb+14),hl       ; the record size: 1
        dec l
        ld (srcfcb+33),hl       ; the random record: 0
        ld (srcfcb+35),hl
        inc a                   ; NZ
        ret

; rdblk: up to 128 bytes of srcfcb into dta; HL = how many, Z if none
rdblk:  ld de,dta
        ld c,F_SETDTA
        call BDOS
        ld de,srcfcb
        ld hl,128
        ld c,F_RDBLK
        call BDOS
        ld a,h
        or l
        ret

; fcbcopy: the drive, name and extension (12 bytes) from HL to DE, the rest of the 37 bytes 0
fcbcopy:
        ld bc,12
        ldir
        ld b,25
        xor a
fcc1:   ld (de),a
        inc de
        djnz fcc1
        ret

nofile: ld de,t_nofile
        jp prs

; ---- DEL / ERASE: every match; *.* asks first --------------------------------------------------------------------
del:    ld a,(FCB1+1)
        cp ' '
        jr z,nofile
        ld hl,FCB1+1            ; all eleven '?': the question (DEL.md)
        ld b,11
del1:   ld a,(hl)
        inc hl
        cp '?'
        jr nz,del3
        djnz del1
del2:   ld de,t_sure            ; "Are you sure (Y/N)? ", one key echoed, CR LF; asked again until Y or N
        call prs
        ld c,F_CONIN
        call BDOS
        call upcase
        push af
        call crlf
        pop af
        cp 'N'
        ret z
        cp 'Y'
        jr nz,del2
del3:   ld hl,FCB1
        ld de,srcfcb
        call fcbcopy
        ld de,srcfcb
        ld c,F_FDEL
        call BDOS
        inc a
        jr z,nofile
        ret

; ---- REN / RENAME: the old name at +1, the new at +17 -- $005C and $006C as they lie (CP/M's layout) ---------------
ren:    ld a,(FCB1+1)
        cp ' '
        jr z,renerr
        ld a,(FCB2+1)
        cp ' '
        jr z,renerr
        ld hl,FCB1
        ld de,srcfcb
        ld bc,28
        ldir
        ld de,srcfcb
        ld c,F_FREN
        call BDOS
        inc a
        ret nz
renerr: ld de,t_renerr
        jp prs

; ---- COPY, plain: one file to another name, its date and time kept (COPY.md; the rest in slice 3) -----------------
copy:   call opensrc
        jp z,nofile
        ld hl,FCB2
        ld de,dstfcb
        call fcbcopy
        ld a,(dstfcb+1)         ; no target: not yet (slice 3)
        cp ' '
        jp z,badcmd
        ld de,dstfcb
        ld c,F_FMAKE
        call BDOS
        inc a
        jr z,cperr
        ld hl,1
        ld (dstfcb+14),hl
        dec l
        ld (dstfcb+33),hl
        ld (dstfcb+35),hl
cp1:    call rdblk
        jr z,cp2
        ld de,dstfcb
        ld c,F_WRBLK
        call BDOS
        jr cp1
cp2:    ld hl,(srcfcb+20)       ; the source's date and time onto the target (one file to one: COPY.md)
        ld (dstfcb+20),hl
        ld hl,(srcfcb+22)
        ld (dstfcb+22),hl
        ld de,dstfcb
        ld c,F_FCLOSE
        call BDOS
        ld hl,1
        ld b,8
        call dec16
        ld de,t_copied
        call prs
        jp crlf
cperr:  ld de,t_badcmd
        jp prs

t_sure:   db "Are you sure (Y/N)? $"
t_renerr: db "Rename error", 13, 10, "$"
t_copied: db " file copied$"
