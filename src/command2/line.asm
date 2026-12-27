; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: the prompt, batch files, redirection and pipes (docs/command2/command-line.md, batch.md). Included by
; shell.asm.
;
; A typed line runs in a process of its own (60h), so that whatever it redirects is undone by going back (61h). A batch
; file belongs to that process, and each of its lines runs in a further one; so does each command of a pipe, and each program.

; the state every way in here needs; HL, DE, BC, A lost
ready:  push iy
        pop hl
        ld de,-9
        add hl,de
        ld (stktop),hl          ; our stack: below the resident part
        dec h
        dec h
        res 0,h                 ; (whole sectors)
        ld l,0
        ld (cend),hl            ; buffers up to here
        xor a
        ld (brk),a
        ld (prows),a
        ld (pgcnt),a
        ld (code2),a
        ld (dirs),a
        ld (delf),a
        ld (vfyoff),a
        ld (errpfx+1),a
        ld (iy+S_CODE2),a
        ld de,abortr
        dos 63h
        ret

; ---- a program has ended (resident.asm) ----
progend:
        ld (iy+S_PPRG),0        ; the resident part has gone back to its parent
        ld a,(iy+S_CODE2)
        push af
        call ready
        call delprog
        pop af
        ld (code2),a
        ld a,(iy+S_CODE)
        cp E_OKCMD
        jr z,cmdend
        cp 20h                  ; the program's own numbers below $20: nothing (Function Specification, 3.78)
        jr c,cmdend
        call prerr
        jr cmdend

; ---- 63h's routine: Ctrl-C, CTRL+STOP, a disk operation aborted, input at its end; A the code, B the second ----
abortr: ld hl,code2
        ld (hl),b
; ---- a command stops with error A, from any depth ----
err:    ld sp,(stktop)
        push af
        cp E_INERR              ; (after an aborted disk operation the disk is left alone)
        jr c,er1
        cp E_STOP+1
        jr c,er2
er1:    call killdst
er2:    pop af
        call prerr

; ---- a command is done ----
cmdend: ld sp,(stktop)
        xor a
        ld (prows),a
        ld d,a                  ; all buffers to their disks
        ld bc,0FF5Fh
        call DOS
        ld a,(vfyoff)           ; COPY /V
        or a
        ld e,0
        jr z,ce0
        dos 2Eh
ce0:    xor a
        ld (vfyoff),a
        ld (dirs),a
        ld (delf),a
        ld a,(iy+S_PPRG)        ; a program that could not start
        ld (iy+S_PPRG),0
        call join
        ld a,(iy+S_PSTG)
        ld (iy+S_PSTG),0
        call join
        ld a,(iy+S_HIN)         ; the pipe's file it has read; the one it wrote is the next one's
        call hdel
        ld a,(iy+S_HOUT)
        ld (iy+S_HIN),a
        ld (iy+S_HOUT),0
        ld a,(brk)
        or a
        jr z,ce1
        ld (iy+S_NST),0
ce1:    ld a,(iy+S_NST)
        or a
        jp nz,nxtcmd
        ld a,(iy+S_HIN)
        ld (iy+S_HIN),0
        call hdel
        ld a,(iy+S_BAT)
        cp 3
        jp z,openb
        ld a,(iy+S_PLINE)
        ld (iy+S_PLINE),0
        call join
        ld a,(iy+S_BAT)
        or a
        jr z,linend
        ld a,(brk)
        or a
        jr z,ce2
        xor a
        ld (brk),a
        ld b,(iy+S_BAT)
        ld (iy+S_BAT),a         ; Ctrl-C at the question ends it too
        push bc
        ld hl,t_term
        call yesno
        pop bc
        jr z,linend
        ld (iy+S_BAT),b
ce2:    dec (iy+S_BAT)          ; 1: more lines; 2: that was the last
        jp z,nextln
batend: ld (iy+S_BAT),0
linend: call bclose
        ld a,(iy+S_PBASE)
        ld (iy+S_PBASE),0
        call join
        ld a,(iy+S_ONCE)
        dec a
        ld b,E_OKCMD
        jp z,shend
        dec a
        ld b,E_BADCM
        jp z,shend

; ---- the prompt ----
prompt: call ready
        call prpt
        ld hl,LBUF
        ld (hl),127
        ex de,hl
        dos 0Ah
        call crlf
        ld hl,LBUF+1
        ld e,(hl)
        ld d,0
        inc hl
        add hl,de
        ld (hl),d
typed:  ld hl,LBUF+2            ; the line, with % in it
        ld (tptr),hl
        ld h,(iy+S_PAGE)        ; no parameters
        inc h
        inc h
        inc h
        ld l,0
        ld (hl),l
        call subst
        jp line

