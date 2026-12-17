; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; Dates and times as shown (docs/command/DATE.md, DIR.md): the order by the date format ($F30E), DATE's year with
; four digits from width 30 (LINLEN), DIR's with two; DATE and TIME. Included by shell.asm.

; DATE [date], TIME [time], and the cold start's date prompt (DATE.md, TIME.md; their calls in the references and
; m2_slice4_20261216.out). With an argument it is set at once; without one the current one is shown and asked for,
; and an empty answer keeps it. Microsoft's parses the fields and leaves the values to the BDOS: SDATE / STIME; a
; line that does not parse, or values the BDOS refuses, give "Invalid date" / "Invalid time" and the question again.
; The two share this loop through a descriptor: what shows the current one, what parses and sets, the two texts.
dprompt:
        ld hl,ddesc             ; the cold start: as DATE with no argument
        call dtcmd0
        jr dtshow
date:   ld hl,ddesc
        jr dtcmd
time:   ld hl,tdesc
dtcmd:  call dtcmd0
        ld hl,(tailpos)
        call skipsp
        ld a,(hl)
        cp 13
        jr nz,dtset
dtshow: xor a                   ; "Current ... is" and the value
        call dtjump
dtask:  ld a,4                  ; CR LF "Enter new ...: ", BUFIN, CR LF (its calls: 09 0A 02*2)
        call dttext
        ld a,12                 ; an answer of 12 characters at most: the ROM's BUFIN rings the bell for more
        call bufinn             ; (Microsoft's, date_answer_20261217.out)
        call crlf
        ld hl,linebuf+2
        ld a,(hl)
        cp 13
        jr nz,dtset
dtkept: ld a,(dtflag)           ; Enter: kept -- but not after a date that stopped at one of two places (dparse;
        or a                    ; m2_datequirk): Microsoft's then goes on as from there with values never set. The
        ret z                   ; same after an answer that was taken (dtset; date_answer_20261217.out)
        ld b,a
        xor a
        ld (dtflag),a
        djnz dtq1               ; 2, no year digit: straight to SDATE
        ld a,(DATFMT)           ; 1, no separator after the first field: as if the second ended the line -- the
        or a                    ; year first: no day, a line that does not parse, no call; the year last: GDATE
        jr z,dtbad              ; for it
        ld c,F_GDATE
        call BDOS
dtq1:   ld de,0                 ; SDATE with no month and day, which the BDOS refuses (Microsoft's: DE = D30D or
        ld c,F_SDATE            ; D355, left over)
        call BDOS
        jr dtbad
dtset:  ld a,2                  ; parse and set: Z when the BDOS took it
        call dtjump
        jr z,dtkept             ; taken -- but after a line that stopped, Microsoft's then goes on as for an empty
                                ; answer: the date stays set, "Invalid date" and the question again
dtbad:  ld a,6                  ; CR LF "Invalid ..."
        call dttext
        jr dtask

dtcmd0: ld (dtd),hl              ; the descriptor; no line that stopped parsing yet
        xor a
        ld (dtflag),a
        ret

dtjump: call dtword             ; the descriptor's routine at A, entered with HL kept
        ex de,hl
        push de
        ret
dttext: call dtword
        ex de,hl
        jp prs
dtword: push hl                 ; HL = the word at offset A of the descriptor, DE = the old HL
        ld hl,(dtd)
        add a,l
        ld l,a
        adc a,h
        sub l
        ld h,a
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        pop de
        ret

ddesc:  dw dshow, dparse, t_newdate, t_baddate
tdesc:  dw tshow, tparse, t_newtime, t_badtime

; dshow: "Current date is" + the weekday + the date; the year four digits from width 30, two below (DATE.md)
dshow:  ld de,t_curdate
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
        ld a,4
        ld (dyw),a
        ld a,(LINLEN)
        cp 30
        jp nc,pdfmt
        ld a,2
        ld (dyw),a
        ld hl,(dyear)
        ld de,-1900
        add hl,de
        ld a,l
        cp 100
        jr c,dsh1
        sub 100
dsh1:   ld (dyear),a
        jp pdfmt

; tshow: "Current time is" + h:mm:ss.cc and a / p, the hour space-padded (12:00:00.00a at midnight)
tshow:  ld de,t_curtime
        call prs
        ld c,F_GTIME
        call BDOS
        push de                 ; the seconds, the hundredths
        push hl                 ; the hour, the minutes
        ld a,h
        call phour              ; D = 'a' or 'p'
        pop hl
        ld a,l
        call pcolz
        pop hl
        push de
        push hl
        ld a,h
        call pcolz
        ld a,'.'
        call pch
        pop hl
        ld a,l
        call p2z
        pop de
        ld a,d
        jp pch
pcolz:  push af                 ; ':' and A as two digits
        ld a,':'
        call pch
        pop af
p2z:    ld c,'0'
        jp pnum2

; phour: the hour A (0-23) on a 12-hour clock, space-padded; D = 'a' or 'p' (B, C used)
phour:  ld d,'a'
        cp 12
        jr c,ph1
        ld d,'p'
        sub 12
ph1:    or a
        jr nz,ph2
        ld a,12
ph2:    ld c,' '
        jp pnum2

; dparse: HL the text -> three numbers in the machine's order (format 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY), '-', '/'
; or '.' between them; a month or day takes two digits at most, the year four; after the last field the rest is
; not read (on the CF-3300, 3-3-2001 is 2003-03-20). A year below 100 is 1980-2079. Then SDATE: Z if it took it
; (m2_slice4: HL the year, D the month, E the day)
dparse: ld a,(DATFMT)
        ld c,0                  ; where the year is
        or a
        jr z,dpa1
        ld c,2
dpa1:   ld de,dnums
        ld b,0
dpa2:   push bc
        ld a,b
        cp c
        ld a,2
        jr nz,dpa3
        ld a,4
dpa3:   push de
        call getnum             ; BC, carry if no digit
        pop de
        ex de,hl
        ld (hl),c
        inc hl
        ld (hl),b
        inc hl
        ex de,hl
        pop bc
        jr nc,dpa3a
        ld a,b                  ; no digit here: no line; on the third field when it is the year (3-3- on format 1),
        cp 2                    ; the next empty answer goes to SDATE (dtask)
        jr nz,nzret
        ld a,c
        or a
        jr z,nzret
        ld a,2
        jr dsyn
dpa3a:
        ld a,b
        cp 2
        jr z,dpa5               ; after the third field the rest is not read
        ld a,(hl)
        inc hl
        cp '-'
        jr z,dpa4
        cp '/'
        jr z,dpa4
        cp '.'
        jr z,dpa4
        dec b                   ; after the second field anything else: the year is missing -- taken from GDATE
        jr nz,dsyna             ; when it comes last (3-3 on format 1), a line that does not parse when it comes
        ld a,c                  ; first (85-3 on format 0)
        or a
        jr z,nzret
        ld c,F_GDATE
        call BDOS
        ld (dnums+4),hl
        jr dpa5
dpa4:   inc b
        jr dpa2
dsyna:  ld a,1                  ; after the first field anything else: no line, and the next empty answer is not
dsyn:   ld (dtflag),a           ; "kept" (dtask; m2_datequirk)
        jr nzret
dpa5:   ld hl,(dnums)
        ld de,(dnums+2)
        ld bc,(dnums+4)
        ld a,(DATFMT)
        or a
        jr z,dpa7               ; Y M D
        dec a
        jr nz,dpa6
        ld d,l                  ; M D Y
        jr dpa8
dpa6:   ld d,e                  ; D M Y
        ld e,l
dpa8:   ld h,b
        ld l,c
        jr dpa9
dpa7:   ld d,e
        ld e,c
dpa9:   ld a,h                  ; a year below 100: 80-99 the 1900s, 0-79 the 2000s
        or a
        jr nz,dpa11
        ld a,l
        cp 100
        jr nc,dpa11
        ld bc,1900
        cp 80
        jr nc,dpa10
        ld bc,2000
dpa10:  add hl,bc
dpa11:  ld c,F_SDATE
bdosz:  call BDOS
        or a
        ret
nzret:  or 1
        ret

; tparse: HL the text -> the hours, then ':' the minutes, then ':' the seconds (two digits each), then 'a' or 'p'
; (12a is 0, 1p is 13), then the end; anything else -- '.' and hundredths -- does not parse (TIME.md). Then STIME:
; Z if it took it (m2_slice4: H the hours, L the minutes, D the seconds, E = 0)
tparse: ld de,tnums
        xor a
        ld (de),a
        inc de
        ld (de),a
        inc de
        ld (de),a
        ld de,tnums
        ld b,3
tpa1:   push bc
        push de
        ld a,2
        call getnum
        pop de
        ld a,c
        ld (de),a
        inc de
        pop bc
        jr c,nzret
        ld a,(hl)
        cp ':'
        jr nz,tpa2
        inc hl
        djnz tpa1
        jr nzret
tpa2:   ld de,(tnums)           ; E the hours, D the minutes
        call upcase
        cp 'A'
        jr nz,tpa3
        ld a,e
        cp 12
        jr nz,tpa5
        ld e,0
        jr tpa5
tpa3:   cp 'P'
        jr nz,tpa6
        ld a,e
        cp 12
        jr nc,tpa5
        add a,12
        ld e,a
tpa5:   inc hl
        ld a,(hl)
tpa6:   cp 13
        jr z,tpa7
        cp ' '
        jr nz,nzret
tpa7:   ld h,e
        ld l,d
        ld a,(tnums+2)
        ld d,a
        ld e,0
        ld c,F_STIME
        jr bdosz

; getnum: up to A decimal digits at HL -> BC, HL past them; carry if there was none (DE kept)
getnum: push de
        ld e,a
        ld d,0
        ld bc,0
gnm1:   ld a,(hl)
        sub '0'
        cp 10
        jr nc,gnm2
        push hl
        ld h,b
        ld l,c
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld c,a
        ld b,0
        add hl,bc
        ld b,h
        ld c,l
        pop hl
        inc hl
        inc d
        dec e
        jr nz,gnm1
gnm2:   ld a,d
        pop de
        cp 1
        ret

; pdirdate: the directory date word HL as DIR shows it (a two-digit year). The word's fields as FAT records them
; (ECMA-107, the directory entry's date: day bits 0-4, month 5-8, year - 1980 9-15); DIR's rows agree with the
; recorded answers (cmd_dir, cmd_copy2)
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

; pdirtime: the directory time word HL as DIR shows it from width 36: h:mm and a / p, the hour space-padded. The
; word's fields as FAT records them (ECMA-107, the directory entry's time: minutes bits 5-10, hour 11-15)
pdirtime:
        push hl
        ld a,h                  ; the hour: bits 11-15
        rrca
        rrca
        rrca
        and 1Fh
        call phour
        ld a,':'
        call pch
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
t_newdate: db 13, 10, "Enter new date: $"
t_baddate: db 13, 10, "Invalid date$"
t_curtime: db "Current time is $"
t_newtime: db 13, 10, "Enter new time: $"
t_badtime: db 13, 10, "Invalid time$"
t_days: db "SunMonTueWedThuFriSat"
