; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM, the resident part: the $0400 bytes right below MSXDOS2.SYS (or below the program that started this
; shell), and above them the saved environment. A program finds it at ($0006). It loads programs, takes over when they
; end, and puts the transient part back: from its copy below us, or from the file if that has been overwritten. RORG is set by tools/reltab.py, which
; assembles this twice, a page apart, for the table of the bytes to move by.
;
; Its stack is below it, in the program's memory.

        include "../inc/command2.inc"

        org RORG
rs:     db 0,16h,0,0,0,0        ; a version and a serial number for CP/M (Program Interface 2.3); these values [M dos2f37d]
rentry: jp 0                    ; ($0005) of a program: on to the entry above us

rstate: ds S_RUN                ; IY
        jp r_run
        jp r_csum
        ds 3                    ; S_COPY, S_DIRTY
r_csum: ld (cs3+1),hl            ; HL = the sum of the transient part's words, at HL (at S_CSUM)
        ld (s_sp+1),sp
        ld hl,0
        ld a,(rstate+S_CHK)
        ld c,a
cs1:    di                      ; 64 words at a time, or an interrupt would push into them
cs3:    ld sp,0
        ld b,64
cs2:    pop de
        add hl,de
        djnz cs2
        ld (cs3+1),sp
s_sp:   ld sp,0
        ei
        dec c
        jr nz,cs1
        ret

; ---- run a program: B its open handle; the environment, FCBs and tail are done ----
r_run:  ld sp,rs
        ld hl,(1)               ; the end of a program comes by ($0001)
        inc hl
        ld (hl),r_end and 255
        inc hl
        ld (hl),r_end/256
        push bc
        ld de,TPA
        ld hl,rs-TPA-PROGTOP
        dos 48h
        pop bc
        push af
        dos 45h
        pop af
        ld b,a
        ld c,62h
        or a
        jp nz,DOS               ; not read: as if it ended with that error
        ld de,TAIL
        dos 1Ah
        ld hl,rentry
        ld (6),hl
        ld a,0FFh
        ld (LOADFL),a
        ld hl,0
        push hl                 ; a RET ends it
        ld bc,00FFh
        ld de,0DCFFh            ; as the original leaves it [M in]
        xor a
        jp TPA

; ---- a program has ended: MSXDOS2.SYS's $0000 jump comes here ----
r_end:  ld sp,rs
        ld a,(rstate+S_SLOT)
        push af
        ld h,40h
        call ENASLT
        pop af
        ld h,80h
        call ENASLT
        ld hl,(rstate+S_PUT)
        ld bc,rstate+S_SEG
        ld de,6
re1:    ld a,(bc)
        inc bc
        call jphl               ; PUT_P0, P1, P2: all registers preserved (Program Interface 5.3)
        add hl,de
        ld a,c
        cp (rstate+S_SEG+3) and 255
        jr nz,re1
        ei
        ld a,0C3h
        ld (0),a
        ld (5),a
        ld hl,(rentry+1)
        ld (6),hl
        ld hl,(rstate+S_BIOS)
        ld (1),hl
        ld de,(rstate+S_VEC)
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        ld de,0
        dos 64h                 ; (DE stays)
        dos 63h
        ld a,(rstate+S_PPRG)
        ld b,a
        dos 61h
        ld (rstate+S_CODE2),bc  ; B the code, C the second one
        ld a,1
        ld (rstate+S_RAN),a
        ld hl,(rstate+S_COPY)
        call check
        ld de,TR
        jr z,back
        ex de,hl                ; an inner shell has left itself, the same as us, at TR
        call check
        jr nz,rl1
        ld a,1
        ld (rstate+S_DIRTY),a   ; (our copy is to be made again)
        jr here
rl1:
; the copy is gone too: by the SHELL item, then from the start drive's root
again:  ld de,TPA
        ld hl,t_shell
        ld b,255
        dos 6Bh                 ; (DE stays)
        call load
        ld de,t_file
        ld (de),a               ; (load gave the drive we came from)
        call load
        ld de,t_ins
        ld (t_insd),a
        dos 9
ag1:    dos 0Bh
        ld c,8                  ; keys already waiting do not count: read until one had to be waited for
        or a
        push af
        call DOS
        pop af
        jr nz,ag1
        ld de,t_nl
        dos 9
        jr again
jphl:   jp (hl)

load:   xor a                   ; the file with name DE; returns if it does not hold our transient part
        inc a
        dos 43h
        or a
        jr nz,ldno
        push bc
        ld de,TPA
        ld hl,(rstate+S_COPY)
        dec h                   ; (as long as it can be, below its copy)
        dos 48h
        pop bc
        dos 45h
        ld hl,TR
        call check
        jr nz,ldno
        ld de,(rstate+S_COPY)
back:   ld bc,(rstate+S_CHK-1)  ; B its length / 128, C 0 or 128 after the shift
        ld c,0
        srl b
        rr c
        ldir
here:   ld iy,rstate
        jp TR+3
ldno:   ld a,(rstate+S_DRV)
        ret
; Z: our transient part is at HL (kept)
check:  push hl
        call r_csum
        ld de,(rstate+S_SUM)
        or a
        sbc hl,de
        pop hl
        ret

t_shell: db "SHELL",0
t_file: db 'A:\COMMAND2.COM',0
t_ins:  db 13,10,"Insert COMMAND2.COM disk in drive "
t_insd: db "A:",13,10,"Press any key to continue $"
t_nl:   db 13,10,"$"
r_codend:
        ds 512-(r_codend-rs)
bbuf:   ds 256
parm:   ds 128
cmdl:   ds 128