; a batch file starts: its path is in BBUF. Typed, in the process of the line: its redirection goes for all of the
; file. From another batch file, in that one's process: a redirection of the line then only makes the file
openb:  ld a,(iy+S_PLINE)
        ld (iy+S_PLINE),0
        call join
        call bclose
        ld (iy+S_BAT),0
        ld a,(brk)
        or a
        jr nz,batend
        ld d,(iy+S_PAGE)
        inc d
        inc d
        ld e,0
        ld a,1                  ; not for the commands to inherit
        dos 43h
        or a
        jp nz,err
        ld (iy+S_BH),b
        ld (iy+S_BN),0
        ld (iy+S_BN+1),0
        ld (iy+S_BAT),1

; ---- the next line of the batch file ----
nextln: ld (iy+S_BAT),1
        ld sp,(stktop)
        call ready
        call subst
        ld hl,n_echo
        call ison
        jr nz,line
        call prpt
        ld hl,LINE
        call puts
        call crlf

; ---- a line, in LINE ----
line:   dos 60h
        or a
        jp nz,err
        ld a,(iy+S_BAT)
        or a
        ld a,b
        jr z,ln1
        ld (iy+S_PLINE),a
        jr ln2
ln1:    ld (iy+S_PBASE),a
ln2:    ld d,(iy+S_PAGE)
        inc d
        inc d
        inc d
        ld e,80h
        ld (iy+S_NEXT),e
        ld hl,n_red
        push de
        call ison
        pop de
        ld hl,LINE
        jp nz,plain

; the line to CMDL: its commands, each with a 0 behind it, their number in S_NST; what < > >> name, out of the line
; and into INNAME, OUTNAM
        xor a
        ld (redin),a
        ld (redout),a
        ld (quote),a
        inc a
        ld (kflag),a            ; 5Dh: no upper case
        ld b,a
rd1:    ld a,(hl)
        or a
        jr z,rdend
        push bc
        push de
        push hl
        call chkchr
        pop hl
        pop de
        pop bc
        ld a,(hl)
        jr nz,rdput             ; half of a 16-bit character
        cp '"'
        jr nz,rd2
        ld a,(quote)
        cpl
        ld (quote),a
        ld a,(hl)
        jr rdput
rd2:    ld c,a
        ld a,(quote)
        or a
        ld a,c
        jr nz,rdput
        cp '|'
        jr nz,rd3
        xor a
        inc b
        jr rdput
rd3:    cp '<'
        jr z,rdin
        cp '>'
        jr z,rdout
rdput:  ld (de),a
        inc de
        inc hl
        jr rd1
rdin:   ld a,1
        ld (redin),a
        push de
        ld de,INNAME
rdname: push bc
        inc hl
        call skpbl
        push de
        ex de,hl
        push de
        ld b,0
        dos 5Bh
        pop hl                  ; the name: from HL to DE
        ex de,hl
        or a
        sbc hl,de
        ld b,h
        ld c,l
        ex de,hl
        pop de
        jr z,rdn1               ; none: refused when it is opened
        ldir
rdn1:   xor a
        ld (de),a
        pop bc
        pop de
        jr rd1
rdout:  push de
        ld de,OUTNAM
        inc hl
        ld a,(hl)
        cp '>'
        ld a,2
        jr z,rdo1
        dec a
        dec hl
rdo1:   ld (redout),a
        jr rdname
rdend:  ld (de),a
        ld (iy+S_NST),b
        ; output before input
        ld a,(redout)
        or a
        jr z,ri1
        ld b,1
        dos 45h
        ld a,(redout)
        dec a
        jr z,ro1
        ld de,OUTNAM
        ld a,6                  ; >>: to the end of the file, if it is there
        dos 43h
        cp E_NOFIL
        jr z,ro1
        or a
        jr nz,roerr
        ld de,0
        ld h,d
        ld l,d
        ld a,2
        dos 4Ah
        jr ri1
ro1:    ld de,OUTNAM
        ld a,6
        ld b,0
        dos 44h
        or a
        jr z,ri1
roerr:  push af                 ; no output any more: back to the line's parent first
        ld a,(iy+S_PLINE)
        ld (iy+S_PLINE),0
        or a
        jr nz,ro2
        ld a,(iy+S_PBASE)
        ld (iy+S_PBASE),0
ro2:    call join
        pop af
        jr rierr
ri1:    ld a,(redin)
        or a
        jr z,nxtcmd
        ld b,0
        dos 45h
        ld de,INNAME
        ld a,5
        dos 43h
        or a
        jr z,nxtcmd
rierr:  ld hl,t_rederr
pferr:  ld (iy+S_NST),0
        ld (errpfx),hl
        jp err

