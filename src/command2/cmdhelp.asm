; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: HELP (docs/command2/system.md). Without a name the list below; with one the file NAME.HLP in the
; directory of the item HELP. Included by shell.asm.

c_help: call getarg
        push af
        call noargs
        call paging             ; always with pauses
        pop af
        jr z,he4
        ld hl,n_help
        call getenv
        jr z,nohelp
        ld de,PBUF
        call strcpy
        call addsep
        ld hl,ARG
        call strcpy
        ld hl,t_hlp
        call strcpy
        xor a
        ld (raw),a
        ld de,PBUF
        call tyfile
        ret z
nohelp: ld a,E_NOHELP
        jp err

he4:    ld hl,t_list
he5:    ld a,(hl)
        inc hl
        ld c,0                  ; C the column
he6:    or a
        jp z,crlf
        cp 10
        jr z,he9
        dec a
        jr z,he7
        inc a
        call putc
        inc c
he8:    ld a,(hl)
        inc hl
        jr he6
he7:    ld a,' '                ; 1: blanks up to column 15
        call putc
        inc c
        ld a,c
        cp 15
        jr c,he7
        jr he8
he9:    call crlf
        jr he5

t_hlp:  db ".HLP",0
; our own list, by subject, for 40 columns too (Joost, 2026-12-27: "reword"); as many lines as the original's, so that the
; sessions still compare the pauses and keys (session2_probe.py, as_ours); 1 is blanks up to column 15
t_list:
        db "HELP NAME shows NAME.HLP, if it exists.",10
        db "Those with * are programs on the disk.",10
        db 10
        db "FILES",10
        db "COPY",1,"make a copy",10
        db "CONCAT",1,"several files into one",10
        db "MOVE",1,"to another directory",10
        db "REN RENAME",1,"give a new name",10
        db "DEL ERA ERASE",1,"remove",10
        db "UNDEL *",1,"bring back after DEL",10
        db "ATTRIB",1,"read-only, hidden",10
        db "TYPE",1,"show what is in it",10
        db "XCOPY *",1,"copy with directories",10
        db 10
        db "DIRECTORIES",10
        db "DIR",1,"list the files in one",10
        db "DIR /W",1,"names only, in rows",10
        db "XDIR *",1,"the same, and below it",10
        db "CD CHDIR",1,"go to one",10
        db "MD MKDIR",1,"make one",10
        db "RD RMDIR",1,"remove an empty one",10
        db "RNDIR",1,"give a new name",10
        db "MVDIR",1,"move with all in it",10
        db "ATDIR",1,"hidden or not",10
        db 10
        db "DISKS",10
        db "A: B: H:",1,"go to that drive",10
        db "FORMAT",1,"make ready for use",10
        db "DISKCOPY *",1,"all of a disk",10
        db "CHKDSK *",1,"look for faults",10
        db "FIXDISK *",1,"from MSX-DOS 1 to 2",10
        db "VOL",1,"the disk's name",10
        db "VERIFY",1,"read back what is saved",10
        db "ASSIGN",1,"another drive letter",10
        db "RAMDISK",1,"a disk in memory, H:",10
        db "BUFFERS",1,"memory for disk work",10
        db 10
        db "SETTINGS",10
        db "SET",1,"environment items",10
        db "PATH",1,"where programs are",10
        db "DATE",1,"the clock's day",10
        db "TIME",1,"the clock's hour",10
        db "MODE",1,"columns on the screen",10
        db "KMODE *",1,"kanji text, on or off",10
        db "VER",1,"which versions run",10
        db 10
        db "BATCH FILES",10
        db "ECHO",1,"show a text",10
        db "PAUSE",1,"wait for a key",10
        db "REM",1,"a note, not carried out",10
        db 10
        db "OTHER",10
        db "CLS",1,"empty the screen",10
        db "HELP",1,"this list",10
        db "EXIT",1,"leave this shell",10
        db "BASIC",1,"to Disk BASIC",10
        db 10
        db "INPUT AND OUTPUT",10
        db "< FILE",1,"input from a file",10
        db "> FILE, >>",1,"output to it, behind it",10
        db "A | B",1,"A's output into B",10
        db 0
