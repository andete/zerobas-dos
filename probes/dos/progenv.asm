; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; progenv -- completeness map S11, S13, S16: what a program's own BDOS calls do under Microsoft's MSX-DOS, read
; from the screen (a session script types the keys: probes/dos/runs/cmd_progenv.txt). The first character of the
; command tail picks the test; every result is printed as text through $0005 (CONOUT / STROUT).
;   1  VERSION, CURDRV, GDATE, GTIME, ALLOC, CONST through $0005 and through $F37D: "0005 fn A BC DE HL" lines;
;      then CONOUT 'X' and STROUT "S$" through each. ALLOC's HL is shown plus the clusters MSXDOS.SYS and
;      COMMAND.COM take (FSIZE, A * 4 records a cluster: 512-byte sectors), so the line does not depend on which
;      pair is under test (2026-12-15; before, ours showed one cluster more free: its MSXDOS.SYS is smaller);
;      GTIME's D (the seconds) is shown as 00: a second's timing moved it (2026-12-15, our COMMAND.COM)
;   2  CONIN (01h)      3 BUFIN (0Ah)      4 DIRIO (06h, E = FFh) polled      5 raw input (07h)      6 input (08h)
;      each prints "W" then waits for a key (the script types Ctrl-C); on return prints "R=" and the byte(s) got
;   7  CONOUT of 2000 dots (the script types Ctrl-C meanwhile), then "R"
;   8  RDABS sector 1 into our buffer, after "E" and a key (the script ejects the disk first): on return "R=" and A
;   9  the same; the script answers I instead of A
;   A  FOPEN of SIMPLE.BAS after "E" and a key: on return "R=" and A
;   B  the same; the script answers I
; Uses only its own memory (buffers from $8000).

        org 0100h

start:  ld a,(0082h)            ; the tail: " n" -> the test
        cp '1'
        jp z,t1
        cp '2'
        jp z,t2
        cp '3'
        jp z,t3
        cp '4'
        jp z,t4
        cp '5'
        jp z,t5
        cp '6'
        jp z,t6
        cp '7'
        jp z,t7
        cp '8'
        jp z,t8
        cp '9'
        jp z,t8
        cp 'A'
        jp z,ta
        cp 'B'
        jp z,ta
        ld de,m_usage
        ld c,09h
        jp 0005h

; ---- 1: $0005 against $F37D ----------------------------------------------------------------------------------
t1:     ld hl,fns
t1lp:   ld a,(hl)
        or a
        jr z,t1out
        inc hl
        push hl
        ld (fn),a
        ld a,1
        ld (via),a
        call one
        ld a,2
        ld (via),a
        call one
        pop hl
        jr t1lp
t1out:  ld e,'X'                ; CONOUT, STROUT through each
        ld c,02h
        call 0005h
        ld e,'X'
        ld c,02h
        call 0F37Dh
        ld de,m_s
        ld c,09h
        call 0005h
        ld de,m_s
        ld c,09h
        call 0F37Dh
        call crlf
        ret

one:    ld a,(fn)
        ld c,a
        ld e,0                  ; ALLOC: the default drive
        ld a,(via)
        cp 1
        jr nz,one2
        call 0005h
        jr one3
one2:   call 0F37Dh
one3:   ld (r_a),a
        ld (r_bc),bc
        ld (r_de),de
        ld (r_hl),hl
        ld a,(fn)
        cp 1Bh
        call z,addut
        ld a,(fn)               ; GTIME: D, the seconds, shown as 00 -- when it ran, not what it returns
        cp 2Ch
        jr nz,one3a
        xor a
        ld (r_de+1),a
one3a:
        ld a,(via)
        cp 1
        ld de,m_0005
        jr z,one4
        ld de,m_f37d
one4:   ld c,09h
        call 0005h
        ld a,(fn)
        call hexa
        call space
        ld a,(r_a)
        call hexa
        call space
        ld hl,(r_bc)
        call hexw
        call space
        ld hl,(r_de)
        call hexw
        call space
        ld hl,(r_hl)
        call hexw
        jp crlf

addut:  ld de,fcb1               ; r_hl += the clusters of MSXDOS.SYS and of COMMAND.COM
        call fsz
        ld de,fcb2
