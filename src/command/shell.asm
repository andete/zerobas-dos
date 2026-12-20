; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND.COM -- the shell (docs/build-design.md section 4), assembled for CBASE; command.asm copies it there. Its
; bytes from CBASE to c_end are the area registered with MSXDOS.SYS (shell.md): code and constants only. Variables,
; buffers and the stack are above it (VARBASE), unchecked.
;   c_warm   the registered start: MSXDOS.SYS re-enters here after a program (passing check), a Ctrl-C, an Abort
;   warm     from the loader (command.asm), after the cold start's banner, AUTOEXEC.BAT and date prompt there

        include "../inc/command.inc"

        org CBASE

c_warm:                         ; (MSXDOS.SYS enters the registered start by a jump, SP = $DC00)
warm:   ld sp,STKTOP            ; ---- (re)entered: as COMMAND.COM 1.11 (D-CMD111, cmd111_20261219.out), SELDSK
        ld e,0FFh               ; with E = FFh, CR LF, the cursor off (ESC x5 by 06h), then the prompt
        ld c,F_SELDSK
        call BDOS
        ld (ndrv),a             ; the drives there are: a named drive is checked against it, no call
        call crlf
        ld a,'x'
        call curesc
        jr prompt2

; ---- the prompt (shell.md "Around a command line") ----------------------------------------------------------
; CR LF if the command printed anything (TYPE always), CURDRV, the drive and '>'. After an empty line: from prompt2.
; 1.08 called SELDSK FFh and wrote CR LF before every prompt; 1.11 does so at warm only (D-CMD111).
prompt: ld a,(outf)              ; CR LF if the command printed (1.11; 1.08 always, leaving an empty row after a
        or a                    ; command that printed nothing)
        call nz,crlf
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

; getline: the next line of a batch file (bline), or BUFIN into linebuf (keeping its contents: the template), then a
; line feed after BUFIN's carriage return; the line is ended with CR in the buffer. bufin: the same without the line
; feed (the date prompt's CR LF instead)
getline:
        ld a,(BATCHF)
        or a
        jp nz,bline
        call bufin
        ; fall into lfend
; lfend: LF after BUFIN's CR (or a batch line's): the line is ended, nothing printed since (outf 0)
lfend:  ld a,10
        call pch
        xor a
        ld (outf),a
        ret
bufin:  ld a,127                 ; a command line: 127 characters
bufinn: ld hl,linebuf           ; A characters at most
        ld (hl),a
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

; ---- one command line --------------------------------------------------------------------------------------------
docmd:  ld hl,linebuf+2
        call skipsp             ; (A = the character at HL)
        cp ' '
        jr c,prompt2            ; an empty line, or a name that starts with a control character (m3_ctlname): the
                                ; prompt again, no new row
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
        push de                 ; into it (1.08 wrote ESC x5, CR first; 1.11 nothing)
        ret

; the internal commands: name, 0, routine (the names: docs/command/README.md, MSX2 TH ch.3; one module each)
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
        db "DATE",0
        dw date
        db "TIME",0
        dw time
        db "VERIFY",0
        dw verify
        db "MODE",0
        dw mode
        db "PAUSE",0
        dw pause
        db "REM",0
        dw rem
        db "BASIC",0
        dw basic
        db "FORMAT",0
        dw format
        db 0

; chdrive: "X:" alone selects drive X -- SELDSK and nothing more -- if it is there, else "Invalid drive
; specification" (cmd_drive: "C:", "H:")
chdrive:
        ld a,(cmdword)
        sub 'A'
        jp c,badcmd
        ld e,a
        call drvok
        jr c,baddrv
        ld c,F_SELDSK
        jp BDOS

; drvok: drive E (0 = A) there -- below the number the prompt's SELDSK FFh answered (2 on the one- and two-drive
; machines: m2_seldsk_20261215.out)? Carry if it is not; E, HL kept
drvok:  ld a,(ndrv)
        dec a
        cp e                    ; carry: ndrv - 1 < E, not there
        ret

baddrv: ld de,t_baddrv
        jp prs

; ---- an external command: NAME.COM loaded at $0100 and run --------------------------------------------------------
extern: ld hl,(cmdpos)          ; the name (and its drive) into an FCB of ours, extension COM
        ld de,cmdfcb
        call pfcb
        ld a,(cmdfcb)
        inc a
        jr z,baddrv             ; a drive that is not there (cmd_drive: "C:FN0")
        ld a,(cmdfcb+1)
        cp ' '
        jp z,badcmd
        ld a,(cmdfcb+9)         ; a typed extension, .COM and .BAT too: Bad command, no search (1.11; "SAME." runs:
        cp ' '                  ; cmd111_ext_20261219.out. 1.08 searched NAME.??? whatever was typed)
        jp nz,badcmd
        ld hl,3F3Fh             ; as Microsoft's calls it (shell.md, m2_slice4): SETDTA, SFIRST of NAME.??? -- the
        ld (cmdfcb+9),hl        ; first entry in the directory that is a .COM or a .BAT wins, others are passed
        ld hl,003Fh             ; with SNEXT (none: Bad command) -- FOPEN; a .COM: the cursor on (ESC y5 by 06h, ext3),
        ld (cmdfcb+11),hl       ; SETDTA $0100, one RDBLK of bytes up to us, SETDTA $0080; a .BAT: its first line
                                ; (+12, the extent, 0)
        ld de,TPA               ; the search's DMA: $0100, where the program goes ($0080 holds its tail)
        ld c,F_SETDTA
        call BDOS
        ld c,F_SFIRST
