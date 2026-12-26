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
        cp 2
        jr z,he8
        jr c,he7
        call putc
        inc c
        ld a,(hl)
        inc hl
        jr he6
he7:    ld a,' '                ; 1: dots up to column 10
he7a:   call putc
        inc c
        ld a,c
        cp 10
        ld a,'.'
        jr c,he7a
        ld a,' '
        call putc
        ld a,(hl)
        inc hl
        jr he6
he8:    call prt
        db "displays/sets ",0
        ld a,(hl)
        inc hl
        jr he6
he9:    call crlf
        jr he5

t_hlp:  db ".HLP",0
; the list as COMMAND2.COM 2.31 shows it (tests/recorded2/d2_help.json); 1 is " ... ", 2 "displays/sets "
t_list:
        db 'Use this command on a screen wider than 63 characters.',10
        db 'The following standard commands are available.',10
        db 'For more information on a specific command, type:',10
        db '   HELP  command name',10
        db 10
        db 'ASSIGN',1,'logical to physical drive assignment',10
        db 'ATDIR',1,'changes the attributes of directories',10
        db 'ATTRIB',1,'changes the attributes of files',10
        db 'BASIC',1,'goes into MSX disk BASIC',10
        db 'BUFFERS',1,2,'the number of disk buffers',10
        db 'CD',1,'see CHDIR',10
        db 'CHDIR',1,2,'the current directory',10
        db 'CHKDSK',1,'checks the integrity of a disk',10
        db 'CLS',1,'clears the screen',10
        db 'CONCAT',1,'joins files together',10
        db 'COPY',1,'copies files',10
        db 'DATE',1,2,'the current date',10
        db 'DEL',1,'see ERASE',10
        db 'DIR',1,'displays the file names on a disk',10
        db 'DISKCOPY',1,'copies a whole disk to another',10
        db 'ECHO',1,'prints the following text',10
        db 'ERA',1,'see ERASE',10
        db 'ERASE',1,'deletes files',10
        db 'EXIT',1,'exits COMMAND2.COM',10
        db 'FIXDISK',1,'updates MSX-DOS 1 disks to MSX-DOS 2',10
        db 'FORMAT',1,'formats a disk',10
        db 'HELP',1,'gives help information on a command',10
        db 'KMODE',1,'sets or resets "Kanji Mode"',10
        db 'MD',1,'see MKDIR',10
        db 'MKDIR',1,'creates a new sub-directory',10
        db 'MODE',1,'changes the screen mode',10
        db 'MOVE',1,'moves files on a disk',10
        db 'MVDIR',1,'moves sub-directories',10
        db 'PATH',1,2,'the command search path',10
        db 'PAUSE',1,'prompts for a keypress',10
        db 'RAMDISK',1,2,'the size of the RAM disk',10
        db 'RD',1,'see RMDIR',10
        db 'REM',1,'remark... Ignores the following text.',10
        db 'REN',1,'see RENAME',10
        db 'RENAME',1,'renames files',10
        db 'RMDIR',1,'removes empty sub-directories',10
        db 'RNDIR',1,'renames sub-directories',10
        db 'SET',1,2,'environment strings',10
        db 'TIME',1,2,'the current time',10
        db 'TYPE',1,'displays the contents of files',10
        db 'UNDEL',1,'recovers deleted files',10
        db 'VER',1,'displays MSX-DOS version numbers',10
        db 'VERIFY',1,2,'the current verify state',10
        db 'VOL',1,2,'disk volume name',10
        db 'XCOPY',1,'copies files from a directory tree',10
        db 'XDIR',1,'displays filenames in a directory tree',10
        db 10
        db 'Help for other MSX-DOS features is also available.',10
        db 'The standard topics are:',10
        db 10
        db 'BATCH',1,'batch files',10
        db 'EDITING',1,'command line editing and re-entering',10
        db 'ENV',1,'environment strings',10
        db 'ERRORS',1,'error messages and Abort, Retry errors',10
        db 'IO',1,'redirection, piping and standard I/O',10
        db 'SYNTAX',1,'notation used in command descriptions',10
        db 0
