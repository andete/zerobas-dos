; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; FMKSLOT name -- zerobas's D-DOSWALKS question (2026-12-19): FMAKE (16h) over a file that exists, when a deleted
; slot lies before it in the directory: does the new entry take the file's own slot or the first free one (and is
; the old entry left)? FMAKEs the name COMMAND.COM parsed into the default FCB ($005C), closes it (10h), and shows
; "M=" and A of FMAKE, "C=" and A of CLOSE. The script then lists the directory: the order shows the slot.
; Uses only the default FCB and its own memory. Run by probes/dos/runs/fmkslot.py.

        org 0100h

start:  ld de,005Ch
        ld c,16h                ; FMAKE
        call 0005h
        push af
        ld de,m_m
        call str
        pop af
        call hex
        ld de,005Ch
        ld c,10h                ; CLOSE
        call 0005h
        push af
        ld de,m_c
        call str
        pop af
        call hex
        ld de,m_crlf
str:    ld c,09h
        jp 0005h

hex:    push af
        rrca
        rrca
        rrca
        rrca
        call hexd
        pop af
hexd:   and 0Fh
        add a,'0'
        cp '9'+1
        jr c,hexo
        add a,7
hexo:   ld e,a
        ld c,02h
        jp 0005h

m_m:    db "M=$"
m_c:    db " C=$"
m_crlf: db 13, 10, "$"

        end start