fsz:    push de
        ld c,23h                ; FSIZE: the record count into the FCB's random record
        call 0005h
        pop hl
        ld bc,33
        add hl,bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(r_a)              ; records a cluster: sectors a cluster * 4
        add a,a
        add a,a
        ld c,a
        ld b,0
fszl:   ld a,d
        or e
        ret z
        ld hl,(r_hl)
        inc hl
        ld (r_hl),hl
        ex de,hl
        or a
        sbc hl,bc
        ex de,hl
        jr nc,fszl
        ret                     ; the last cluster partly used

; ---- 2..6: input and Ctrl-C ---------------------------------------------------------------------------------
t2:     call waitm
        ld c,01h
        call 0005h
        jp gotA
t3:     call waitm
        ld hl,8000h
        ld (hl),10
        ex de,hl
        ld c,0Ah
        call 0005h
        ld de,m_r
        ld c,09h
        call 0005h
        ld a,(8001h)            ; the count, then the first byte
        call hexa
        call space
        ld a,(8002h)
        call hexa
        jp crlf
t4:     call waitm
t4lp:   ld e,0FFh
        ld c,06h
        call 0005h
        or a
        jr z,t4lp
        jp gotA
t5:     call waitm
        ld c,07h
        call 0005h
        jp gotA
t6:     call waitm
        ld c,08h
        call 0005h
        jp gotA
gotA:   push af
        ld de,m_r
        ld c,09h
        call 0005h
        pop af
        call hexa
        jp crlf

; ---- 7: Ctrl-C during output --------------------------------------------------------------------------------
t7:     ld bc,2000
t7lp:   push bc
        ld e,'.'
        ld c,02h
        call 0005h
        pop bc
        dec bc
        ld a,b
        or c
        jr nz,t7lp
        call crlf
        ld de,m_r
        ld c,09h
        call 0005h
        jp crlf

; ---- 8, 9: RDABS with the disk out --------------------------------------------------------------------------
t8:     call ejectm
        ld de,8000h
        ld c,1Ah
        call 0005h
        ld de,1                 ; sector 1
        ld hl,0100h             ; H = 1 sector, L = drive 0 (A:)
        ld c,2Fh
        call 0005h
        jp gotA

; ---- A, B: FOPEN with the disk out --------------------------------------------------------------------------
ta:     call ejectm
        ld hl,8100h
        ld de,8101h
        ld bc,36
        ld (hl),0
        ldir
        ld hl,n_read
        ld de,8101h
        ld bc,11
        ldir
        ld de,8100h
        ld c,0Fh
        call 0005h
        jp gotA

; ---- helpers ------------------------------------------------------------------------------------------------
waitm:  ld de,m_w
        ld c,09h
        jp 0005h
ejectm: ld de,m_e               ; "E": the script ejects the disk, then types a key
        ld c,09h
        call 0005h
        ld c,08h
        jp 0005h
crlf:   ld de,m_crlf
        ld c,09h
        jp 0005h
space:  ld e,' '
        ld c,02h
        jp 0005h
hexw:   push hl                 ; CONOUT through $0005 changes HL: keep L
        ld a,h
        call hexa
        pop hl
        ld a,l
hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call hexn
        pop af
hexn:   and 0Fh
        add a,'0'
        cp '9'+1
        jr c,hexo
        add a,7
hexo:   ld e,a
        ld c,02h
        jp 0005h

fns:    db 0Ch, 19h, 2Ah, 2Ch, 1Bh, 0Bh, 0
m_0005: db "0005 $"
m_f37d: db "F37D $"
m_s:    db "S$"
m_w:    db "W", 13, 10, "$"
m_e:    db "E", 13, 10, "$"
m_r:    db "R=$"
m_crlf: db 13, 10, "$"
m_usage: db "PROGENV n", 13, 10, "$"
n_read: db "SIMPLE  BAS"
fcb1:   db 0, "MSXDOS  SYS"
        ds 25
fcb2:   db 0, "COMMAND COM"
        ds 25
fn:     db 0
via:    db 0
r_a:    db 0
r_bc:   dw 0
r_de:   dw 0
r_hl:   dw 0

        end start
