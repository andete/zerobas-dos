; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; DIR [d:][name] [/W] [/P] (docs/command/DIR.md). Included by shell.asm. The layout follows the line width (LINLEN):
; the time column from 36, the count and the free bytes on one line from 34. SFIRST / SNEXT put the drive byte and
; the 32-byte directory entry in the DMA: name +1, attribute +13, time +23, date +25, size +29
; (m2_sfdump_20261215.out; the attribute's place: m2_sfattr_20261216.out, program-environment.md). Hidden (02h) and system (04h) files are not listed.

dir:    xor a                   ; the switches, anywhere in the tail
        ld (dflags),a
        ld hl,TAIL+1
dsw1:   ld a,(hl)
        inc hl
        cp 13
        jr z,dsw3
        cp '/'
        jr nz,dsw1
        ld a,(hl)
        call upcase
        ld c,1
        cp 'W'
        jr z,dsw2
        ld c,2
        cp 'P'
        jr nz,dsw1
dsw2:   ld a,(dflags)
        or c
        ld (dflags),a
        jr dsw1
dsw3:   ld hl,FCB1              ; the search FCB: the first parameter, a blank name or extension all '?'
        ld de,dirfcb
        ld bc,12
        ldir
        ld b,25
        xor a
dfc1:   ld (de),a
        inc de
        djnz dfc1
        ld hl,dirfcb+1
        ld b,8
        call dqm
        ld hl,dirfcb+9
        ld b,3
        call dqm
        ld a,(dirfcb)
        inc a
        jp z,baddrv             ; a drive that is not there (cmd_drive)
        dec a                   ; the search with bit 7 of the drive byte set, as Microsoft's DIR: every entry, the
        or 80h                  ; volume label, hidden and system files too (m2_volfcb); they are not shown (below)
        ld (dirfcb),a
        ld de,dta
        ld c,F_SETDTA
        call BDOS
        ld hl,0
        ld (dcount),hl
        xor a
        ld (drows),a
        ld (dcol),a
        ld de,dirfcb
        ld c,F_SFIRST
dl1:    call BDOS
        inc a
        jr z,dl3
        ld a,(dta+13)           ; the attribute (the search's DMA +13: m2_sfattr)
        and 0Eh
        jr nz,dl2               ; hidden, system or the volume label: not shown (m2_sfattr)
        call dentry
        ld hl,(dcount)
        inc hl
        ld (dcount),hl
dl2:    ld hl,dirfcb+1          ; SNEXT only for a name with wildcards (its calls: no SNEXT for DIR T1.TXT)
        call haswild
        or a
        jr z,dl3
        ld de,dta               ; the DMA set again before every SNEXT, as Microsoft's (its calls: cmd_copy's DIR)
        ld c,F_SETDTA
        call BDOS
        ld de,dirfcb
        ld c,F_SNEXT
        jr dl1
dl3:    ld hl,(dcount)
        ld a,h
        or l
        jr nz,dl4
        ld de,t_nofile
        jp prs
dl4:    ld a,(dcol)             ; DIR /W: an unfinished row
        or a
        call nz,newl
        ld b,8                  ; "N file(s)" ...
        call dec16
        ld de,t_file
        call prs
        ld hl,(dcount)
        dec hl
        ld a,h
        or l
        ld a,'s'
        call nz,pch
        ld a,(dirfcb)           ; ... and the free bytes: free clusters x sectors a cluster x sector size (ALLOC,
                                ; 1Bh: A sectors a cluster, BC the sector size, HL free clusters -- MSX2 TH ch.3)
        and 7Fh                 ; (the drive, without the search's bit 7)
        ld e,a
        ld c,F_ALLOC
        call BDOS
        push hl
        ld hl,0
dfr1:   add hl,bc
        dec a
        jr nz,dfr1
        ex de,hl
        pop hl
        call mul16
        ld a,(LINLEN)
        cp 34
        jr c,dfr2
        ld de,t_3sp             ; on the same line
        call prs
        ld b,1
        jr dfr3
dfr2:   call crlf               ; on a line of its own: CR LF even at a row's start (cmd_open_misc, width 1)
        ld b,8
dfr3:   call dec32
        ld de,t_free
        jp prs

; dqm: a blank field of B characters at HL becomes '?'s
dqm:    ld a,(hl)
        cp ' '
        ret nz
dqm1:   ld (hl),'?'
        inc hl
        djnz dqm1
        ret

; dentry: one file, from the DMA
dentry: ld hl,dta+1
        ld b,8
        call pstrn
        call pspace
        ld b,3
        call pstrn
        ld a,(dflags)
        and 1
        jr nz,dwide
        ld a,(CSRX)             ; the size only when the cursor is not at a row's start and 8 columns are left on
        cp 2                    ; its row (m2_dirnarrow_20261216.out: widths 1-21; at 12 the name ends a row)
        jr c,de1
        ld c,a
        ld a,(LINLEN)
        sub c
        cp 7
        jr c,de1
        ld hl,(dta+29)          ; the size
        ld (num32),hl
        ld hl,(dta+31)
        ld (num32+2),hl
        ld b,8
        call dec32
        ld hl,(dta+25)          ; the date, when it is not 0
        ld a,h
        or l
        jr z,de1
        call pspace
        call pdirdate
        ld a,(LINLEN)           ; the time from width 36, when it is not 0 (cmd_copy2 on the VG-8020 + HBD-F1: a
        cp 36                   ; file written with no clock shows its date alone)
        jr c,de1
        ld hl,(dta+23)
        ld a,h
        or l
        jr z,de1
        call pspace
        call pdirtime
de1:    call newl
        jr drow
dwide:  ld a,(dcol)             ; DIR /W: two to a row
        xor 1
        ld (dcol),a
        jr z,dw1
        ld de,t_4sp
        jp prs
dw1:    call newl
        ; fall into drow

; drow: a row ended; DIR /P stops when the screen is full
drow:   ld a,(dflags)
        and 2
        ret z
        ld hl,drows
        inc (hl)
        ld a,(CRTCNT)
        dec a
        cp (hl)
        ret nz
        ld (hl),0
        ld de,t_strike
        call prs
        ld c,F_CONIN
        call BDOS
        jp crlf

t_file: db " file$"
t_4sp:  db " "                 ; four spaces; t_3sp: its last three
t_3sp:  db "   $"
t_free: db " bytes free$"
t_strike: db "Strike a key when ready $"
