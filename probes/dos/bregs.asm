; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; bregs -- the registers a program gets back from $0005, all of them, for the FCB, disk and system functions
; (zerobas's 2026-12-20 report: with our MSXDOS.SYS, B C D E after a BDOS call follow the disk ROM; with Microsoft's
; they are the same on two disk ROMs). Our own code, the published function list (MSX2 TH ch.3); nothing of
; MSX-DOS's is read: only what $0005 hands back, and our own memory.
;
;   BREGS 0   the entry: AF BC DE HL IX IY as found, then 16 bytes just past our own end and a 16-bit sum of the
;             256 after them (what the load left in the TPA past the file)
;   BREGS 1   a file of ours, BRG.TMP: FDEL, FMAKE, WRSEQ x2, FCLOSE, FOPEN, RDSEQ x2,
;             FSIZE, SETRND, RDRND, WRRND, FCLOSE
;   BREGS 2   record size 1: FOPEN, RDBLK, WRBLK, WRZER-free; FCLOSE, FREN to BRH.TMP, SFIRST, SNEXT, FDEL,
;             FOPEN of a missing file, FDEL of a missing file
;   BREGS 3   VERSION, CURDRV, LOGIN, SELDSK, ALLOC, GDATE, GTIME, SDATE, STIME, VERIFY, CONST, DIRIO E=FF, RDABS,
;             SETDTA, RESET
;   BREGS 4   FOPEN, RDSEQ x2, RDSEQ at the file's end, FCLOSE (run last: it may not come back)
; Before each call every register but the function's inputs holds a marker: B = 77h (when not an input), HL = A55Ah,
; IX = 1357h, IY = 2468h, DE = 9BDFh. After it one row: "fn A F B C D E H L IX IY" in hex.

BDOS    equ 0005h

        org 0100h

start:  ld (e_sp),sp
        ld sp,stack
        push iy
        push ix
        push hl
        push de
        push bc
        push af
        ld hl,e_regs
        ld b,6
st1:    pop de
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        djnz st1
        ld a,12                 ; clear the screen
        call pch
        ld a,(5Dh)              ; the first argument's first character
        cp '0'
        jp z,g0
        cp '1'
        jp z,g1
        cp '2'
        jp z,g2
        cp '3'
        jp z,g3
        cp '4'
        jp z,g4
        jp quit

; ---- 0: the entry ----
g0:     ld hl,e_regs
        ld b,6
g01:    ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        push bc
        ex de,hl
        call phl
        call psp
        pop bc
        pop hl
        djnz g01
        call pnl
        ld hl,theend            ; 16 bytes just past our own end
        ld b,16
g02:    ld a,(hl)
        call phex
        inc hl
        djnz g02
        call pnl
        ld de,0                 ; the sum of the next 256
        ld b,0
g03:    ld a,(hl)
        add a,e
        ld e,a
        ld a,0
        adc a,d
        ld d,a
        inc hl
        djnz g03
        ex de,hl
        call phl
        call pnl
        jp quit

; ---- 1: a file of ours ----
g1:     call fcbset
        ld de,fcb
        ld c,13h                ; FDEL (may be missing)
        call t
        ld de,fcb
        ld c,16h                ; FMAKE
        call t
        call setbuf
        ld de,fcb
        ld c,15h                ; WRSEQ
        call t
        ld de,fcb
        ld c,15h                ; WRSEQ
        call t
        ld de,fcb
        ld c,10h                ; FCLOSE
        call t
        call fcbset
        ld de,fcb
        ld c,0Fh                ; FOPEN
        call t
        ld de,fcb
        ld c,14h                ; RDSEQ
        call t
        ld de,fcb
        ld c,14h                ; RDSEQ
        call t
        ld de,fcb
        ld c,23h                ; FSIZE
        call t
        ld de,fcb
        ld c,24h                ; SETRND
        call t
        ld hl,0
        ld (fcb+33),hl
        ld (fcb+35),hl
        ld de,fcb
        ld c,21h                ; RDRND record 0
        call t
        ld de,fcb
        ld c,22h                ; WRRND record 0
        call t
        ld de,fcb
        ld c,10h                ; FCLOSE
        call t
        jp quit

; ---- 2: record size 1, rename, search ----
g2:     call fcbset
        ld de,fcb
        ld c,0Fh                ; FOPEN
        call t
        ld hl,1
        ld (fcb+14),hl          ; record size 1
        ld hl,0
        ld (fcb+33),hl
        ld (fcb+35),hl
        call setbuf
        ld hl,10
        ld (in_hl),hl
        ld de,fcb
        ld c,27h                ; RDBLK 10 records
        call t
        ld hl,10
        ld (in_hl),hl
        ld de,fcb
        ld c,26h                ; WRBLK 10 records
        call t
        ld de,fcb
        ld c,10h                ; FCLOSE
        call t
        ld hl,ren               ; FREN BRG.TMP to BRH.TMP
        ld de,fcb2
        ld bc,37
        ldir
        ld de,fcb2
        ld c,17h
        call t
        ld hl,srch
        ld de,fcb2
        ld bc,37
        ldir
        ld de,fcb2
        ld c,11h                ; SFIRST BR?.TMP
        call t
        ld de,fcb2
        ld c,12h                ; SNEXT (none)
        call t
        ld hl,ren+16
        ld de,fcb2
        ld bc,16
        ldir
        ld de,fcb2
        ld c,13h                ; FDEL BRH.TMP
        call t
        ld de,fcb2
        ld c,0Fh                ; FOPEN, missing
        call t
        ld de,fcb2
        ld c,13h                ; FDEL, missing
        call t
        jp quit

