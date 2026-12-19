; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; TYPE, DEL / ERASE, REN / RENAME (docs/command/TYPE.md, DEL.md, REN.md; COPY: cmdcopy.asm). Included by shell.asm.
; The names come parsed in the default FCBs: $005C the first parameter, $006C the second (program-environment.md).

; ---- TYPE: the file's bytes up to a Ctrl-Z or its end ---------------------------------------------------------------
type:   ld a,1                  ; TYPE ends with CR LF, even after nothing (1.11: TYPE NUL)
        ld (outf),a
        call fcb1drv
        ld de,TPA               ; the DMA at $0100, then FOPEN, then one random block read of the whole buffer --
        ld c,F_SETDTA           ; $0100 up to just below the shell, COPY's -- printed, then the next (Microsoft's:
        call BDOS               ; type_read_20261217.out). No disk read between characters, so a Ctrl-C typed
        call opensrc            ; while the file is shown is not lost to one
        jr z,nofile
typ1:   ld de,srcfcb
        ld hl,CBASE-TPA
        ld c,F_RDBLK
        call BDOS
        ld a,h
        or l
        ret z
        ld b,h
        ld c,l
        ld hl,TPA
typ2:   ld a,(hl)
        cp 1Ah
        ret z
        call pch                ; CONOUT: the console's own handling of tabs and control characters (TYPE.md)
        inc hl
        dec bc
        ld a,b
        or c
        jr nz,typ2
        jr typ1

; fcb1drv: the first parameter's drive not there: "Invalid drive specification" and the command ends (returns to
; the command's caller); else back
fcb1drv:
        ld a,(FCB1)
        inc a
        ret nz
        pop hl
        jp baddrv

; opensrc: the first parameter into srcfcb and opened (the first match of a wildcard: TYPE.md), read one byte at a
; time from record 0. NZ if open
opensrc:
        ld hl,FCB1
        ld de,srcfcb
        call fcbcopy
        ld de,srcfcb            ; no name too: FOPEN, which fails (Microsoft's calls: cmd_type's TYPE alone)
        ld c,F_FOPEN
        call BDOS
        inc a
        ret z
        ld hl,srcfcb            ; the record size 1, the random record 0
        call fcbrec
        inc a                   ; NZ
        ret

; fcbcopy: the drive, name and extension (12 bytes) from HL to DE, the rest of the 37 bytes 0
fcbcopy:
        ld bc,12
        ldir
fcbz:   ld b,25                 ; fcbz: the 25 bytes from DE 0 (A = B = 0)
        xor a
fcc1:   ld (de),a
        inc de
        djnz fcc1
        ret

nofile: ld de,t_nofile
        jp prs

; ---- DEL / ERASE: every match; *.* asks first --------------------------------------------------------------------
del:    call fcb1drv
        ld a,(FCB1+1)
        cp ' '
        jr z,nofile
        ld hl,FCB1+1            ; all eleven '?': the question (DEL.md)
        ld b,11
del1:   ld a,(hl)
        inc hl
        cp '?'
        jr nz,del3
        djnz del1
del2:   ld de,t_sure            ; "Are you sure (Y/N)? ", one key echoed; asked again until Y or N
        call prs
        ld c,F_CONIN
        call BDOS
        call upcase
        cp 'N'                  ; N: nothing more (the prompt's CR LF follows); Y or another key: CR LF, and
        ret z                   ; another key asks again (the stream: cmd_delren, cmd_open_files)
        push af
        call crlf
        xor a                   ; (the row ended: Y deletes with no CR LF at the prompt, 1.11)
        ld (outf),a
        pop af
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

; ---- REN / RENAME: the old name at +1, the new at +17 -- $005C and $006C as they lie (FREN, 17h: MSX2 TH ch.3;
; the new name at +16..+27, program-environment.md) ---------------------------------------------------------------
ren:    call fcb1drv            ; the first name's drive only: the second's is not looked at (cmd_drive: "REN X
        ld a,(FCB1+1)           ; C:Y" is a Rename error)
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

t_sure:   db "Are you sure (Y/N)? $"
t_renerr: db "Rename error$"