plain:  call strcpy
        ld (iy+S_NST),1

; ---- the next command of the line ----
nxtcmd: ld sp,(stktop)
        ld h,(iy+S_PAGE)
        inc h
        inc h
        inc h
        ld l,(iy+S_NEXT)
        ld de,LINE
        call strcpy
        ld (iy+S_NEXT),l
        dec (iy+S_NST)
        jr z,nc1
        call mktemp             ; not the last: its output into a file, the next one's input
        ld hl,t_pipe
        jr nz,pferr
        ld (iy+S_HOUT),b
nc1:    ld a,(iy+S_HIN)
        or (iy+S_HOUT)
        jp z,runcmd
        ld a,(iy+S_HIN)
        or a
        jr z,nc2
        ld b,a                  ; what was written, from its start
        xor a
        ld d,a
        ld e,a
        ld h,a
        ld l,a
        dos 4Ah
nc2:    dos 60h
        or a
        jp nz,err
        ld (iy+S_PSTG),b
        ld a,(iy+S_HIN)
        ld b,0
        call pipeto
        ld a,(iy+S_HOUT)
        ld b,1
        call pipeto
        jp runcmd
; handle B becomes a copy of A, if there is one
pipeto: or a
        ret z
        push af
        dos 45h
        pop bc
        dos 47h
        ret

; a new file %PIPExxx.$$$ where TEMP says: B its handle, or NZ and the error
mktemp: ld hl,n_temp
        call getenv
        ld de,PBUF
        call strcpy
        call addsep
        push de
        ld hl,t_tmpnm
        call strcpy
        pop hl
        ld de,7
        add hl,de               ; its last digit
        ld b,0
mt1:    push bc
        push hl
        ld de,PBUF
        ld bc,8044h             ; a new one only
        ld a,4                  ; for the commands to inherit
        call DOS
        pop hl
        or a
        jr nz,mt2
        pop hl
        ret
mt2:    pop bc
        cp E_FILEX
        ret nz
        djnz mt3
        or a
        ret
mt3:    push hl
mt4:    inc (hl)
        ld a,(hl)
        cp '9'+1
        jr nz,mt5
        ld (hl),'0'
        dec hl
        jr mt4
mt5:    pop hl
        jr mt1

join:   or a                    ; back to process A, unless 0
        ret z
        ld b,a
        dos 61h
        ret
hdel:   or a                    ; delete the file with handle A, unless 0
        ret z
        ld b,a
        dos 52h
        ret
bclose: ld a,(iy+S_BH)
        ld (iy+S_BH),0
        or a
        ret z
        ld b,a
        dos 45h
        ret

; the prompt: "A>", or with PROMPT ON "A:\DIR>"; an empty line in front if a program ran
prpt:   ld a,(iy+S_RAN)
        or a
        call nz,crlf
        ld (iy+S_RAN),0
        ld hl,n_prmt
        call ison
        jr z,pt1
        call curdrv
        call putc
        jr pt2
pt1:    ld b,0
        call curdir
        ld hl,PBUF
        call puts
pt2:    ld a,'>'
        jp putc

; the current directory of drive B, "A:\DIR", in PBUF; NZ: error A
curdir: push bc
        ld a,b
        add a,'A'-1
        cp 'A'
        call c,curdrv
        ld hl,PBUF
        ld (hl),a
        inc hl
        ld (hl),':'
        inc hl
        ld (hl),5Ch
        inc hl
        ex de,hl
        pop bc
        dos 59h
        or a
        ret

; ---- a line read, % replaced: typed, from (tptr); in a batch file, from the file. Into LINE ----
subst:  xor a
        ld (toolng),a
        ld de,LINE
sb1:    push de
        call getch
        pop de
sb1a:   or a
        jr z,sbend
        cp '%'
        jr z,sb2
        call sbput
        jr sb1
sbend:  ld (de),a
        ld a,(toolng)
        or a
        ret z
        ld a,E_BUFUL
        jp err
sbput:  ld (de),a               ; at most 127
        inc e
        ret nz
        dec e
        ld a,e
        ld (toolng),a
        ret
; %0-%9 a parameter; %% a %; %NAME% an item of the environment; else the % is left out
sb2:    push de
        call getch
        pop de
        cp '%'
        jr nz,sb3
        call sbput
        jr sb1
sb3:    cp '0'
        jr c,sb4
        cp '9'+1
        jr c,sbparm
sb4:    ld hl,PBUF              ; the name, up to the next %
sb5:    ld (hl),a
        inc hl
        ld (hl),0
        call notnam
        jr nc,sb6
        push de
        push hl
        call getch
        pop hl
        pop de
        jr sb5
