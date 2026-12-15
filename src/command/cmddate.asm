; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Dates and times as shown (docs/command/DATE.md, DIR.md): the order by the date format ($F30E), DATE's year with
; four digits from width 30 (LINLEN), DIR's with two. Included by shell.asm. Setting the date: slice 4.

; dprompt: the cold start's date prompt, "Current date is" + weekday + date, "Enter new date:"; Enter keeps it
; (a typed date: DATE, build-design 5.1 slice 4)
dprompt:
        ld de,t_curdate
        call prs
        ld c,F_GDATE            ; HL = the year, D = the month, E = the day, A = the weekday (0 = Sunday)
        call BDOS
        ld (dyear),hl
        ld (dday),de            ; dday = E, dmon = D
        ld l,a
        ld h,0
        ld b,h
        ld c,l
        add hl,hl
        add hl,bc
        ld bc,t_days
        add hl,bc
        ld b,3
        call pstrn
        call pspace
        ld a,4                  ; four digits from width 30, two below (DATE.md)
        ld (dyw),a
        ld a,(LINLEN)
        cp 30
        jr nc,dp1
        ld a,2
        ld (dyw),a
        ld hl,(dyear)
        ld de,-1900
        add hl,de
        ld a,l
        cp 100
        jr c,dp0
        sub 100
dp0:    ld (dyear),a
dp1:    call pdfmt
        call crlf
        ld de,t_newdate
        call prs
        call bufin
        jp crlf                 ; CR LF after the date's BUFIN (its calls: 0A 02*2)

; pdirdate: the directory date word HL as DIR shows it (a two-digit year)
pdirdate:
        ld a,l
        and 31
        ld (dday),a
        ld a,l                  ; the month: bits 5-8
        and 0E0h
        rlca
        rlca
        rlca
        ld c,a
        ld a,h
        and 1
        add a,a
        add a,a
        add a,a
        or c
        ld (dmon),a
        ld a,h                  ; the year since 1980: bits 9-15
        srl a
        add a,80
        cp 100
        jr c,pdd1
        sub 100
pdd1:   ld (dyear),a
        ld a,2
        ld (dyw),a
        ; fall into pdfmt

; pdfmt: dday, dmon, dyear (dyw digits) in the machine's order: 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY; the first
; field of formats 1 and 2 space-padded, the others zero-padded (DIR.md, DATE.md)
pdfmt:  ld a,(DATFMT)
        or a
        jr z,pf_ymd
        dec a
        jr z,pf_mdy
        ld a,(dday)             ; 2: DD-MM-YY
        ld c,' '
        call pnum2
        call pdash
        ld a,(dmon)
        ld c,'0'
        call pnum2
        call pdash
        jr pyear
pf_mdy: ld a,(dmon)
        ld c,' '
        call pnum2
        call pdash
        ld a,(dday)
        ld c,'0'
        call pnum2
        call pdash
        jr pyear
pf_ymd: call pyear
        call pdash
        ld a,(dmon)
        ld c,'0'
        call pnum2
        call pdash
        ld a,(dday)
        ld c,'0'
        jp pnum2

pyear:  ld a,(dyw)
        cp 4
        jr z,py4
        ld a,(dyear)
        ld c,'0'
        jp pnum2
py4:    ld hl,(dyear)
        ld b,4
        jp dec16

pdash:  ld a,'-'
        jp pch

; pdirtime: the directory time word HL as DIR shows it from width 36: h:mm and a / p, the hour space-padded
pdirtime:
        push hl
        ld a,h                  ; the hour: bits 11-15
        rrca
        rrca
        rrca
        and 1Fh
        ld d,'a'
        cp 12
        jr c,pdt1
        ld d,'p'
        sub 12
pdt1:   or a
        jr nz,pdt2
        ld a,12
pdt2:   push de
        ld c,' '
        call pnum2
        ld a,':'
        call pch
        pop de
        pop hl
        push de
        ld a,h                  ; the minutes: bits 5-10
        and 7
        add a,a
        add a,a
        add a,a
        ld c,a
        ld a,l
        and 0E0h
        rlca
        rlca
        rlca
        or c
        ld c,'0'
        call pnum2
        pop de
        ld a,d
        jp pch

t_curdate: db "Current date is $"
t_newdate: db "Enter new date: $"
t_days: db "SunMonTueWedThuFriSat"
