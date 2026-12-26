; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM, transient part: its variables. Nothing here is kept when a program runs. Included by shell.asm.

        org (tr_top+255)/256*256
VARS:
        ds 128
VARSTK:
LINE:   ds 128                  ; (at 128 in a page: sbput) the line, then one command of it
LBUF:   ds 130
ENVV:   ds 256
PBUF:   ds 256
FPATH:  ds 72
INNAME: ds 128
OUTNAM: ds 128
EBUF:   ds 64
FIB:    ds 64
NAME11: ds 11
NBUF:   ds 12
stktop: dw 0
tptr:   dw 0
cend:   dw 0
errpfx: dw 0
wordp:  dw 0
argp:   dw 0
wflag:  dw 0
wlen:   db 0
loaded: db 0
brk:    db 0
oldred: db 0
code2:  db 0
toolng: db 0
quote:  db 0
kflag:  db 0
chr:    db 0
redin:  db 0
redout: db 0
nwid:   db 0
prows:  db 0                    ; 0: no pauses
pcols:  db 0
pgcnt:  db 0
pgcol:  db 0
        include "varsfile.asm"
VARSEND:                        ; at most CREC (Makefile)

SAVEAT  equ CBUF                ; the environment while the start saves it
