; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- the shell (docs/build-design.md section 4), assembled for CBASE; command.asm copies it there. Its
; bytes from CBASE to c_end are the area registered with MSXDOS.SYS (shell.md): code and constants only. Variables,
; buffers and the stack are above it (VARBASE), unchecked.
;   c_warm   the registered start: MSXDOS.SYS re-enters here after a program (passing check), a Ctrl-C, an Abort
;   c_start  from the loader: power-on and every reload

        include "../inc/command.inc"

        org CBASE

c_warm: jp warm                 ; (MSXDOS.SYS enters the registered start by a jump, SP = $DC00)

c_start:
        ld sp,STKTOP
        call register           ; at our start and after every reload, as Microsoft's (shell.md)
        ld a,(WARMF)
        or a
        jr nz,warm              ; a reload: straight to the prompt
        inc a
        ld (WARMF),a            ; non-zero: warm from now on
        ld de,t_banner
        call prs
        ld a,(CLOCKF)           ; a clock: no date prompt (shell.md)
        or a
        call z,dprompt
warm:   ld sp,STKTOP

; ---- the prompt (shell.md "Around a command line") ----------------------------------------------------------
; SELDSK with E = FFh, CR LF always (so a command that printed nothing leaves an empty row; no message ends with
; CR LF of its own but "Bad command or file name"), CURDRV, the drive and '>'. After an empty line: from prompt2,
; no SELDSK and no CR LF (the calls of cmd_delren / cmd_dir: 0A 02 19 02*2 0A).
prompt: ld e,0FFh
        ld c,F_SELDSK
        call BDOS
        ld (ndrv),a             ; the drives there are: a named drive is checked against it, no call
        call crlf
prompt2:
        ld sp,STKTOP
        ld c,F_CURDRV
        call BDOS
        add a,'A'
        call pch
        ld a,'>'
        call pch
        call getline            ; BUFIN into linebuf, the previous line its template (program-environment.md)
        call docmd
        jr prompt

; getline: BUFIN into linebuf (keeping its contents: the template), then a line feed after BUFIN's carriage return;
; the line is ended with CR in the buffer. bufin: the same without the line feed (the date prompt's CR LF instead)
getline:
        call bufin
        ld a,10
        jp pch
bufin:  ld hl,linebuf
        ld (hl),127
        ex de,hl
        ld c,F_BUFIN
        call BDOS
        ld hl,linebuf+1
        ld c,(hl)
        ld b,0
        inc hl
        add hl,bc
        ld (hl),13
        ret

; register: the checked area's start, length in words and sum into MSXDOS.SYS's cells (shell.md)
register:
        ld hl,CBASE
        ld (CK_START),hl
        ld bc,CKWORDS
        ld (CK_LEN),bc
        ld de,0
reg1:   ld a,(hl)
        inc hl
        add a,e
        ld e,a
        ld a,(hl)
        inc hl
        adc a,d
        ld d,a
        dec bc
        ld a,b
        or c
        jr nz,reg1
        ld (CK_SUM),de
        ret

; ---- one command line --------------------------------------------------------------------------------------------
docmd:  ld hl,linebuf+2
        call skipsp
        ld a,(hl)
        cp 13
        jp z,prompt2            ; an empty line: the prompt again, no new row
        ld (cmdpos),hl
        call wordend            ; HL: the first character after the command's name
        ld (tailpos),hl
        call settail            ; $0080: the rest of the line as typed
        call setfcbs            ; $005C, $006C: its first two parameters
        call getword            ; the name, upper-cased, into cmdword; B = its length
        ld a,b
        cp 2
        jr nz,doint
        ld a,(cmdword+1)
        cp ':'
        jp z,chdrive            ; "B:" alone: the drive changes
doint:  ld hl,cmdtab            ; an internal command?
int1:   ld a,(hl)
        or a
        jp z,extern
        ld de,cmdword
        push hl
int2:   ld a,(de)
        cp (hl)
        jr nz,int3
        or a
        jr z,int4               ; the whole name matched (both end with 0)
        inc hl
        inc de
        jr int2
int3:   pop hl                  ; the next entry: past its 0 and its address
int5:   ld a,(hl)
        inc hl
        or a
        jr nz,int5
        inc hl
        inc hl
        jr int1
int4:   inc hl                  ; the address after the 0
        ld e,(hl)
        inc hl
        ld d,(hl)
        pop hl
        push de
        ld de,t_curoff          ; an internal command: the cursor off while it runs (ESC x5, CR)
        jp prs                  ; and on into it

; the internal commands: name, 0, routine (one module each; the rest come in later slices, build-design 5.1)
cmdtab: db "DIR",0
        dw dir
        db "TYPE",0
        dw type
        db "DEL",0
        dw del
        db "ERASE",0
        dw del
        db "REN",0
        dw ren
        db "RENAME",0
        dw ren
        db "COPY",0
        dw copy
        db 0

; chdrive: "X:" alone selects drive X -- SELDSK and nothing more -- if it is there, else "Invalid drive
; specification" (cmd_drive: "C:", "H:")
chdrive:
        ld a,(cmdword)
        sub 'A'
        jp c,badcmd
        ld e,a
        call drvok
        jp z,baddrv
        ld c,F_SELDSK
        jp BDOS

; drvok: drive E (0 = A) there -- below the number the prompt's SELDSK FFh answered (2 on the one- and two-drive
; machines: m2_seldsk_20261215.out)? NZ if it is; E kept
drvok:  ld a,(ndrv)
        dec a
        cp e                    ; carry: ndrv - 1 < E, not there
        sbc a,a                 ; FFh not there, 0 there
        cpl
        or a
        ret