ext1:   ld de,cmdfcb
        call BDOS
        inc a
        jp z,badcmd
        ld de,t_com
        call cmp3
        jr z,ext2
        ld de,t_bat
        call cmp3
        jr z,ext2
        ld c,F_SNEXT
        jr ext1
ext2:   ld hl,TPA+1             ; the entry found
        ld de,cmdfcb+1
        ld bc,11
        ldir
        ld de,cmdfcb
        ld c,F_FOPEN
        call BDOS
        inc a
        jr z,badcmd
        ld a,(cmdfcb+9)
        cp 'B'
        jr nz,ext3
        call batini             ; a batch file: from its first line on, at the prompt (no CR LF before it, 1.11)
        jp prompt2
ext3:   ld a,'y'                ; a .COM: the cursor on, ESC y5 by 06h (1.08: by 09h, with a CR)
        call curesc
        ld de,TPA
        ld c,F_SETDTA
        call BDOS
        ld hl,cmdfcb            ; records of one byte, from the first
        call fcbrec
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
        ld iy,PROGIY            ; IY and AF as Microsoft's at a program's entry: AF = $0044 (A = 0, Z set), which
        xor a                   ; corpus programs test (m4_entry_20261217.out); BC, IX are the SETDTA's, as theirs
        ld h,b                  ; HL = B, A = $5800, the SETDTA's as 1.11 leaves it (1.08: $0000;
        ld l,a                  ; bregs_20261220.out)
        ei
        jp TPA

; curesc: ESC, A ('x' off, 'y' on), '5' -- the cursor -- each by DIRIO (06h), as 1.11 writes them
curesc: call esc2
        ld e,'5'
        jr dirio
esc2:   push af                 ; ESC and A, by DIRIO
        ld e,27
        call dirio
        pop af
        ld e,a
dirio:  ld c,F_DIRIO
        jp BDOS

badcmd: ld de,t_badcmd
        jp prs

