; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; rdseq -- M1 slice 3: FOPEN "BAD.TXT" (a file of ours), then RDSEQ (14h) three times; after each call a letter
; (O open, S read) and A on a row, then our own FCB's bytes 12-36 in hex, eight to a row (a 40-column screen).
; Assembled with --equ VIAF37D=1 the FOPEN and RDSEQ calls go to the disk ROM's $F37D, not $0005; with --equ RDHL=n
; every RDSEQ is called with HL = n (else HL is what the last call left); with --equ ROWS=1 it writes bdosmap's row
; cell ($B000, its own memory): 1 FOPEN, 2-4 the RDSEQ calls, FFh at the end, and reads SECOND.DAT, not BAD.TXT
; (bdosmap_probe.py --com rdseq.asm --equ ROWS=1). Black-box at the BDOS interface: the FCB is ours.

        org 0100h

    if defined VIAF37D
BDOS    equ 0F37Dh
    else
BDOS    equ 0005h
    endif

        ld de,buf
        ld c,1Ah
        call 0005h
    if defined ROWS
        ld a,1
        ld (0B000h),a
    endif
        ld de,fcb
        ld c,0Fh
        call BDOS
        ld e,'O'
        call line
        ld b,3
rd:     push bc
    if defined ROWS
        ld a,5
        sub b
        ld (0B000h),a
    endif
        ld de,fcb
        ld c,14h
    if defined RDHL
        ld hl,RDHL
    endif
        call BDOS
        ld e,'S'
        call line
        pop bc
        djnz rd
    if defined ROWS
        ld a,0FFh
        ld (0B000h),a
    endif
        ret

; line: E = the letter, A = the call's A
line:   push af
        ld c,2
        call 0005h
        pop af
        call hex
        ld hl,fcb+12            ; bytes 12-36 (the name is known)
        ld b,25
ln1:    ld a,b
        and 7
        cp 1
        jr nz,ln2
        push bc
        push hl
        call nl                 ; a new row before bytes 12, 20, 28, 36
        pop hl
        pop bc
ln2:    push bc
        push hl
        ld e,' '
        ld c,2
        call 0005h
        pop hl
        push hl
        ld a,(hl)
        call hex
        pop hl
        inc hl
        pop bc
        djnz ln1
nl:     ld e,13
        ld c,2
        call 0005h
        ld e,10
        ld c,2
        jp 0005h

hex:    push af
        rrca
        rrca
        rrca
        rrca
        call nib
        pop af
nib:    and 0Fh
        add a,'0'
        cp '9'+1
        jr c,nib1
        add a,7
nib1:   ld e,a
        ld c,2
        jp 0005h

    if defined ROWS
fcb:    db 1, "SECOND  DAT"         ; bdosmap's disk has SECOND.DAT (4 records), not BAD.TXT
    else
fcb:    db 1, "BAD     TXT"
    endif
        ds 25, 0
buf:    ds 128