baddrv: ld de,t_baddrv
        jp prs

; ---- an external command: NAME.COM loaded at $0100 and run --------------------------------------------------------
extern: ld hl,(cmdpos)          ; the name (and its drive) into an FCB of ours, extension COM
        ld de,cmdfcb
        call pfcb
        ld a,(cmdfcb)
        inc a
        jp z,baddrv             ; a drive that is not there (cmd_drive: "C:FN0")
        ld a,(cmdfcb+1)
        cp ' '
        jp z,badcmd
        ld hl,t_com
        ld de,cmdfcb+9
        ld bc,3
        ldir
        xor a                   ; as Microsoft's calls it (shell.md): SETDTA, SFIRST (none: Bad command), FOPEN,
        ld (cmdfcb+12),a        ; the cursor on (ESC y5, CR), SETDTA $0100, one RDBLK of bytes up to us, SETDTA
        ld de,dta               ; $0080 (a .BAT comes with batch files, build-design 5.1 slice 4)
        ld c,F_SETDTA
        call BDOS
        ld de,cmdfcb
        ld c,F_SFIRST
        call BDOS
        inc a
        jp z,badcmd
        ld de,cmdfcb
        ld c,F_FOPEN
        call BDOS
        inc a
        jp z,badcmd
        ld de,t_curon
        call prs
        ld de,TPA
        ld c,F_SETDTA
        call BDOS
        ld hl,1
        ld (cmdfcb+14),hl       ; records of one byte, from the first
        dec hl
        ld (cmdfcb+33),hl
        ld (cmdfcb+35),hl
        ld hl,CBASE-TPA
        ld de,cmdfcb
        ld c,F_RDBLK
        call BDOS
        ld de,TAIL              ; the default DMA again
        ld c,F_SETDTA
        call BDOS
        ld sp,PROGSP+2          ; $0000 on top: the program's RET is the warm boot (program-environment.md)
        ld hl,0
        push hl
        ld de,TAIL
        ei
        jp TPA

