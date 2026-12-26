; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: COPY and CONCAT (docs/command2/files.md). Included by shell.asm.
;
; COPY reads as many files as fit below our stack before it writes the first, so that a copy with one drive asks for few disk
; changes and a file is always open when its target is made: that is how a copy onto itself is noticed. The files
; read stand in the buffer one behind the other: R_SIZE bytes and the data, which starts at a multiple of 512, so that
; whole sectors go to and from the disk in as few pieces as can be.

R_FIB   equ 0                   ; the source's block
R_OPT   equ 64                  ; its options
R_HND   equ 65                  ; its handle
R_LEN   equ 66                  ; how much was read
R_MORE  equ 68                  ; not 0: there is more (only in the last one)
R_SIZE  equ 69
CREC    equ CBUF-R_SIZE         ; the first one
CMAX    equ 32                  ; files at a time

c_copy: ld a,O_H+O_P+O_A+O_B+O_V+O_T
        call needspecs
        call getdest
        call vfyon
        call creset
        ld hl,0
        ld (copied),hl
        ld hl,h_copy
        call foreach
        call cflush
        ld a,(nmshow)
        or a
        ret z
        ld hl,(copied)
        ld de,0
        ld b,7
        push hl
        call prnum
        pop hl
        dec hl
        ld a,h
        or l
        jr nz,cp1
        call prt
        db " file copied",13,10,0
        ret
cp1:    call prt
        db " files copied",13,10,0
        ret

; the destination at HL: DEST, its options in (dopt); nothing but it
getdest: ld (iy+S_DIRTY),1       ; the buffer takes the copy of us too
        xor a
        ld (dopt),a
        ld (ddir),a
        ld (dmade),a
        ld (nmshow),a
        call parsew
        ld a,(hl)
        jr nz,gd1
        or a
        jr nz,gdbad
gd1:    ld de,DEST
        ld a,b
        or c
        jr z,gd2
        ldir
gd2:    xor a
        ld (de),a
        ld a,(sflag)
        ld (dflag),a
gd3:    call skpsep
        or a
        ret z
        cp '/'
        jr nz,gdbad
        call getopt
        ld b,a
        and O_A+O_B
        jr z,gd4
        ld a,(dopt)
        or b
        ld (dopt),a
        jr gd3
gd4:    ld a,(gopt)
        or b
        ld (gopt),a
        jr gd3
gdbad:  ld a,E_IPATH
        jp err

; /V: written and read back, until the command is done (cmdend puts it back)
vfyon:  ld a,(gopt)
        and O_V
        ret z
        dos 58h
        ld a,b
        or a
        ret nz
        ld e,1
        dos 2Eh
        ld a,1
        ld (vfyoff),a
        ret

; one file: read behind those before it
h_copy: call several
        ld (nmshow),a
        ld a,(cn)
        cp CMAX
        jr nc,hc1
        ld hl,(cpos)            ; room for it and a little of its data
        ld de,R_SIZE+512
        add hl,de
        ld de,(cend)
        or a
        sbc hl,de
        jr c,hc2
hc1:    call cflush
hc2:    ld de,FIB
        ld a,1
        dos 43h
        or a
        jr z,hc3
        ld b,a
        ld a,(cn)               ; no more handles: those we have first
        or a
        ld a,b
        ret z
        jr hc1
hc3:    ld hl,FIB
        ld de,(cpos)
        push de
        pop ix
        push bc
        ld bc,64
        ldir
        pop bc
        ld a,(sopt)
        ld (ix+R_OPT),a
        ld (ix+R_HND),b
        ld de,(cpos)
        ld hl,R_SIZE
        add hl,de
        ld (rbase),hl
        call rdata
        ld (ix+R_LEN),l
        ld (ix+R_LEN+1),h
        ld (ix+R_MORE),a
        ld de,(rbase)
        add hl,de
        call cround
        ld (cpos),hl
        ld hl,cn
        inc (hl)
        or a
        call nz,cflush
        xor a
        ret

; read the file of record IX to (rbase) up to CEND: HL how much, A not 0 if there is more
rdata:  ld hl,(rbase)
rd10:   ex de,hl                ; DE where to
        ld hl,(cend)
        or a
        sbc hl,de
        ld a,1
        jr z,rd13
        push de
        ld b,(ix+R_HND)
        push ix
        dos 48h
        pop ix
        pop de
        cp E_EOF
        jr z,rd12
        or a
        jr nz,rd15
        ld a,(ix+R_OPT)
        ld c,O_B
        call isasc1
        jr nz,rd11
        ld b,h                  ; text: to the first 1Ah
        ld c,l
        push hl
        ld h,d
        ld l,e
        ld a,1Ah
        cpir
        pop bc
        jr z,rd14
        ld h,b
        ld l,c
