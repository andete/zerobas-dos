; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; EJECTW n -- D-DIRKEEPDOS (zerobas 2026-12-19): what ends the disk ROM's held directory sector under MSX-DOS?
; Each mode shows "E" (the script then takes the disk out), waits 45 interrupts by JIFFY ($FC9E, the BIOS's
; published counter), then FOPENs KEEP.TXT (a file of ours) and shows "R=" and A. The modes differ only in the
; calls before FOPEN:
;   1  "E" through the BIOS's CHPUT ($00A2, by CALSLT): no $0005 call between the program's start and FOPEN
;   2  as 1, then 08h, whose key the script types during the wait (in the buffer before 08h, or soon after)
;   3  "E" by 09h (STROUT), then the wait: no console input
;   4  first a FOPEN of KEEP.TXT with the disk in (the program's own lookup, its result not shown), then as 1:
;      whether the hold ends at the program's start / COMMAND.COM's load, or MSX-DOS's FOPEN checks anyway
;   5 nn  (zerobas, D-DIRKEEPDOS's second sweep) the disk left in: a FOPEN of KEEP.TXT, then nn interrupts (two
;      decimal digits) by JIFFY with no $0005 call, then the shown FOPEN: does a second FOPEN read the disk again?
; Uses only its own memory (the FCB at $8100). Measured by probes/dos/runs/dirkeep_gap.py --variants.

JIFFY   equ 0FC9Eh
EXPTBL  equ 0FCC1h
CALSLT  equ 001Ch
CHPUT   equ 00A2h

        org 0100h

start:  ld a,(0082h)            ; the tail: " n"
        cp '1'
        jr z,m1
        cp '2'
        jr z,m2
        cp '3'
        jr z,m3
        cp '4'
        jr z,m4
        cp '5'
        jr z,m5
        ld de,m_usage
        ld c,09h
        jp 0005h

m1:     call biose
        call wait
        jr fopen
m2:     call biose
        call wait
        ld c,08h
        call 0005h
        jr fopen
m4:     call fcb
        ld de,8100h
        ld c,0Fh
        call 0005h
        jr m1
m5:     ld a,(0084h)            ; nn: tens, units
        sub '0'
        ld b,a
        add a,a
        add a,a
        add a,b
        add a,a                 ; tens * 10
        ld b,a
        ld a,(0085h)
        sub '0'
        add a,b
        ld (wn),a
        call fcb
        ld de,8100h
        ld c,0Fh
        call 0005h
        call wait
        jr fopen
m3:     ld de,m_e
        ld c,09h
        call 0005h
        call wait
        ; fall through

fopen:  call fcb
        ld de,8100h
        ld c,0Fh
        call 0005h
        push af
        ld de,m_r
        ld c,09h
        call 0005h
        pop af
        push af
        rrca
        rrca
        rrca
        rrca
        call hexd
        pop af
        call hexd
        ld de,m_crlf
        ld c,09h
        jp 0005h

fcb:    ld hl,8100h
        ld de,8101h
        ld bc,36
        ld (hl),0
        ldir
        ld hl,n_keep
        ld de,8101h
        ld bc,11
        ldir
        ret

biose:  ld a,'E'                ; CHPUT 'E', CR, LF through the main ROM
        call bput
        ld a,13
        call bput
        ld a,10
bput:   ld iy,(EXPTBL-1)        ; IYH = the main ROM's slot
        ld ix,CHPUT
        call CALSLT
        ei                      ; a slot routine may return with interrupts off (program-environment.md): the
        ret                     ; JIFFY wait needs them (ours too before D-CALSLTEI)

wait:   ld hl,(JIFFY)           ; 45 interrupts (mode 5: nn)
        ld de,(wn)
        add hl,de
        ex de,hl
wlp:    ld hl,(JIFFY)
        or a
        sbc hl,de
        jr nz,wlp
        ret

hexd:   and 0Fh
        add a,'0'
        cp '9'+1
        jr c,hexo
        add a,7
hexo:   ld e,a
        ld c,02h
        jp 0005h

wn:     dw 45
m_e:    db "E", 13, 10, "$"
m_r:    db "R=$"
m_crlf: db 13, 10, "$"
m_usage: db "EJECTW n", 13, 10, "$"
n_keep: db "KEEP    TXT"

        end start
