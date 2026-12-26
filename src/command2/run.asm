; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: one command, in LINE: a drive, one of ours, a program, a batch file (docs/command2/command-line.md).
; Included by shell.asm.

runcmd: ld hl,LINE
        call skpsep
        ld a,(hl)
        or a
        jp z,cmdend
        ld (wordp),hl
        ex de,hl
        ld b,0
        dos 5Bh                 ; the command word is what can be a path
        ld (argp),de
        ld (wflag),bc           ; C the drive, B the flags
        ld hl,(wordp)
        ex de,hl
        or a
        sbc hl,de
        ld a,l
        or a
        jp z,cmdend             ; a quote or such: nothing at all, as the original
        ld (wlen),a
        bit 0,b
        jr nz,rc2
        ld hl,(argp)            ; a drive, and nothing else
        call skpsep
        ld a,(hl)
        or a
        jr nz,badcmd
        ld a,(wflag)
        dec a
        ld e,a
        dos 0Eh
        dos 65h
        ld a,b
        or a
        jp nz,err
        jp cmdend

rc2:    ld hl,cmdtab            ; one of ours: the whole word
rc3:    ld a,(hl)
        or a
        jr z,extern
        ld b,a                  ; its length, its name, its address
        inc hl
        ld a,(wlen)
        cp b
        jr nz,rc5
        ld de,(wordp)
rc4:    ld a,(de)
        call upper
        cp (hl)
        jr nz,rc5
        inc hl
        inc de
        djnz rc4
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,cmdend            ; a RET ends every command
        push hl
        push de
        ld hl,(argp)
        ret                     ; HL what is behind the word
rc5:    ld e,b
        ld d,0
        add hl,de
        inc hl
        inc hl
        jr rc3

badcmd: ld a,(iy+S_ONCE)         ; the command we were given: no word of ours, the end code says it
        or a
        jr z,bc1
        ld a,(iy+S_BAT)
        or a
        jr nz,bc1
        ld (iy+S_ONCE),2
        jp cmdend
bc1:    ld a,1                  ; to the console, whatever the line says
        ld b,0
        dos 70h
        ld a,E_BADCM
        jp err

; ---- a program or a batch file: where the word says, else here and then along PATH ----
extern: ld a,(wflag+1)
        bit 5,a
        jr nz,badcmd
        ld de,PBUF
        push af
        call try
        pop af
        and 6
        jr nz,badcmd            ; with a drive or a path: only there
        ld hl,n_path
        call getenv
ex1:    call skpsep
        ld a,(hl)
        or a
        jr z,badcmd
        ld de,PBUF
ex2:    ld a,(hl)
        or a
        jr z,ex3
        call issep
        jr z,ex3
        ldi
        jr ex2
ex3:    push hl
        call addsep
        call try
        pop hl
        jr ex1

; the word behind what PBUF has, up to DE; returns if there is no such file
try:    ld hl,(wordp)
        ld a,(wlen)
        ld c,a
        ld b,0
        ldir
        xor a
        ld (de),a
        ld a,(wflag+1)
        bit 4,a
        jr nz,find              ; it has an extension
        push de
        ld hl,t_com
        call strcpy
        call find
        pop de
        ld hl,t_bat
        call strcpy
find:   ld de,PBUF
        ld b,6                  ; hidden ones too
        ld ix,FIB
        dos 40h
        or a
        ret nz
        ld de,FIB+1
        ld hl,NAME11
        dos 5Ch
        ld de,FPATH+3
        dos 5Eh
        ld a,(FIB+25)
        add a,'A'-1
        ld hl,FPATH
        ld (hl),a
        inc hl
        ld (hl),':'
        inc hl
        ld (hl),5Ch
        ld hl,NAME11+8
        ld de,t_com+1
        call is3
        jr z,runcom
        ld hl,NAME11+8
        ld de,t_bat+1
        call is3
        ret nz

; a batch file: it starts when the line is done (openb)
        ld d,(iy+S_PAGE)
        inc d
        inc d
        ld e,0
        ld hl,FPATH
        call strcpy
        ld h,(iy+S_PAGE)        ; %0 the word, then the rest
        inc h
        inc h
        inc h
        ld l,0
        ex de,hl
        ld hl,(wordp)
        ld a,(wlen)
        ld c,a
        ld b,0
        ldir
        ld hl,(argp)
        ld a,(hl)
        call issep
        jr z,bt1
        ld a,' '
        ld (de),a
        inc e
bt1:    ld a,(hl)
        ld (de),a
        inc hl
        inc e
        jp m,bt2                ; (at most 127 and the 0)
        or a
        jr nz,bt1
bt2:    ld e,7Fh
        xor a
        ld (de),a
        ld (iy+S_BAT),3
        jp cmdend

is3:    ld b,3
i31:    ld a,(de)
        cp (hl)
        ret nz
        inc hl
        inc de
        djnz i31
        ret

; a program
runcom: ld (iy+S_RAN),1
        ld a,(iy+S_PAGE)        ; what fits
        ld h,a
        ld l,0
        ld de,TPA+PROGTOP
        or a
        sbc hl,de
        ld de,(FIB+21)
        sbc hl,de
        jr c,rnoram
        ld hl,(FIB+23)
        ld a,h
        or l
        jr z,rp1
rnoram: ld a,E_NORAM
        jp err
rp1:    dos 60h
        or a
        jp nz,err
        ld (iy+S_PPRG),b
        ld de,FIB
        ld a,1
        dos 43h
        or a
        jp nz,err
        push bc
        ld hl,n_prog
        ld de,FPATH
        call setenv
        ld hl,n_parm
        ld de,(argp)
        call setenv
        call settail
        ld de,0
        dos 63h
        pop bc
        ld a,(iy+S_DIRTY)       ; our copy, if COPY has overwritten it
        or a
        call nz,mkcopy
        push iy
        pop hl
        ld de,S_RUN
        add hl,de
        jp (hl)

mkcopy: ld (iy+S_DIRTY),0
        push bc
        ld e,(iy+S_COPY)
        ld d,(iy+S_COPY+1)
        ld hl,TR
        ld bc,TRLEN
        ldir
        pop bc
        ret

; the FCBs and the tail at $0080, from (argp), as every program finds them
settail:
        ld hl,FCB1
        ld de,FCB1+1
        ld bc,TAIL-FCB1-1
        ld (hl),b
        ldir
        ld hl,(argp)
        ld de,FCB1
        call setfcb
        ld de,FCB2
        call setfcb
        ld hl,n_uppr
        call ison
        ld a,0
        jr z,st1
        inc a                   ; UPPER OFF: as typed
st1:    ld (kflag),a
        ld hl,(argp)
        ld de,TAIL+1
        ld b,0
st2:    ld a,(hl)
        or a
        jr z,st3
        push bc
        push de
        push hl
        call chkchr
        pop hl
        pop de
        pop bc
        ld a,(chr)
        ld (de),a
        inc hl
        inc de
        inc b
        jr st2
st3:    ld (de),a
        ld a,b
        ld (TAIL),a
        ret

; the name at HL into the FCB at DE; HL behind it
setfcb: push de
        call skpsep
        ex de,hl
        ld b,0
        dos 5Bh
        ld a,c
        bit 2,b
        jr nz,sf1
        xor a
sf1:    pop bc
        push de
        ld (bc),a
        inc bc
        ld d,b
        ld e,c
        ex de,hl
        dos 5Ch
        pop hl
        ret

t_com:  db ".COM",0
t_bat:  db ".BAT",0