badcmd: ld de,t_badcmd
        jp prs

        include "cmdparse.asm"
        include "cmddir.asm"
        include "cmdfile.asm"
        include "cmdcopy.asm"
        include "cmddate.asm"
        include "cmdutil.asm"

; ---- texts ('$' ends each: STROUT) --------------------------------------------------------------------------------
t_banner: db 13, 10, "COMMAND version 1.08", 13, 10, 13, 10, "$"
t_badcmd: db "Bad command or file name", 13, 10, "$"
t_nofile: db "File not found$"
t_baddrv: db "Invalid drive specification$"
t_curoff: db 27, "x5", 13, "$"
t_curon:  db 27, "y5", 13, "$"
t_com:  db "COM"

        if ($-CBASE) and 1      ; a whole number of words
        db 0
        endif
c_end:
CKWORDS equ (c_end-CBASE)/2

; ---- variables (VARBASE: not checked) -----------------------------------------------------------------------------
linebuf equ VARBASE             ; BUFIN: maximum, count, 127 characters and our CR
cmdfcb  equ linebuf+130         ; the FCB a .COM is loaded with
dirfcb  equ cmdfcb+40           ; DIR's search FCB
dta     equ dirfcb+40           ; DIR's DMA: SFIRST / SNEXT put the drive byte and the 32-byte entry there
srcfcb  equ dta+128             ; TYPE, DEL, REN, COPY: the source FCB (37 bytes)
dstfcb  equ srcfcb+40           ; COPY: the target FCB
cpsrc   equ dstfcb+40           ; COPY: the sources, a pointer and a mode each (CP_MAX)
cpn     equ cpsrc+3*CP_MAX      ; how many
cptgt   equ cpn+1               ; the target's pointer (0: none) and mode
cptmode equ cptgt+2
cpmode  equ cptmode+1           ; the mode of the last switch
cplast  equ cpmode+1            ; where a switch puts its mode: the last file's entry
cpjoin  equ cplast+2            ; a '+' seen
cpone   equ cpjoin+1            ; one target a source file (else all gathered into one)
cpwild  equ cpone+1             ; the first source has wildcards
cpdef   equ cpwild+1            ; the mode without a switch
cpsmode equ cpdef+1             ; this source's mode
cpkeep  equ cpsmode+1           ; keep the source's date and time
cpidx   equ cpkeep+1            ; the source being copied
cpswild equ cpidx+1             ; this source has wildcards: SNEXT after each match
cphdr   equ cpswild+1           ; the header of the target being read for (0: none)
cpout   equ cphdr+2             ; the end of the bytes in the buffer
cpcnt   equ cpout+2             ; files copied
cpfiles equ cpcnt+2             ; source files read
cpwh    equ cpfiles+2           ; cpwrite: this header, its end, its length
cpwe    equ cpwh+2
cpwl    equ cpwe+2
cprr    equ cpwl+2              ; a random record kept over FOPEN (4)
ndrv    equ cprr+4              ; the number of drives, from the prompt's SELDSK FFh
cmdword equ ndrv+1             ; the command's name, upper-cased, 0-ended
cmdpos  equ cmdword+14          ; where the name starts in linebuf
tailpos equ cmdpos+2            ; where its tail starts
num32   equ tailpos+2           ; a 32-bit number to print
numbuf  equ num32+4             ; its digits
dflags  equ numbuf+12           ; DIR: bit 0 /W, bit 1 /P
dcount  equ dflags+1            ; DIR: files listed
drows   equ dcount+2            ; DIR: rows since the last pause
dcol    equ drows+1             ; DIR /W: 0 or 1, the column
dyear   equ dcol+1              ; a date to show: the year (a byte when two digits), its digits (2 / 4),
dyw     equ dyear+2
dday    equ dyw+1               ; the day and, next to it, the month (GDATE's E, D stored as one word)
dmon    equ dday+1
varend  equ dmon+1               ; (the build checks that it stays 128 bytes below STKTOP: Makefile)
