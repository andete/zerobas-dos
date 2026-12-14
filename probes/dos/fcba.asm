; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; fcba -- review pass 1 (build-design section 6): does the disk ROM read A at the de-facto FCB entries? Microsoft's
; MSXDOS.SYS enters them with BC = 0 and a per-function A (rom-surface.md). Under Microsoft's MSX-DOS this program
; makes the same call itself -- CALL $F368 (page 1 to the disk ROM), the entry by RET with DE = an FCB of ours,
; BC = 0, then CALL $F36B -- for FOPEN ($4462) and SFIRST ($4FB8), each with A = 00h, 0Fh, FFh, and prints per call
; "fn A-in: A-out size-low size-high" (FCB +16, +17) on fresh FCBs for our file T1.TXT.

FCB     equ 9000h

        org 0100h

start:  ld hl,tests
loop:   ld a,(hl)
        or a
        ret z
        ld (cur),hl
        call newfcb
        ld hl,(cur)
        ld e,(hl)               ; entry low, high, A-in
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        ld (ain),a
        ld (entry),de
        call 0F368h
        ld hl,back
        push hl                 ; the entry returns here
        ld hl,(entry)
        push hl
        ld de,FCB
        ld bc,0
        ld hl,0
        ld a,(ain)
        ret                     ; enter it by RET, as Microsoft's MSXDOS.SYS does
back:   ld (aout),a
        call 0F36Bh
        ld hl,(cur)
        ld a,(hl)
        call hex                ; the entry's low byte names it: 62 FOPEN, B8 SFIRST
        ld a,(ain)
        call sphex
        ld e,':'
        ld c,2
        call 0005h
        ld a,(aout)
        call sphex
        ld a,(FCB+16)
        call sphex
        ld a,(FCB+17)
        call sphex
        ld de,crlf
        ld c,9
        call 0005h
        ld hl,(cur)
        inc hl
        inc hl
        inc hl
        jr loop

newfcb: ld hl,FCB
        ld b,37
nf1:    ld (hl),0
        inc hl
        djnz nf1
        ld hl,name
        ld de,FCB+1
        ld bc,11
        ldir
        ret

sphex:  push af
        ld e,' '
        ld c,2
        call 0005h
        pop af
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

tests:  dw 4462h
        db 00h
        dw 4462h
        db 0Fh
        dw 4462h
        db 0FFh
        dw 4FB8h
        db 00h
        dw 4FB8h
        db 11h
        dw 4FB8h
        db 0FFh
        db 0
cur:    dw 0
entry:  dw 0
ain:    db 0
aout:   db 0
name:   db "T1      TXT"
crlf:   db 13,10,'$'

        end start
