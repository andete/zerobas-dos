; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: DATE and TIME (docs/command2/system.md), and dates and times as DIR shows them too. Included by shell.asm.

c_date: call dform
        call skpsep
        ld a,(hl)
        or a
        jr nz,da2
        call prt
        db "Current date is ",0
        dos 2Ah
        ld c,a                  ; the day of the week, 0 Sunday
        add a,a
        add a,c
        ld c,a
        ld b,0
        push hl
        push de
        ld hl,t_days
        add hl,bc
        ld b,3
da1:    ld a,(hl)
        call putc
        inc hl
        djnz da1
        ld a,' '
        call putc
        pop de
        pop hl
        ld a,1                  ; all four digits of the year
        call prdate
        call crlf
da1a:   call prt
        db "Enter new date",0
        ld hl,n_date
        call getenv
        jr z,da1b
        call prt
        db " (",0
        call puts
        ld a,')'
        call putc
da1b:   call prt
        db ": ",0
        call askl
        ret z
da2:    push hl
        dos 2Ah                 ; what is left out stays
        ld (num1),hl
        ld l,d
        ld h,0
        ld (num2),hl
        ld l,e
        ld (num3),hl
        pop hl
        ld b,3
        ld ix,dorder
da3:    ld e,(ix+0)             ; which of the three comes now
        inc ix
        ld d,0
        push hl
        ld hl,num1
        add hl,de
        ex de,hl
        pop hl
        push bc
        call dfield
        pop bc
        jr c,da5
        djnz da4
        call skpbl
        ld a,(hl)
        or a
        jr nz,da5
        ld hl,(num1)            ; 80-99 are 1980-1999, less is 2000 and on [M gaps]
        ld de,100
        or a
        sbc hl,de
        add hl,de
        jr nc,da6
        ld a,l
        cp 80
        ld de,1900
        jr nc,da3a
        ld de,2000
da3a:   add hl,de
da6:    ld a,(num2)
        ld d,a
        ld a,(num3)
        ld e,a
        ld a,(num2+1)
        ld b,a
        ld a,(num3+1)
        or b
        jr nz,da5
        dos 2Bh
        or a
        ret z
da5:    ld a,E_IDATE
        call prerr
        jp da1a
da4:    call dsep
        jr nc,da3
        jr da5

; a number of the line at HL to (DE); none there: (DE) stays. CY: too large
dfield: call skpbl
        ld a,(hl)
        sub '0'
        cp 10
        ret nc
        push de
        ex de,hl
        ld hl,0
df1:    ld a,(de)
        sub '0'
        cp 10
        jr nc,df2
        inc de
        push de
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        ld e,a
        ld d,0
        add hl,de
        pop de
        ld a,h
        cp 28h                  ; (over 10000 in the end)
        jr c,df1
        pop de
        scf
        ret
df2:    ex de,hl
        ld b,d
        ld c,e
        pop de
        ld a,c
        ld (de),a
        inc de
        ld a,b
        ld (de),a
        or a
        ret
; a separator at HL, blanks around it; CY: none
dsep:   ld c,(hl)
        call skpbl
        ld de,t_seps
ds1:    ld a,(de)
        or a
        jr z,ds2
        cp (hl)
        inc de
        jr nz,ds1
        inc hl
        ret                     ; (NC: equal)
ds2:    ld a,c                  ; blanks alone will do
        call isbl
        ret z
        scf
        ret
t_seps: db ",-./:",0

; a line typed, into LBUF: HL its text, Z: nothing
askl:   ld hl,LBUF
        ld (hl),80
        ex de,hl
        dos 0Ah
        call crlf
        ld hl,LBUF+1
        ld e,(hl)
        ld d,0
        inc hl
        push hl
        add hl,de
        ld (hl),d
        pop hl
        ld a,e
        or a
        ret

; the order of day, month and year by the item DATE: its first letter, D, M or Y; else by the
; country's form. HL kept
dform:  push hl
        ld hl,n_date
        call getenv
        call upper
        cp 'Y'
        jr z,dm0
        cp 'M'
        jr z,dm0
        cp 'D'
        jr z,dm0
        push de
        push bc
        call cform
        pop bc
        pop de
        ld a,(hl)
        call upper
dm0:    ld hl,t_oymd
        cp 'D'
        jr nz,dm1
        ld hl,t_odmy
