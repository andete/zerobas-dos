; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: variables of the commands. Included by vars.asm.

optd:   db 0
sign:   db 0
num1:   dw 0
num2:   dw 0
num3:   dw 0
num4:   dw 0
numcs:  db 0
dorder: ds 3
omask:  db 0
gopt:   db 0
sopt:   db 0
nspec:  db 0
sflag:  db 0
sdrv:   db 0
slast:  dw 0
spec:   dw 0
handler: dw 0
dirs:   db 0
swild:  db 0
sall:   db 0
raw:    db 0
atset:  dw 0
; COPY, CONCAT
dopt:   db 0
dflag:  db 0
ddir:   db 0
dmade:  db 0
nmshow: db 0
vfyoff: db 0
copied: dw 0
cpos:   dw 0
cn:     db 0
spare:  db 0
rbase:  dw 0
srcfib: dw 0
tmpl:   dw 0
dhnd:   db 0
delf:   db 0
; DIR
dcnt:   dw 0
dsum:   dw 0,0
dhead:  db 0
dcol:   db 0
dcols:  db 0
dwide:  db 0
ddrv:   db 0
dvol:   db 0
FIB2:   ds 72                   ; (CONCAT: a record's handle and options behind it)
DFIB:   ds 64
DEST:   ds 128
ARG:    ds 128
SPECS:  ds 260
