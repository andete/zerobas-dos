; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; FCBT.COM (cmd_attrs.txt, written by attrs.sh): the FCB functions on hidden (02h), system (04h) and read-only (01h)
; files, with the FCB's drive byte 0 against bit 7 set, and the free clusters around an FMAKE over a file (zerobas's
; D-FCBHIDDEN / D-FMAKEFREE notes, 2026-12-18). One test per run, its letter the first character of the command
; tail ($0082); every result printed as two hex digits (A as the function returns it), nothing else of the disk;
; each result line starts with its test's letter and ':' (O's with the file's name, S's list lines with theirs):
;   O  FOPEN HID SYS RO T1 .ATR with drive byte 00, 80h, 81h (FCLOSE after each that opened)
;   S  SFIRST / SNEXT "????????.ATR": with 00 the count; with 80h each entry's name and the DTA's bytes 12 and 13,
;      one per line, then the count (the DTA: the drive byte, then the directory entry -- on the CF-3300 byte 12
;      reads 00 and byte 13 holds the attribute; the size at bytes 29-32)
;   F  GETALLOC (1Bh) of the default drive: the free clusters (HL) plus the clusters MSXDOS.SYS and COMMAND.COM
;      take (their sizes from SFIRST's DTA, bytes 29-30), so the count does not depend on whose two files are on
;      the disk (ours are smaller than Microsoft's)
;   B  FMAKE BIG.ATR (an existing file of several clusters), FCLOSE
;   W  FOPEN RO.ATR, WRSEQ one record, FCLOSE
;   R  FREN HID.ATR to HX.ATR, RO.ATR to RX.ATR
;   D  FDEL HID.ATR, RX.ATR
;   M  FMAKE HID.ATR, FCLOSE
;   K  FMAKE RO2.ATR, FCLOSE
;   X  FDEL HID.ATR with drive byte 80h
;   C  FOPEN BIG.ATR, RDSEQ to its end: RDSEQ's last A, the records read, the 16-bit sum of their bytes (cmd_wpdel:
;      is the file whole after a refused DEL and a write; a size of whole records, so no padding is summed)
; (drive byte 00 unless said)

BDOS    equ 5

        org 100h
        ld de,dta
        ld c,1Ah                ; SETDTA
        call BDOS
        ld a,(82h)
        ld hl,tests
tl:     cp (hl)
        inc hl
        jr z,tgo
        inc hl
        inc hl
        inc (hl)
        dec (hl)
        jr nz,tl
        ret                     ; no such test: nothing
tgo:    ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        cp 'O'
        jr z,tgo2
        cp 'S'
        jr z,tgo2
        push hl                 ; "x:" before the results
        ld e,a
        call pch
        ld e,':'
        call pch
        pop hl
tgo2:   jp (hl)

tests:  db 'O'
        dw t_open
        db 'S'
        dw t_srch
        db 'F'
        dw t_free
        db 'B'
        dw t_big
        db 'W'
        dw t_write
        db 'R'
        dw t_ren
        db 'D'
        dw t_del
        db 'M'
        dw t_make
        db 'K'
        dw t_kill
        db 'X'
        dw t_delx
        db 'C'
        dw t_csum
        db 0

; ---- O ----
t_open: ld hl,n_hid
op1:    ld a,(hl)
        or a
        ret z
        push hl
        call pname
        pop hl
        push hl
        xor a
        call opone
        pop hl
        push hl
        ld a,80h
        call opone
        pop hl
        push hl
        ld a,81h
        call opone
        call crlf
        pop hl
        ld de,11
        add hl,de
        jr op1
opone:  call setfcb
        ld c,0Fh                ; FOPEN
        call fcbcall
        push af
        call phex
        pop af
        or a
        ret nz
        ld c,10h                ; FCLOSE
        jp fcbcall

; ---- S ----
t_srch: xor a
        call srch
        ld a,80h
srch:   ld (sdrv),a
        ld hl,n_wild
        call setfcb
        xor a
        ld (cnt),a
        ld c,11h                ; SFIRST
        call fcbcall
s1:     inc a                   ; FFh: no (more)
        jr z,s2
        ld hl,cnt
        inc (hl)
        ld a,(sdrv)
        or a
        jr z,s3
        ld hl,dta+1             ; the entry: drive byte, then the directory entry
        ld b,11
        call pstrn
        ld e,'/'
        call pch
        ld a,(dta+12)           ; the DTA's bytes 12 and 13
        call phex
        ld a,(dta+13)
        call phex
        call crlf
s3:     ld c,12h                ; SNEXT
        call fcbcall
        jr s1
s2:     ld e,'S'
        call pch
        ld e,':'
        call pch
        ld a,(cnt)
        call phex
        jp crlf

; ---- F ----
t_free: ld e,0
        ld c,1Bh                ; GETALLOC: A sectors per cluster, BC sector size, HL free clusters
        call BDOS
        ld (free),hl
        ld hl,0
fr1:    add hl,bc               ; the cluster's bytes (a power of two)
        dec a
        jr nz,fr1
        ld (clus),hl
        ld hl,n_msx
        call addfile
        ld hl,n_cmd
        call addfile
        ld hl,(free)
        push hl
        ld a,h
        call phex
        pop hl
        ld a,l
        call phex
        jp crlf
addfile: ld a,80h               ; (free) += the clusters of the file named at HL (none if not found; bit 7: found
                                ; whatever its attribute)
        call setfcb
        ld c,11h
        call fcbcall
        inc a
        ret z
        ld hl,(dta+29)          ; the size's low word (both files are under 64 KB)
        ld bc,(clus)
        dec bc
        add hl,bc               ; rounded up
        inc bc
af1:    srl b
        rr c
        ld a,b
        or c
        jr z,af2
        srl h
        rr l
        jr af1
af2:    ld bc,(free)
        add hl,bc
        ld (free),hl
        ret

; ---- B, M, K: FMAKE, FCLOSE ----
t_big:  ld hl,n_big
        jr mk
t_make: ld hl,n_hid
        jr mk
t_kill: ld hl,n_ro2
mk:     xor a
        call setfcb
        ld c,16h                ; FMAKE
        call fcbcall
        push af
        call phex
        pop af
        or a
        jp nz,crlf
        ld c,10h
        call fcbcall
        call phex
        jp crlf

; ---- W ----
t_write: ld hl,n_ro
        xor a
        call setfcb
        ld c,0Fh
        call fcbcall
        call phex
        ld de,wbuf
        ld c,1Ah
        call BDOS
        ld c,15h                ; WRSEQ
        call fcbcall
        call phex
        ld c,10h
        call fcbcall
        call phex
        jp crlf

; ---- R ----
t_ren:  ld hl,n_hid
        ld de,n_hx
        call ren1
        ld hl,n_ro
        ld de,n_rx
        call ren1
        jp crlf
ren1:   push de
        xor a
        call setfcb
        pop hl
        ld de,fcb+17            ; the new name
        ld bc,11
        ldir
        ld c,17h                ; FREN
        call fcbcall
        jp phex

; ---- D, X ----
t_del:  ld hl,n_hid
        xor a
        call del1
        ld hl,n_rx
        xor a
        call del1
        jp crlf
t_delx: ld hl,n_hid
        ld a,80h
        call del1
        jp crlf
del1:   call setfcb
        ld c,13h                ; FDEL
        call fcbcall
        jp phex

; ---- C ----
t_csum: ld hl,n_big
        xor a
        call setfcb
        ld c,0Fh
        call fcbcall
        or a
        jp nz,phexcr            ; FFh: not there
        ld hl,0
        ld (sum),hl
        ld (cnt),a
cs1:    ld c,14h                ; RDSEQ into the DTA
        call fcbcall
        or a
        jr nz,cs2
        ld hl,cnt
        inc (hl)
        ld hl,(sum)
        ld de,dta
        ld b,128
cs3:    ld a,(de)
        add a,l
        ld l,a
        jr nc,cs4
        inc h
cs4:    inc de
        djnz cs3
        ld (sum),hl
        jr cs1
cs2:    push af
        ld c,10h
        call fcbcall
        pop af
        call phex
        ld a,(cnt)
        call phex
        ld hl,(sum)
        push hl
        ld a,h
        call phex
        pop hl
        ld a,l
phexcr: call phex
        jp crlf

; ---- helpers ----
setfcb: ld (fcb),a              ; A = the drive byte, HL = 11 characters of name
        ld de,fcb+1
        ld bc,11
        ldir
        ld hl,fcb+12
        ld b,25
sf1:    ld (hl),0
        inc hl
        djnz sf1
        ret
fcbcall: ld de,fcb
        jp BDOS
pname:  ld b,3                  ; the name's first three characters and ':'
        call pstrn
        ld e,':'
        jr pch
pstrn:  ld e,(hl)               ; B characters from HL
        push hl
        push bc
        call pch
        pop bc
        pop hl
        inc hl
        djnz pstrn
        ret
phex:   push af                 ; A as two hex digits and a space
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
        call nib
        ld e,' '
pch:    ld c,2                  ; CONOUT
        jp BDOS
nib:    and 0Fh
        add a,90h
        daa
        adc a,40h
        daa
        ld e,a
        jr pch
crlf:   ld e,13
        call pch
        ld e,10
        jr pch

n_hid:  db "HID     ATR"           ; O's list: HID SYS RO T1, then 0
        db "SYS     ATR"
n_ro:   db "RO      ATR"
        db "T1      ATR"
        db 0
n_wild: db "????????ATR"
n_big:  db "BIG     ATR"
n_hx:   db "HX      ATR"
n_rx:   db "RX      ATR"
n_ro2:  db "RO2     ATR"
n_msx:  db "MSXDOS  SYS"
n_cmd:  db "COMMAND COM"
free:   dw 0
sum:    dw 0
clus:   dw 0
wbuf:   ds 128,'W'
sdrv:   db 0
cnt:    db 0
fcb:    ds 37
dta:    ds 128
        end
