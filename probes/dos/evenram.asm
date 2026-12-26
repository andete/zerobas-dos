; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; EVENRAM NAME.COM (corpus2_probe.py): the same memory for a program, whichever shell started it. Goes to $C800, fills the TPA
; with FILL, clears the FCBs and the command line, reads the file to $0100 and starts it with the shell's SP, all else 0.
AT      equ 0C800h
PLAYBF  equ 0F975h              ; [P] VOICAQ, free while nothing plays
LASTN   equ 64
        org 100h
        ld hl,BODY
        ld de,AT
        ld bc,200h
        ldir
        jp AT
BODY:
OFS     equ AT-BODY
        ld (KEEP+OFS),sp
        ld hl,81h               ; its name: behind the blanks, 0 at the end
s1:     ld a,(hl)
        inc hl
        cp ' '
        jr z,s1
        dec hl
        ld de,NAME+OFS
s2:     ld a,(hl)
        inc hl
        ld (de),a
        inc de
        cp ' '+1
        jr nc,s2
        dec de
        xor a
        ld (de),a
        ld de,NAME+OFS
        ld c,43h
        call 5
        or a
        ret nz
        ld a,b
        ld (HAND+OFS),a
        ld hl,100h
        ld bc,AT-100h
        call FILLER+OFS
        ld hl,AT+200h
        ld bc,0D600h-100h-AT-200h
        call FILLER+OFS
        ld hl,5Ch
        ld bc,0A4h
        ld e,0
        call FILLB+OFS
        ld a,(HAND+OFS)
        ld b,a
        ld de,100h
        ld hl,AT-100h
        ld c,48h
        call 5
        ld a,(HAND+OFS)
        ld b,a
        ld c,45h
        call 5
        ld de,80h
        ld c,1Ah
        call 5
        ld hl,LAST+OFS          ; the end of it from the BIOS's PLAY buffer: it fills where this ran, and the old stack
        ld de,PLAYBF
        ld bc,LASTN
        ldir
        ld hl,(KEEP+OFS)
        jp PLAYBF
LAST:   di
        ld sp,hl
        ld de,-0D400h
        add hl,de               ; HL = the bytes from $D400 to the stack
        ld b,h
        ld c,l
        ld hl,0D400h
        ld de,0D401h
        dec bc
        ld (hl),FILL
        ldir
        ld hl,AT
        ld de,AT+1
        ld bc,1FFh
        ld (hl),FILL
        ldir
        ld hl,0
        ld d,h
        ld e,l
        ld b,h
        ld c,l
        push hl
        pop ix
        push hl
        pop iy
        xor a
        ex af,af'
        exx
        ld hl,0
        ld d,h
        ld e,l
        ld b,h
        ld c,l
        xor a
        ei
        jp 100h
        ds 64-($-LAST)
FILLER: ld e,FILL
FILLB:  ld (hl),e
        inc hl
        dec bc
        ld a,b
        or c
        jr nz,FILLB
        ret
KEEP:   dw 0
HAND:   db 0
NAME:   ds 64
