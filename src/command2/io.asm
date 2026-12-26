; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: output, errors, questions, numbers, the environment. Included by shell.asm.

; A to the screen (or where the line sends it); all registers kept. With /P: a pause when the screen is full
putc:   push af
        push bc
        push de
        push hl
        ld e,a
        push af
        dos 2
        pop af
        ld hl,prows
        inc (hl)
        dec (hl)
        jr z,pc9
        cp 13
        jr z,pc1
        cp 10
        jr z,pc2
        cp ' '
        jr c,pc9
        ld hl,pgcol
        inc (hl)
        ld a,(pcols)
        cp (hl)
        jr nz,pc9
        ld (hl),0               ; the line is full: the next one
        jr pc2
pc1:    xor a
        ld (pgcol),a
        jr pc9
pc2:    ld hl,pgcnt
        inc (hl)
        ld a,(prows)
        cp (hl)
        jr nz,pc9
        ld (hl),0
        push af
        xor a
        ld (prows),a
        call anykey
        pop af
        ld (prows),a
pc9:    pop hl
        pop de
        pop bc
        pop af
        ret

; keys typed before the question do not answer it
nokeys: dos 0Bh
        or a
        ret z
        dos 8
        jr nokeys

anykey: call prt
        db "Press any key to continue ",0
        call nokeys
        dos 1
crlf:   call prt
        db 13,10,0
        ret

puts:   ld a,(hl)
        or a
        ret z
        call putc
        inc hl
        jr puts
; the string behind the call
prt:    ex (sp),hl
        push af
        call puts
        pop af
        inc hl
        ex (sp),hl
        ret

; "*** text", for error A
prerr:  cp E_OKCMD
        ret z
        cp E_INERR
        jr c,pe1
        cp E_STOP+1
        jr nc,pe1
        push af
        ld hl,brk
        ld (hl),1
        ld a,1                  ; these are for the screen: the redirected output may be what is full
        ld b,0
        dos 70h
        ld a,b
        ld (oldred),a
        pop af
        push af
        cp E_ABORT
        call nz,crlf            ; from the middle of a line
        pop af
        call pe1
        ld a,(oldred)
        ld b,a
        ld a,1
        dos 70h
        ret
pe1:    push af
        call prt
        db 13,10,"*** ",0
        ld a,(errpfx+1)
        or a
        ld hl,(errpfx)
        call nz,puts
        pop af
        push af
        ld hl,t_inerr           ; the kernel's own words for these two are others
        cp E_INERR
        jr z,pe3
        ld hl,t_outer
        cp E_INERR+1
        jr z,pe3
        call errtxt
        jr pe4
pe3:    call puts
pe4:    pop af
        cp E_INERR              ; these two have a reason
        jr c,pe2
        cp E_ABORT
        jr nc,pe2
        ld a,(code2)
        or a
        jr z,pe2
        call prt
        db ": ",0
        call errtxt
pe2:    jp crlf
t_inerr: db "Standard input error",0
t_outer: db "Standard output error",0
errtxt: ld b,a
        ld de,EBUF
        dos 66h
        ld hl,EBUF
        jp puts

; "NAME -- text": error A for the file in the block at DE; the list goes on
nerr:   push af
        ex de,hl
        inc hl
        call puts
        call prt
        db " -- ",0
        pop af
        call errtxt
        jp crlf

; the question at HL until the answer is Y or N; Z: yes
yesno:  push hl
        call puts
        call nokeys
        dos 1
        push af
        call crlf
        pop af
        pop hl
        call upper
        cp 'Y'
        ret z
        cp 'N'
        jr nz,yesno
        or a
        ret

upper:  cp 'a'
        ret c
        cp 'z'+1
        ret nc
        sub 32
        ret

; Z: A is a blank, tab, or ; , =
issep:  cp ' '
        ret z
        cp 9
        ret z
        cp ';'
        ret z
        cp ','
        ret z
        cp '='
        ret
isbl:   cp ' '
        ret z
        cp 9
        ret
