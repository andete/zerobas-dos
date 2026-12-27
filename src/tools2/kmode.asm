; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; KMODE 0|1|2|3|OFF: the kanji mode of the text screen; KMODE [0|1|2|3|OFF] /S [d:]: a boot sector that starts the kanji
; driver in that mode (docs/command2/utilities.md).
;
; The driver is device 17 of the extended BIOS [P MSX Datapack volume 3, 7.2 and 7.3]. Its functions [M kanjibio.asm]:
; E = 0 gives the mode in A, 0 = off, else the kanji mode + 1; E = 1 sets it; without a driver A comes back as it was.

        include "../inc/tools2.inc"
SMALL   equ 1                   ; lib.asm: only the small part
HOKVLD  equ 0FB20h              ; bit 0: there is an extended BIOS [P Datapack 7.3]
EXTBIO  equ 0FFCAh
KANJI   equ 17
        org 100h
        ld sp,(6)               ; page 3: the driver may switch the others
        call tail
        ld a,E_NOPAR
        jp z,err
        ld a,(hl)
        cp '/'
        jr z,k3
        call upper
        cp 'O'
        jr z,k1
        sub '0'
        cp 4
        jr nc,bad
        inc a
        ld (mode),a
        inc hl
        jr k2
k1:     ld de,t_off             ; (HL: what is typed)
        ld b,3
k1a:    ld a,(hl)
        call upper
        ex de,hl
        cp (hl)
        ex de,hl
        jr nz,bad
        inc hl
        inc de
        djnz k1a
k2:     ld a,(hl)               ; the word ends here
        or a
        jr z,setmod
        cp '/'
        jr z,k3
        call issep
        jr nz,bad
        call skpsep
        jr z,setmod
        cp '/'
        jr nz,bad
k3:     inc hl
        ld a,(hl)
        inc hl
        call upper
        cp 'S'
        jr z,sector
bad:    ld a,E_IPARM
        jp err

; the mode, now
setmod: ld a,(HOKVLD)
        rrca
        jr nc,none
        ld a,0FFh
        ld de,KANJI*256+0
        call EXTBIO
        inc a
        jr z,none
        ld a,(mode)
        ld de,KANJI*256+1
        call EXTBIO
        xor a
        jp err
none:   call prt
        db "*** Kanji driver is not installed",13,10
        db "*** use ",34,"CALL KANJI",34," under BASIC.",13,10,0
        xor a
        jp err

; the boot sector of a disk
sector: call skpsep
        call nz,drive
        jp c,baddrv
        ld (DRVNO),a
        call skpsep
        ld a,E_INP
        jp nz,err
        ld a,(DRVNO)
        or a
        call z,curdrv
        ld (DRVNO),a
        ld b,a                  ; a drive that cannot be formatted is not to be touched
        xor a
        dos 67h
        or a
        jp nz,err
        call prt
        db "Disk in drive ",0
        ld a,(DRVNO)
        add a,'A'-1
        call putc
        call prt
        db ": will only be able to boot MSX-DOS 2",13,10,0
        call prt
        db "Press any key to continue... ",0
q1:     dos 0Bh                 ; keys typed before the question do not answer it
        or a
        jr z,q2
        dos 8
        jr q1
q2:     dos 8                   ; not shown [M kmodes]
        call crlf
        call forget
        ld de,BUF
        dos 1Ah
        call regs
        dos 2Fh
        or a
        jp nz,err
        ld hl,BUF+BCODE         ; what stays: the disk's parameters and the volume id, if it has one [M kmodeboot]
        ld de,BUF+BCODE+1
        ld bc,200h-BCODE-1
        ld (hl),0
        ldir
        ld hl,18h+(BCODE-20h)*256       ; JR to our part
        ld (BUF+1Eh),hl
        ld a,(mode)
        or a
        ld (b_on+1),a
        jr z,s1
        add a,'0'-1
        ld (b_mode),a
s1:     ld hl,boot
        ld de,BUF+BCODE
        ld bc,bootend-boot
        ldir
        call regs
        dos 30h
        or a
        jp nz,err
        call forget
        jp err
baddrv: ld a,E_IDRV
        jp err

; sector 0, one, of the drive
regs:   ld a,(DRVNO)
        dec a
        ld l,a
        ld h,1
        ld de,0
        ret
; the kernel's buffers written and emptied
forget: ld a,(DRVNO)
        ld b,a
        ld d,0FFh
        dos 5Fh
        or a
        ret z
        jp err

