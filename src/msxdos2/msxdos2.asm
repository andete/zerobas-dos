; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; MSXDOS2.SYS -- the start (docs/interface/dos2.md, A). The kernel reads the file to $0100 and jumps here: the stack in
; page 3, interrupts on, page 0 and 2 our RAM (page 1 perhaps not), page 0 with its slot and interrupt jumps, $0080 the
; command CALL SYSTEM was given, if any. This part runs once, below $4000, and COMMAND2.COM overwrites it.

; The file is this, the resident part as made for $DB00, and a table of the bytes to move by, in both, when that goes to
; another page (tools/make_sys2.py, which also brings in the resident part's labels).

        org TPA
start:  ld hl,(KRNLOW)          ; as high as goes, below the kernel's own RAM, through which $F37D copies, and below what a
        ld de,BELOW             ; resident program took from it
        or a
        sbc hl,de
        ld de,memtxt
        ld a,h
        cp LOWEST
        jp c,fail
        sub HOME
        ld c,a                  ; pages to move by
        ld hl,resimg+r_fend-RBASE
        ld de,TPA
mv1:    ld a,(hl)               ; how far to the next byte; 0 ends it
        inc hl
        or a
        jr z,mvend
        add a,e
        ld e,a
        jr nc,mv2
        inc d
mv2:    ld a,(de)
        add a,c
        ld (de),a
        jr mv1
mvend:  ld sp,STKW              ; the kernel's stack is at $C1FA: low down we may land on it
        ld hl,resimg
        ld de,RBASE
        ld bc,r_fend-RBASE
        ldir
        ld hl,r_vars
        ld de,r_vars+1
        ld bc,r_vend-r_vars-1
        ld (hl),0
        ldir
        ld de,0402h             ; the mapper support routines: A = 0 back, there are none (no MSX-DOS 2 kernel)
        xor a
        call EXTBIO
        or a
        ld de,maptxt
        jp z,fail
        ld de,18h               ; PUT_P0
        add hl,de
        ld (putp0+1),hl
        ld e,6
        add hl,de               ; PUT_P1, P2: 6 on each time
        ld (putp1+1),hl
        add hl,de
        ld (putp2+1),hl
        ld de,1Bh-24h           ; from PUT_P2 back to GET_P0
        add hl,de
        ld de,6
        ld bc,seg0
        ld a,3
seg:    push af
        call jphl
        ld (bc),a
        inc bc
        add hl,de
        pop af
        dec a
        jr nz,seg
        ld de,0401h
        call EXTBIO             ; (A = 0) A: the primary mapper's slot
        ld (ramslt),a
        ld hl,diskw
        ld (DISKVE),hl
        ld hl,brkw
        ld (BREAKV),hl
        ld c,19h
        call entry
        add a,'A'               ; the drive the kernel found us on
        ld (cmdnam),a
        ld (autoex),a
        ld (reboot),a
        ld (autoex+16),a
        ld (reboot+14),a
        ; the command line: CALL SYSTEM's own; none: AUTOEXEC.BAT at a boot, REBOOT.BAT from BASIC, there or not
        ld a,(80h)
        or a
        jr nz,cl3
        ld a,(WARMF)
        or a
        ld hl,autoex
        jr z,cl1
        ld hl,reboot
cl1:    ld de,81h
        ld b,0
cl2:    ld a,(hl)
        ld (de),a
        inc hl
        inc de
        inc b
        or a
        jr nz,cl2
        dec b
        ld a,b
cl3:    ld (once),a
        ld a,(WARMF)
        or a
        jr nz,go                ; from BASIC: no banner
        ld de,banner
        ld c,9
        call entry
        ld a,0F3h               ; as the original leaves it
        ld (WARMF),a
go:     jp wboot

fail:   ld c,9
        call F37D
stop:   jr stop
jphl:   jp (hl)

autoex: db 'A:\AUTOEXEC.BAT A:',0
reboot: db 'A:\REBOOT.BAT A:',0
banner: db "MSX-DOS version 2.30", 13, 10, "zerobas-dos, BSD-2-Clause", 13, 10, 13, 10, "$"
memtxt: db "MSXDOS2.SYS: not enough memory", 13, 10, "$"
maptxt: db "MSXDOS2.SYS: no MSX-DOS 2 kernel", 13, 10, "$"

resimg:                         ; the resident part, and the table behind it
