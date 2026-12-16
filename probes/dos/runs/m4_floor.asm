; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; FL.COM (m4_floor.txt, D-M4RELOC): "FL [XXXX] [SS]". XXXX (4 hex digits): written to $F34B, the disk ROM's cell that
; $4030 answers (zerobas's ram-map: the $4030 value) -- the bottom of the disk ROM's RAM as MSXDOS.SYS's start will be
; told it. SS (2 hex digits, the disk ROM's slot id): $4030 called through CALSLT with Microsoft's start registers
; (BC = $0980, HL = $F1C9 -- rom-surface.md; IX is CALSLT's target), and its answer printed as "F=HHHH". Our own program.
CALSLT  equ 001Ch
        org 100h
        ld hl,81h
        call skip
        call hex4               ; CY: none
        jr c,nofl
        ld (0F34Bh),de
        call skip
nofl:   call hex2
        ret c
        ld a,e
        ld iyh,a
        ld ix,4030h
        ld bc,0980h
        ld hl,0F1C9h
        call CALSLT
        push hl
        ld e,'F'
        call pout
        ld e,'='
        call pout
        pop hl
        ld a,h
        call hexo
        ld a,l
        call hexo
        ld e,13
        call pout
        ld e,10
pout:   ld c,2
        jp 5
hexo:   push af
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
        jr pout
skip:   ld a,(hl)
        cp ' '
        ret nz
        inc hl
        jr skip
hex2:   ld de,0                 ; DE = 2 hex digits at HL; CY when not
        ld b,2
        jr hexn
hex4:   ld de,0
        ld b,4
hexn:   push hl                 ; HL kept when the digits are not there
hexn1:  ld a,(hl)
        sub '0'
        jr c,hexx
        cp 10
        jr c,hexd
        sub 7
        cp 10
        jr c,hexx
        cp 16
        jr nc,hexx
hexd:   ex de,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        or l
        ld l,a
        ex de,hl
        inc hl
        djnz hexn1
        pop af
        or a
        ret
hexx:   pop hl
        scf
        ret