; ---- in the boot sector, at C030h ----
; The kernel copies its first 100h bytes to C000h and calls C01Eh with carry clear, "in the disk BASIC environment" [P System
; Specification 2.00, 2.2]; an MSX-DOS 1 kernel calls it again with carry set. The driver starts by BASIC's CALL KANJI0 to KANJI3,
; and that statement we hand to the cartridges as BASIC does: the name in PROCNM, HL at the text behind it, carry set; a
; cartridge that takes it gives carry clear [P MSX2 Technical Handbook, chapter 5, 7.3.1 and 7.2]. On the FS-A1ST and FS-A1GT
; the call does not come back; the hook H.NEWS, which BASIC calls before each statement, is reached instead [M kmodeboot --marks]. (The
; first CALL KANJI gives BASIC a new stack [P MSX turbo R Technical Handbook, 3.1.7]; that this is the reason is assumed [A].) So we
; take H.NEWS for the call, and put stack, page 1 and the hook back. How the original does it is not known.
BCODE   equ 30h
RDSLT   equ 000Ch
CALSLT  equ 001Ch
EXPTBL  equ 0FCC1h
PROCNM  equ 0FD89h
HNEWS   equ 0FF3Eh              ; before each statement [P MSX2 Technical Handbook, hooks]
RSLREG  equ 0138h
ENASLT  equ 0024h
B_SP    equ 0C02Bh              ; the sector's reserved bytes behind the volume id, in memory only
B_SLOT  equ 0C02Dh
B_PG1   equ 0C02Eh

boot:
BOFF    equ 0C000h+BCODE-boot    ; (behind its label: pasmo 0.5.3)
        ret c
        call RSLREG             ; page 1's slot
        rrca
        rrca
        and 3
        ld c,a
        ld hl,EXPTBL
        add a,l
        ld l,a
        ld a,(hl)
        and 80h
        or c
        ld c,a
        jp p,b0+BOFF
        inc hl                  ; its secondary one: SLTTBL, four on
        inc hl
        inc hl
        inc hl
        ld a,(hl)
        and 0Ch
        or c
b0:     ld (B_PG1),a
        ld hl,b_name+BOFF
        ld de,PROCNM
        ld bc,7
        ldir
        ld hl,EXPTBL
        ld bc,0400h             ; four slots, from 0
b1:     push bc
        push hl
        ld a,(hl)
        and 80h
        or c
b2:     ld (B_SLOT),a
        call b_try+BOFF
        jr nc,b4
        ld a,(B_SLOT)
        add a,4                 ; the next slot of an expanded one
        bit 7,a
        jr z,b3
        bit 4,a
        jr z,b2
b3:     pop hl
        pop bc
        inc hl
        inc c
        djnz b1
        ei
        ret
b4:     pop hl
        pop bc
        ei
b_on:   ld a,0                  ; not 0: that is all
        or a
        ret nz
        ld de,KANJI*256+1       ; OFF: the driver is there, the mode off
        jp EXTBIO
; the statement to one slot; carry: not taken
b_try:  ld hl,4000h
        call b_rd+BOFF
        cp 'A'
        scf
        ret nz
        call b_rd+BOFF
        cp 'B'
        scf
        ret nz
        inc hl
        inc hl
        call b_rd+BOFF
        push af
        call b_rd+BOFF
        pop hl                  ; H = the low byte
        ld l,h
        ld h,a
        or l
        scf
        ret z
        push hl
        pop ix
        ld iy,(B_SLOT-1)
        call b_swap+BOFF
        ld hl,b_text+BOFF
        ld (B_SP),sp
        scf
        call CALSLT
; our jump into H.NEWS, or what was there back; the flags stay
b_swap: push af
        ld hl,b_jp+BOFF
        ld de,HNEWS
        ld b,3
b_sw1:  ld a,(de)
        ld c,(hl)
        ld (hl),a
        ld a,c
        ld (de),a
        inc hl
        inc de
        djnz b_sw1
        pop af
        ret
b_hook: ld sp,(B_SP)
        ld a,(B_PG1)
        ld hl,4000h
        call ENASLT
        or a                    ; taken
        jr b_swap
; the byte at HL in the slot; HL one on
b_rd:   ld a,(B_SLOT)
        call RDSLT              ; keeps HL [P MSX2 Technical Handbook, appendix 1]
        inc hl
        ret
b_jp:   jp b_hook+BOFF
b_name: db "KANJI"
b_mode: db "0"
b_text: db 0
bootend:

t_off:  db "OFF"
mode:   db 0                    ; 0 off, else the kanji mode + 1

        include "lib.asm"

XEND:
NBUF    equ XEND
XBUF    equ NBUF+12
DRVNO   equ XBUF+64
BUF     equ DRVNO+1
        end