sb6:    cp '%'
        jr nz,sb7
        dec hl
        ld (hl),0
        push de
        ld hl,PBUF
        call getenv
        pop de
        call sbstr
        jr sb1
sb7:    push af                 ; no name: the characters as they are
        dec hl
        ld (hl),0
        ld hl,PBUF
        call sbstr
        pop af
        jr sb1a
sbstr:  ld a,(hl)
        or a
        ret z
        call sbput
        inc hl
        jr sbstr

; CY: A can be in an item's name (PBUF has room for a whole line)
notnam: cp '!'
        ccf
        ret nc
        cp '%'
        jr z,nn1
        push hl
        push bc
        ld hl,t_nonam
        ld bc,NNONAM
        cpir
        pop bc
        pop hl
        scf
        ret nz
nn1:    or a
        ret
t_nonam: db ':;.,=+<>()|/',34,'[]',5Ch
NNONAM  equ $-t_nonam

; parameter A of PARM: between separators; in "..." they do not count, and the second " is left out. With no second
; one, everything from the first on is the parameter, and every later one (as the original has it)
sbparm: sub '0'
        ld c,a
        ld h,(iy+S_PAGE)
        inc h
        inc h
        inc h
        ld l,0
        ld a,(hl)
        or a
        jp z,sb1
sp1:    push de                 ; one parameter: copied, and taken back if it is not the one
        ld b,0
sp2:    ld a,(hl)
        or a
        jr z,sp4
        cp '"'
        jr nz,sp3
        ld a,b
        cpl
        ld b,a
        or a
        ld a,(hl)
        jr z,sp3b
        jr sp3a
sp3:    call issep
        jr nz,sp3a
        inc b
        dec b
        jr z,sp5
sp3a:   call sbput
sp3b:   inc hl
        jr sp2
sp4:    pop hl                  ; the line's end: ours, or a parameter that is not there
        ld a,b
        or a
        jr nz,sp6
        ld a,c
        or a
        jr z,sp6
        ex de,hl
        jr sp6
sp5:    ld a,c
        or a
        jr z,sp5a
        pop de
        dec c
        call sepskp
        jr sp1
sp5a:   pop hl
sp6:    jp sb1

; the next character of the line, 0 at its end. A batch file: its lines end with CR (LF is left out), the file with 1Ah
; or its end; S_BAT = 2 then
getch:  ld a,(iy+S_BAT)
        or a
        jr nz,gb1
        ld hl,(tptr)
        ld a,(hl)
        inc hl
        ld (tptr),hl
        or a
        ret
gb1:    ld a,(iy+S_BN)
        or (iy+S_BN+1)
        jr nz,gb3
        ld a,(iy+S_BH)
        or a
        jr z,gbeof
        push af
        ld de,wrongd
        dos 64h
        pop bc
        ld d,(iy+S_PAGE)
        inc d
        inc d
        ld e,0
        ld (iy+S_BP),e
        ld hl,256
        dos 48h
        push af
        push hl
        ld de,0
        dos 64h
        pop hl
        pop af
        or a
        jr nz,gbeof
        ld (iy+S_BN),l
        ld (iy+S_BN+1),h
        ld a,h                  ; less than asked for: the end, the file is not needed any more
        or a
        call z,bclose
gb3:    ld h,(iy+S_PAGE)
        inc h
        inc h
        ld l,(iy+S_BP)
        inc (iy+S_BP)
        ld a,(iy+S_BN)
        or a
        jr nz,gb4
        dec (iy+S_BN+1)
gb4:    dec (iy+S_BN)
        ld a,(hl)
        cp 10
        jr z,gb1
        cp 13
        jr z,gbeol
        cp 1Ah
        jr z,gbeof
        or a
        ret nz
gbeof:  call bclose
        ld (iy+S_BN),0
        ld (iy+S_BN+1),0
        ld (iy+S_BAT),2
gbeol:  xor a
        ret

; 64h's routine while the batch file is read: the wrong disk is in the drive (B). [P the command manual]
wrongd: cp E_WDISK
        jr z,wd1
        cp E_WFILE
        ld a,0                  ; any other error: the system asks
        ret nz
wd1:    push bc
        call prt
        db 13,10,"Insert disk for batch file in drive ",0
        pop af
        add a,'A'-1
        call putc
        ld a,':'
        call putc
        call prt
        db 13,10,"Press any key to continue... ",0
        call nokeys
        dos 8
        call crlf
        ld a,2                  ; again
        ret

t_term: db "Terminate batch file (Y/N)? ",0
t_rederr: db "Redirection error: ",0
t_pipe: db "Piping error: ",0
t_tmpnm: db "%PIPE000.$$$",0            ; [P the command manual]