rd11:   add hl,de
        jr rd10
rd14:   dec hl
        ex de,hl
rd12:   xor a
rd13:   ld hl,(rbase)
        ex de,hl
        or a
        push af
        sbc hl,de
        pop af
        ret
rd15:   jp err

; HL = where the record behind the data that end at HL stands
cround: ld de,R_SIZE+511
        add hl,de
        res 0,h
        ld l,0
        ld de,0-R_SIZE
        add hl,de
        ret

creset: ld hl,CREC
        ld (cpos),hl
        xor a
        ld (cn),a
        ld de,t_nul             ; a handle kept for the target
        ld a,3
        dos 43h
        or a
        ret nz
        ld a,b
        ld (spare),a
        ret
t_nul:  db "NUL",0

; write all that was read
cflush: ld a,(cn)
        or a
        ret z
        ld a,(spare)
        ld b,a
        dos 45h
        ld ix,CREC
        ld a,(cn)
cf1:    push af
        push ix
        call cwrite
        pop ix
        ld b,(ix+R_HND)
        push ix
        dos 45h
        pop ix
        ld l,(ix+R_LEN)
        ld h,(ix+R_LEN+1)
        ld de,R_SIZE
        add hl,de
        ex de,hl
        add ix,de
        push ix
        pop hl
        call cround
        push hl
        pop ix
        pop af
        dec a
        jr nz,cf1
        jp creset

; the file of record IX to its target
cwrite: ld a,(dmade)            ; one name for several files: only the first
        or a
        jr z,cw1
        ld de,FIB2
        ld a,E_OVDEST
        jp nerr
cw1:    push ix
        pop hl
        ld (srcfib),hl
        call mkdest
        or a
        jr z,cw4
        cp E_FOPEN              ; in use: by this very copy?
        jr nz,cw2
        ld ix,(srcfib)
        ld b,(ix+R_HND)
        ld de,FIB2
        dos 4Ch
        ld a,b
        or a
        ld a,E_COPY
        jr nz,cw3
        ld a,E_FOPEN
cw3:    ld de,FIB2
        jp nerr
cw2:    cp E_FILEX              ; these come with the entry that is in the way
        jr z,cw3
        cp E_DIRX
        jr z,cw3
        cp 0CDh
        jr z,cw3
        cp 0D1h
        jr z,cw3
        ld de,(srcfib)
        jp nerr
cw4:    ld a,(ddir)             ; a plain name takes one file; a device any number
        ld b,a
        ld a,(dflag)
        and 20h
        or b
        jr nz,cw5
        ld a,(dflag)
        and 18h
        jr z,cw5
        ld a,(FIB2+14)
        cpl
        and 80h
        ld (dmade),a
cw5:    ld a,(nmshow)
        or a
        jr z,cw6
        ld hl,(srcfib)
        inc hl
        call ec1
cw6:    ld de,FIB2
        ld a,2
        dos 43h
        or a
        ld de,(srcfib)
        jp nz,nerr
        ld a,b
        ld (dhnd),a
        ld (delf),a
        ld ix,(srcfib)
        ld l,(ix+R_LEN)
        ld h,(ix+R_LEN+1)
        ld de,R_SIZE
        push hl
        push ix
        pop hl
        add hl,de
        ex de,hl
        pop hl
cw7:    ld a,h
        or l
        jr z,cw7a
        ld a,(dhnd)
        ld b,a
        push ix
        dos 49h
        pop ix
        or a
        jp nz,err
cw7a:   ld a,(ix+R_MORE)
        or a
        jr z,cw8
        push ix                 ; the rest of a large file: the whole buffer behind its record
        pop hl
        ld de,CREC
        or a
        sbc hl,de
        jr z,cw7b
        push ix
        pop hl
        ld bc,R_SIZE
        ldir
        ld ix,CREC
        ld (srcfib),ix
cw7b:   ld hl,CBUF
        ld (rbase),hl
        call rdata
        ld (ix+R_MORE),a
        ld de,(rbase)
        jr cw7