dm1:    cp 'M'
        jr nz,dm2
        ld hl,t_omdy
dm2:    ld de,dorder
        ld bc,3
        ldir
        pop hl
        ret
t_oymd: db 0,2,4                ; the year in num1, the month in num2, the day in num3
t_omdy: db 2,4,0
t_odmy: db 4,2,0

; the date: HL year, D month, E day; A: 1 four digits for the year, 0 two
prdate: ld (num1),hl
        ld c,a
        ld l,d
        ld h,0
        ld (num2),hl
        ld l,e
        ld (num3),hl
        ld hl,dorder
        ld b,3
dd1:    push bc
        push hl
        ld e,(hl)
        ld d,0
        ld hl,num1
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,e
        or c
        cp 1
        jr nz,dd2
        ld b,4
        ld d,0
        ld e,d
        call prnum
        jr dd3
dd2:    ld de,-100
dd2a:   add hl,de
        jr c,dd2a
        ld a,l
        add a,100
        call pr2
dd3:    pop hl
        pop bc
        inc hl
        dec b
        ret z
        ld a,'-'
        call putc
        jr dd1

c_time: call skpsep
        ld a,(hl)
        or a
        jr nz,ti2
        call prt
        db "Current time is ",0         ; [M gaps]
        dos 2Ch
        ld a,d
        ld (numcs),a
        ld a,1                  ; with the seconds
        call prtime
        call crlf
ti1:    call prt
        db "Enter new time: ",0
        call askl
        ret z
ti2:    push hl
        dos 2Ch
        ld a,h                  ; hour, minutes, seconds, 1/100: what is left out stays
        ld (num1),a
        ld a,l
        ld (num2),a
        ld a,d
        ld (num3),a
        ld a,e
        ld (num4),a
        xor a
        ld (num1+1),a
        ld (num2+1),a
        ld (num3+1),a
        ld (num4+1),a
        pop hl
        ld de,num1
        ld b,4
ti3:    push bc
        push de
        call dfield
        pop de
        pop bc
        jr c,ti5
        inc de
        inc de
        push de
        push bc
        call skpbl
        call upper
        cp 'A'
        jr z,tiap
        cp 'P'
        jr z,tiap
        or a
        jr z,tiend
        call dsep
        pop bc
        pop de
        jr c,ti5
        djnz ti3
ti5:    ld a,E_ITIME
        call prerr
        jr ti1
tiap:   ld b,a                  ; a or p: 12 is 0
        inc hl
        ld a,(num1)
        cp 12
        jr c,ta1
        jr nz,ta2
        xor a
ta1:    bit 4,b                 ; 'P'
        jr z,ta2
        add a,12
ta2:    ld (num1),a
        call skpbl
        or a
tiend:  pop bc
        pop de
        jr nz,ti5
        ld a,(num1+1)
        ld hl,num2+1
        or (hl)
        ld hl,num3+1
        or (hl)
        ld hl,num4+1
        or (hl)
        jr nz,ti5
        ld a,(num1)
        ld h,a
        ld a,(num2)
        ld l,a
        ld a,(num3)
        ld d,a
        ld a,(num4)
        ld e,a
        dos 2Dh
        or a
        ret z
        jr ti5

; the time H:L, with A not 0 and :numcs; as 24 hours, or " 2:45p"
prtime: ld (nwid),a
        push hl
        ld hl,n_time
        call getenv
        pop hl
        ld de,(ENVV)
        push hl
        ld hl,3432h             ; "24"
        or a
        sbc hl,de
        pop hl
        ld c,' '
        ld a,h
        jr z,tm2
        ld c,'a'
        cp 12
        jr c,tm1
        ld c,'p'
        sub 12
tm1:    or a
        jr nz,tm2
        ld a,12
tm2:    push hl
        push bc
        ld l,a
        ld h,0
        ld d,h
        ld e,h
        ld b,2
        ld a,(nwid)
        push af
        call prnum
        ld a,':'
        call putc
        pop af
        pop bc
        pop hl
        push bc
        push af
        ld a,l
        call pr2
        pop af
        or a
        jr z,tm3
        ld a,':'
        call putc
        ld a,(numcs)
        call pr2
tm3:    pop bc
        ld a,c
        jp putc

t_days: db "SunMonTueWedThuFriSat"