skpsep: ld a,(hl)               ; all of them
        call issep
        ret nz
        inc hl
        jr skpsep
skpbl:  ld a,(hl)
        call isbl
        ret nz
        inc hl
        jr skpbl
sepskp: call skpbl              ; one separator, with the blanks around it
        call issep
        ret nz
        inc hl
        jr skpbl

; the character at HL by 5Dh, its state in (kflag): (chr); NZ: a byte of a 16-bit character
chkchr: ld e,(hl)
        ld a,(kflag)
        ld d,a
        dos 5Dh
        ld a,e
        ld (chr),a
        ld a,d
        ld (kflag),a
        and 6
        ret

; DE at the end of a path in PBUF: a \ behind it, if it needs one
addsep: xor a
        ld (de),a
        ld hl,PBUF
        sbc hl,de
        ret z
        dec de
        ld a,(de)
        inc de
        cp ':'
        ret z
        cp 5Ch
        ret z
        ld a,5Ch
        ld (de),a
        inc de
        xor a
        ld (de),a
        ret

; nothing may be left of the parameters at HL
noargs: call skpsep
noarg1: ld a,(hl)
        or a
        ret z
        ld a,E_INP
        jp err

; the number at HL in DE, HL behind it; over 65535: "Invalid parameter"
getnum: ld a,(hl)
        sub '0'
        cp 10
        jr nc,badnum
        ld de,0
gn1:    ld a,(hl)
        sub '0'
        cp 10
        ret nc
        inc hl
        push hl
        ld h,d
        ld l,e
        add hl,hl
        jr c,gnbig
        add hl,hl
        jr c,gnbig
        add hl,de
        jr c,gnbig
        add hl,hl
        jr c,gnbig
        ld e,a
        ld d,0
        add hl,de
        jr c,gnbig
        ex de,hl
        pop hl
        jr gn1
gnbig:  ld a,E_IPARM
        jp err
badnum: ld a,E_BADNO
        jp err

; the number DE:HL, right in B places (0: as short as it is)
prnum16: ld de,0
        ld b,d
prnum:  ld a,b
        ld (nwid),a
        ld ix,NBUF+11
        ld (ix+0),0
        ld c,0                  ; how many digits
pn1:    push bc
        ld b,32                 ; DE:HL / 10, A the rest
        xor a
pn2:    add hl,hl
        ex de,hl
        adc hl,hl
        ex de,hl
        rla
        cp 10
        jr c,pn3
        sub 10
        inc l
pn3:    djnz pn2
        pop bc
        add a,'0'
        dec ix
        ld (ix+0),a
        inc c
        ld a,d
        or e
        or h
        or l
        jr nz,pn1
        ld a,(nwid)
        sub c
        jr c,pn5
        jr z,pn5
        ld b,a
        call blanks
pn5:    push ix
        pop hl
        jp puts
blanks: ld a,' '                ; B of them
        call putc
        djnz blanks
        ret
; A in two digits
pr2:    ld h,'0'-1
p21:    inc h
        sub 10
        jr nc,p21
        add a,'0'+10
        push af
        ld a,h
        call putc
        pop af
        jp putc

; ---- the environment ----
getenv: ld de,ENVV              ; the item with name HL: HL = its value; Z: there is none
        ld b,255
        xor a
        ld (de),a
        dos 6Bh
        ld hl,ENVV
        ld a,(hl)
        or a
        ret
delenv: ld de,zero
setenv: dos 6Ch                 ; name HL, value DE; A the error
        or a
        ret
delprog: ld hl,n_parm
        call delenv
        ld hl,n_prog
        jr delenv
; Z: the item with name HL is ON
ison:   call getenv
        ld de,t_on
eqstr:  ld a,(hl)               ; Z: the string at HL is the one at DE, but for upper and lower case
        call upper
        ld b,a
        ld a,(de)
        cp b
        ret nz
        inc hl
        inc de
        or a
        jr nz,eqstr
        ret
zero:   db 0
