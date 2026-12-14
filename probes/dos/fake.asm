; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; fake -- build-design blockers (2026-12-14): the reload's size. A stand-in COMMAND.COM of ours, SIZE bytes
; (fake_size.inc), put in place of Microsoft's by REN during a session; after WARM Z the check fails and MSXDOS.SYS
; reloads THIS file at $0100. It prints the registers it was entered with, "END=ok" if its 4-byte marker at the
; file's last bytes is in place (the whole file loaded), and "PAST=" the number of the 2,048 bytes after the file's
; end that are no longer WARM Z's A5h (what the loader wrote past the end), then "!" and waits for ever.

        include "fake_size.inc"     ; SIZE

        org 0100h

        ld (rsp),sp
        ld (rbc),bc
        ld (rde),de
        ld (rhl),hl
        ld (rix),ix
        ld (riy),iy
        push af
        pop hl
        ld (raf),hl
        ld sp,stack
        ld de,s_hd
        call prt
        ld hl,(raf)
        call pw
        ld de,s_bc
        call prt
        ld hl,(rbc)
        call pw
        ld de,s_de
        call prt
        ld hl,(rde)
        call pw
        ld de,s_hl
        call prt
        ld hl,(rhl)
        call pw
        ld de,s_ix
        call prt
        ld hl,(rix)
        call pw
        ld de,s_iy
        call prt
        ld hl,(riy)
        call pw
        ld de,s_sp
        call prt
        ld hl,(rsp)
        call pw
        ld hl,fend                  ; the marker
        ld de,s_mk
        ld b,4
        ld c,'k'
mk:     ld a,(de)
        cp (hl)
        jr z,mk1
        ld c,'o'
mk1:    inc hl
        inc de
        djnz mk
        ld a,c
        ld (okc),a
        ld de,s_end
        call prt
        ld a,(okc)
        cp 'k'
        ld de,s_ok
        jr z,mk2
        ld de,s_no
mk2:    call prt
        ld hl,fend+4                ; count non-A5h bytes in the 2,048 after the end
        ld bc,2048
        ld de,0
pa:     ld a,(hl)
        cp 0A5h
        jr z,pa1
        inc de
pa1:    inc hl
        dec bc
        ld a,b
        or c
        jr nz,pa
        push de
        ld de,s_pa
        call prt
        pop hl
        call pw
        ld de,s_bang
        call prt
wait:   jr wait

pw:     ld a,h
        call phex
        ld a,l
phex:   push af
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
nib1:   push hl
        ld e,a
        ld c,2
        call 0005h
        pop hl
        ret
prt:    push hl
        ld c,9
        call 0005h
        pop hl
        ret

raf:    dw 0
rbc:    dw 0
rde:    dw 0
rhl:    dw 0
rix:    dw 0
riy:    dw 0
rsp:    dw 0
okc:    db 0
s_hd:   db 13, 10, "FAKE AF=$"
s_bc:   db " BC=$"
s_de:   db " DE=$"
s_hl:   db " HL=$"
s_ix:   db " IX=$"
s_iy:   db 13, 10, "IY=$"
s_sp:   db " SP=$"
s_end:  db " END=$"
s_ok:   db "ok$"
s_no:   db "NO$"
s_pa:   db " PAST=$"
s_bang: db " !$"
s_mk:   db "ENDM"
        ds 64
stack:
        ds SIZE - 4 - ($ - 0100h)
fend:   db "ENDM"