cw8:    ld a,(dopt)             ; a text file: a 1Ah behind it
        ld c,O_B
        call isasc1
        call z,wrta1
        ld a,(gopt)             ; (a device's block has the time it was found)
        and O_T
        jr nz,cw9
        ld l,(ix+17)
        ld h,(ix+18)
        ld e,(ix+15)
        ld d,(ix+16)
        push de
        pop ix
        ld a,(dhnd)
        ld b,a
        ld a,1
        dos 56h
cw9:    call dclose
        ld hl,(copied)
        inc hl
        ld (copied),hl
        ld ix,(srcfib)          ; (a record that moved: it was the last)
        ret
; the target is done
dclose: ld a,(dhnd)
        ld b,a
        push bc
        dos 46h
        pop bc
        or a
        jp nz,err
        dos 45h
        xor a
        ld (delf),a
        ret
wrta1:  ld de,t_1a
        ld hl,1
        ld a,(dhnd)
        ld b,a
        push ix
        dos 49h
        pop ix
        or a
        ret z
        jp err
t_1a:   db 1Ah

; a target for the source block HL: FIB2, A the error
mkdest: ld (tmpl),hl
        ld a,(ddir)
        or a
        ld de,DFIB
        jr nz,md1
        ld de,DEST
        call md1
        cp E_DIRX
        ret nz
        ld b,a
        ld a,(dflag)
        and 20h
        ld a,b
        ret nz
        ld hl,FIB2              ; it is a directory: a file of the source's name in there, from now on
        ld de,DFIB
        ld bc,64
        ldir
        ld a,1
        ld (ddir),a
        ld de,DFIB
md1:    push de
        ld hl,(tmpl)
        ld de,FIB2
        ld bc,64
        ldir
        pop de
        ld hl,zero
        ld b,0
        ld ix,FIB2
        dos 42h
        ret

; an error ends the command while a target is open: it is not left there
killdst: ld a,(delf)
        or a
        ret z
        ld b,a
        xor a
        ld (delf),a
        dos 45h
        ld de,FIB2
        dos 4Dh
        ret

; CONCAT files file: all in one
c_conc: ld a,O_H+O_P+O_A+O_B+O_V+O_T
        call needspecs
        ld a,(hl)
        or a
        jp z,gsmiss
        call getdest
        call vfyon
        ld hl,CBUF
        ld (cpos),hl
        ld hl,h_conc
        call foreach
        ld a,(dopt)
        ld c,O_A
        call isasc1
        jr nz,cc1
        ld hl,(cpos)            ; (there is room: h_conc writes a full buffer)
        ld (hl),1Ah
        inc hl
        ld (cpos),hl
cc1:    call ccwr
        jp dclose
h_conc: ld a,(dmade)
        or a
        jr nz,hn1
        inc a
        ld (dmade),a
        ld hl,FIB
        call mkdest
        or a
        jp nz,err
        ld de,FIB2
        ld a,2
        dos 43h
        or a
        jp nz,err
        ld a,b
        ld (dhnd),a
        ld (delf),a
hn1:    ld a,(dhnd)             ; the target itself among the files
        ld b,a
        ld de,FIB
        dos 4Ch
        ld a,b
        or a
        ld a,E_NOCAT
        ret nz
        call several
        ld hl,FIB+1
        call nz,ec1
        ld de,FIB
        ld a,1
        dos 43h
        or a
        ret nz
        ; its handle and options where rdata looks for them
        ld a,b
        ld (FIB2+R_HND),a
        ld a,(sopt)
        and O_A+O_B
        jr nz,hn2
        ld a,(gopt)
        and O_A+O_B
        jr nz,hn2
        ld a,O_A                ; text, unless told otherwise
hn2:    ld (FIB2+R_OPT),a
hn3:    ld ix,FIB2
        ld hl,(cpos)
        ld (rbase),hl
        call rdata
        ld de,(rbase)
        add hl,de
        ld (cpos),hl
        push af
        inc h                   ; nearly full
        ld de,(cend)
        or a
        sbc hl,de
        call nc,ccwr
        pop af
        or a
        jr nz,hn3
        ld a,(FIB2+R_HND)
        ld b,a
        dos 45h
        xor a
        ret
; the buffer to the target
ccwr:   ld hl,(cpos)
        ld de,CBUF
        ld (cpos),de
        or a
        sbc hl,de
        ret z
        ld a,(dhnd)
        ld b,a
        dos 49h
        jp ckerr