; cmp3: Z if the 3 bytes at TPA+9 (the found entry's extension) are those at DE
cmp3:   ld hl,TPA+9
        ld b,3
cmp31:  ld a,(de)
        cp (hl)
        ret nz
        inc hl
        inc de
        djnz cmp31
rem:    ret

; ---- batch files (batch.md; the calls of cmd_batch / cmd_more and m2_slice4) ----------------------------------------
; batini: cmdfcb (open) becomes the batch file, read from its start; the line that started it (from cmdpos) kept for
; %0-%9; the batch flag set (MSXDOS.SYS's Ctrl-C asks "Terminate batch file" while it is)
batini: ld hl,cmdfcb
        ld de,BFCB
        call fcbcopy            ; DE = BFCB+37: BARGS, which follows it (command.inc)
        ld hl,(cmdpos)
        ld b,127
bti2:   ld a,(hl)
        ld (de),a
        inc hl
        inc de
        cp 13
        jr z,bti3
        djnz bti2
        ld a,13
        ld (de),a
bti3:   ld a,1
        ld (BATCHF),a
        ret

; bline: the batch file's next line into linebuf as Microsoft's reads it: FOPEN of the batch FCB (its random record
; keeps the place; FOPEN sets the record size, so 1 again), SETDTA, then one RDBLK of one byte and its CONOUT at a
; time, to the line feed. %0-%9 give the words of the line that started it, %% a '%', '%' before anything else
; is dropped with it. At the file's end a CR and a line feed are given (two reads) and the batch is over.
bline:  ld de,BFCB
        ld c,F_FOPEN
        call BDOS
        ld hl,1
        ld (BFCB+14),hl
        ld de,BBYTE
        ld c,F_SETDTA
        call BDOS
        ld hl,linebuf+2
bln1:   call bread
        cp '%'
        jr nz,bln2
        call bread
        cp '%'
        jr z,bln2
        sub '0'
        cp 10
        jr nc,bln1
        call barg
        jr bln1
bln2:   call bstore
        cp 10
        jr nz,bln1
        dec hl                  ; the line ends with its CR
        ld (hl),13
        xor a                   ; (its LF echoed: nothing printed since)
        ld (outf),a
        ret

; bread: the batch file's next byte in A (HL kept); at its end CR, then LF, and the batch flag cleared
bread:  push hl
        ld hl,1
        ld de,BFCB
        ld c,F_RDBLK
        call BDOS
        pop hl
        or a
        ld a,(BBYTE)
        jr z,brd1
        xor a
        ld (BATCHF),a
        ld a,(BLAST)
        cp 13
        ld a,10
        jr z,brd1
        ld a,13
brd1:   ld (BLAST),a
        ret

; barg: word A (0-9) of the line that started the batch file -- words are separated by spaces -- shown and stored
barg:   ld de,BARGS
        ld b,a
bag1:   ld a,(de)
        cp ' '
        jr nz,bag2
        inc de
        jr bag1
bag2:   ld a,b
        or a
        jr z,bag4
bag3:   ld a,(de)
        cp 13
        ret z
        inc de
        cp ' '
        jr nz,bag3
        dec b
        jr bag1
bag4:   ld a,(de)
        cp 13
        ret z
        cp ' '
        ret z
        call bstore
        inc de
        jr bag4

; bstore: show A and store it at HL, HL on (A kept); a line longer than the buffer keeps its last place
bstore: call pch
        push de
        ex de,hl
        ld hl,linebuf+128       ; (no negated address: it would move the other way, tools/reloc.py)
        and a                   ; carry clear, A kept
        sbc hl,de               ; carry: the place is past linebuf+128
        ex de,hl
        jr c,bst1
        ld (hl),a
        inc hl
bst1:   pop de
        ret

        include "cmdparse.asm"
        include "cmddir.asm"
        include "cmdfile.asm"
        include "cmdcopy.asm"
        include "cmddate.asm"
        include "cmdmisc.asm"
        include "cmdutil.asm"

; ---- texts ('$' ends each: STROUT) --------------------------------------------------------------------------------
t_badcmd: db "Bad command or file name$"
t_nofile: db "File not found$"
t_baddrv: db "Invalid drive specification$"

t_com:  db "COM"
t_bat:  db "BAT"

        if ($-CBASE) and 1      ; a whole number of words
        db 0
        endif
c_end:
CKWORDS equ (c_end-CBASE)/2
VARBASE equ c_end               ; variables, buffers and our stack, right after the code: not checked, so they may
                                ; change (the build keeps 160 bytes for the stack below STKTOP) [build-design.md 4]

; ---- variables (VARBASE: not checked) -----------------------------------------------------------------------------
linebuf equ VARBASE             ; BUFIN: maximum, count, 127 characters and our CR
cmdfcb  equ linebuf+130         ; the FCB a .COM is loaded with
dirfcb  equ FCB1                ; DIR's and COPY's search FCB: the default FCB at $005C, theirs after the parse (its
                                ; byte 36 is the DMA's first: a search writes neither)
dta     equ TAIL                ; the internal commands' DMA, $0080-$00FF: SFIRST / SNEXT's drive byte and 32-byte
                                ; entry, TYPE's 128 bytes (the tail is read before: DIR's switches)
srcfcb  equ cmdfcb+37           ; TYPE, DEL, REN, COPY: the source FCB (37 bytes)
dstfcb  equ srcfcb+37           ; COPY: the target FCB
; DIR's and DATE / TIME's own variables: in COPY's target FCB, which nothing else uses (22 bytes of 37)
dflags  equ dstfcb              ; DIR: bit 0 /W, bit 1 /P
dcount  equ dflags+1            ; DIR: files listed
drows   equ dcount+2            ; DIR: rows since the last pause
dcol    equ drows+1             ; DIR /W: 0 or 1, the column
dyear   equ dcol+1              ; a date to show: the year (a byte when two digits), its digits (2 / 4),
dyw     equ dyear+2
dday    equ dyw+1               ; the day and, next to it, the month (GDATE's E, D stored as one word)
dmon    equ dday+1
dtd     equ dmon+1              ; DATE / TIME: the descriptor in use
dnums   equ dtd+2               ; DATE: the three numbers as parsed
tnums   equ dnums+6             ; TIME: the hours, minutes, seconds as parsed
cmdword equ tnums+3             ; the command's name, upper-cased, 0-ended (14 bytes): read only before the command
                                ; runs, so in COPY's target FCB too (to its byte 36)
cpsrc   equ dstfcb+37           ; COPY: the sources, a pointer and a mode each (CP_MAX)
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
cmdpos  equ cprr+4              ; where the name starts in linebuf
tailpos equ cmdpos+2            ; where its tail starts
varend  equ tailpos+2
; in COMMAND.COM's block at $D619-$D6D4 (kept by MSXDOS.SYS; batch.md), the bytes between the batch file's last
; byte read (BBYTE) and its FCB (BFCB): free, so the drive count and the number printer's cells live there
ndrv    equ BBYTE+1             ; the number of drives, from the prompt's SELDSK FFh
num32   equ ndrv+1              ; a 32-bit number to print
numbuf  equ num32+4             ; its digits (10 at most)
outf    equ numbuf+10           ; non-zero: printed since the line was read -- the prompt's CR LF (pch, prs; lfend)
        if outf+1 > BFCB
        .error "the variables in COMMAND.COM's block reach the batch FCB"
        endif               ; (the build checks that it stays 128 bytes below STKTOP: Makefile)
