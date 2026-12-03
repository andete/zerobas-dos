; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; args -- what a .COM program receives (completeness map C1, C4): its entry state and its command line.
;
; Run from the prompt (probes/dos/args_probe.py types a matrix of command lines). At entry it records, at $B000
; (its own area): "ARGS", a run counter, then AF BC DE HL IX IY SP (as found), the word on top of the stack, IFF
; (1 on), port A8h, ($0006); then a copy of $005C-$00FF: both default FCBs and the command tail (MSX2 TH ch.3 2.4).
; Then it returns to its caller.
;   $B000 "ARGS"   $B004 run counter   $B006 AF BC DE HL IX IY SP (7 words)   $B014 (SP) word
;   $B016 IFF   $B017 A8h   $B018 ($0006)   $B020-$B0C3 a copy of $005C-$00FF

REC     equ 0B000h

        org 0100h

start:  ld (r_sp),sp
        ld sp,stack
        push af
        push bc
        push de
        push hl
        push ix
        push iy
        ld a,i
        push af
        ld hl,REC+4
        inc (hl)
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        pop af                  ; IFF2, read twice
        ld b,0
        jp po,a1
        ld b,1
a1:     ld a,i
        jp po,a2
        ld b,1
a2:     ld a,b
        ld (REC+16h),a
        pop hl
        ld (REC+10h),hl         ; IY
        pop hl
        ld (REC+0Eh),hl         ; IX
        pop hl
        ld (REC+0Ch),hl         ; HL
        pop hl
        ld (REC+0Ah),hl         ; DE
        pop hl
        ld (REC+08h),hl         ; BC
        pop hl
        ld (REC+06h),hl         ; AF
        ld hl,(r_sp)
        ld (REC+12h),hl         ; SP
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (REC+14h),de         ; the word on top of the stack (where its RET goes)
        in a,(0A8h)
        ld (REC+17h),a
        ld hl,(0006h)
        ld (REC+18h),hl
        ld hl,005Ch
        ld de,REC+20h
        ld bc,00A4h
        ldir
        ld sp,(r_sp)
        ret

magic:  db "ARGS"
r_sp:   dw 0
        ds 32
stack:

        end start