; ---- 3: system and disk ----
g3:     ld c,0Ch                ; VERSION
        call tn
        ld c,19h                ; CURDRV
        call tn
        ld c,18h                ; LOGIN
        call tn
        ld e,0
        ld c,0Eh                ; SELDSK A
        call td
        ld e,0
        ld c,1Bh                ; ALLOC of the current drive
        call td
        ld c,2Ah                ; GDATE
        call tn
        ld c,2Ch                ; GTIME
        call tn
        ld hl,1985              ; SDATE 1985-06-15
        ld (in_hl),hl
        ld de,060Fh
        ld c,2Bh
        call t
        ld hl,0C22h             ; STIME 12:34:56.00
        ld (in_hl),hl
        ld de,3800h
        ld c,2Dh
        call t
        ld e,0
        ld c,2Eh                ; VERIFY off
        call td
        ld c,0Bh                ; CONST
        call tn
        ld e,0FFh
        ld c,06h                ; DIRIO, no key
        call td
        call setbuf
        ld hl,0100h             ; RDABS: drive A (L = 0), one sector (H = 1) from sector 0 (DE)
        ld (in_hl),hl
        ld de,0
        ld c,2Fh
        call t
        ld de,buf
        ld c,1Ah                ; SETDTA
        call t
        ld c,0Dh                ; RESET
        call tn
        jp quit

; ---- 4: RDSEQ at the file's end (last: on C-BIOS 0.35 under Microsoft's MSXDOS.SYS it does not come back) ----
g4:     call fcbset             ; BRG.TMP again, two records (group 2 renamed and deleted it), not shown
        ld de,fcb
        ld c,16h
        call BDOS
        call setbuf
        ld de,fcb
        ld c,15h
        call BDOS
        ld de,fcb
        ld c,15h
        call BDOS
        ld de,fcb
        ld c,10h
        call BDOS
        call fcbset
        ld de,fcb
        ld c,0Fh                ; FOPEN
        call t
        ld de,fcb
        ld c,14h                ; RDSEQ
        call t
        ld de,fcb
        ld c,14h                ; RDSEQ
        call t
        ld de,fcb
        ld c,14h                ; RDSEQ at the end
        call t
        ld de,fcb
        ld c,10h                ; FCLOSE
        call t
        ld de,fcb
        ld c,13h                ; FDEL, not shown
        call BDOS
        jp quit

quit:   ld sp,(e_sp)
        ret

; ---- the call and its row ----
; t: C = the function, DE = the FCB / input already set; td: E only (D = 9Bh); tn: no DE input (DE = 9BDFh);
; HL from in_hl (the marker A55Ah unless set for this call)
tn:     ld de,9BDFh
        jr t
td:     ld d,9Bh
t:      ld a,c
        ld (fn),a
        ld b,77h
        ld hl,(in_hl)
        push hl
        ld hl,0A55Ah
        ld (in_hl),hl           ; the next call's HL marker
        pop hl
        ld ix,1357h
        ld iy,2468h
        call BDOS
        ld (r_ix),ix
        ld (r_iy),iy
        ld (r_hl),hl
        ld (r_de),de
        ld (r_bc),bc
        push af
        pop hl
        ld (r_af),hl
        ld a,(fn)
        call phex
        call psp
        ld a,(r_af+1)
        call phex
        ld a,(r_af)
        call phex
        call psp
        ld hl,(r_bc)
        call phl
        ld hl,(r_de)
        call phl
        ld hl,(r_hl)
        call phl
        call psp
        ld hl,(r_ix)
        call phl
        call psp
        ld hl,(r_iy)
        call phl
        jp pnl

fcbset: ld hl,fcbini
        ld de,fcb
        ld bc,37
        ldir
        ret
setbuf: ld de,buf
        ld c,1Ah
        jp BDOS

; ---- printing (CONOUT, 02h) ----
phl:    ld a,h
        call phex
        ld a,l
phex:   push af
        rrca
        rrca
        rrca
        rrca
        call pnib
        pop af
pnib:   and 0Fh
        add a,90h
        daa
        adc a,40h
        daa
pch:    push bc
        push de
        push hl
        ld e,a
        ld c,02h
        call BDOS
        pop hl
        pop de
        pop bc
        ret
psp:    ld a,' '
        jr pch
pnl:    ld a,13
        call pch
        ld a,10
        jr pch

fcbini: db 1,"BRG     TMP"
        ds 25,0
ren:    db 1,"BRG     TMP",0,0,0,0
        db 1,"BRH     TMP"
        ds 9,0
srch:   db 1,"BR?     TMP"
        ds 25,0

in_hl:  dw 0A55Ah
fn:     db 0
r_af:   dw 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0
r_ix:   dw 0
r_iy:   dw 0
e_sp:   dw 0
e_regs: ds 12

        org 0500h               ; fixed addresses for what DE points at
fcb:    ds 37
        org 0530h
fcb2:   ds 37
        org 0560h
        ds 128
stack:
        org 0600h
buf:    ds 1280
theend:
