; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; dos2pub -- D-DOS2SIZE: can an MSXDOS2.SYS be built on published entries only? A feasibility stand-in, not the product.
;
; Every $0005 call goes to $F37D, the kernel's published function entry. The published limits of that entry (MSX-DOS 2
; System Specification 2.00, 2.3.1; Function Specification 2, 3.79) are made good here: it takes no parameters and no
; stack in page 1, so parameters there go through a buffer in page 3 and the stack is ours; it corrupts IX, IY and the
; alternate registers, so they are saved; functions 63h and 64h
; are not available there (63h published, 64h measured: error DCh), so they are answered here. Then
; \COMMAND2.COM is read to $0100 and called. Disk errors and program ends come through the published DISKVECT and
; BREAKVECT. Left out: a prompt of its own for a disk error, the search for the shell, starting BASIC.
; Which registers are pointers, and which of those are filled in: the Function Specification, per function.

F37D    equ 0F37Dh
BASE    equ 0DC00h
STK     equ 0E700h              ; HIMEM is $E7B5-$E7F5 (dos2in_20261226.out)
BNC     equ 0E200h              ; three 256-byte buffers: DE's, HL's, IX's

; Assembled at its own address; dos2pub_probe.py puts the copy-up loader ($0100) in front of it.

        org BASE
        ds 6
entry:  jp dos                  ; BASE + 6: the low byte 06h is published
u_af:   dw 0
u_bc:   dw 0
u_iy:   dw 0
u_sp:   dw 0
alts:   ds 8
regs:                           ; the three pointer registers, in the buffers' order
u_de:   dw 0
u_hl:   dw 0
u_ix:   dw 0
orig:   ds 6                    ; as the caller gave them, when copied
k_ix:   dw 0
used:   db 0                    ; bit n: buffer n in use
abrt:   dw 0                    ; the program's abort routine (63h)
errh:   dw 0                    ; its disk-error routine (64h)
code:   dw 0                    ; how it ended, for JOIN: C, B
diskw:  dw diskh
brkw:   dw break
ramslt: db 0
handle: db 0
        ds BASE+100h-$
        jp wboot                ; BASE + 100h: the 17 entries; + 103h, the low byte 03h is published
        jp wboot
        jp const
        jp conin
        jp conout
        rept 12
        jp noret
        endm
        dw vers                 ; + 133h, after the table: COMMAND2's VER prints the text it points to (measured)
vers:   db "stand-in of zerobas-dos, 2.30",0

dos:    ld (u_hl),hl
        ld (u_de),de
        ld (u_bc),bc
        ld (u_ix),ix
        ld (k_ix),ix
        ld (u_iy),iy
        push af
        pop hl
        ld (u_af),hl
        ld (u_sp),sp
        ld sp,STK
        ld hl,(u_af)
        ex af,af'
        exx
        ld (alts),hl
        ld (alts+2),de
        ld (alts+4),bc
        push af
        pop hl
        ld (alts+6),hl
        exx
        ex af,af'
        ld a,c
        ld (fnow),a
        or a
        jp z,0                  ; back to whatever loaded the program
        cp 62h
        ld a,b
        ld b,0
        jp z,break              ; the program ends with code B
        ld a,c
        cp 64h
        jr nz,d0
        ld (errh),de
        jr d00
d0:     cp 63h
        jr nz,d1
        ld (abrt),de
d00:
        ld hl,0044h             ; A = 0, Z
        ld (u_af),hl
        jp dret
d1:     ld b,0
        cp 71h
        jr nc,d2                ; past the table: no pointers
        ld l,a
        ld h,0
        ld de,ptab
        add hl,de
        ld b,(hl)
d2:     ld a,b
        ld (mask),a
        xor a
        ld (used),a
        ld ix,regs
        ld c,1                  ; bit 0, 1, 2: DE, HL, IX
        ld d,BNC/256
d3:     ld a,(mask)
        and c
        jr z,d4
        ld a,(ix+1)
        and 0C0h
        cp 40h
        jr nz,d4
        ld a,(used)
        or c
        ld (used),a
        ld l,(ix+0)
        ld h,(ix+1)
        ld (ix+orig-regs),l
        ld (ix+orig-regs+1),h
        ld e,0
        ld (ix+0),e
        ld (ix+1),d
        push bc
        push de
        ld bc,256
        ldir
        pop de
        pop bc
d4:     inc d
        inc ix
        inc ix
        sla c
        bit 3,c
        jr z,d3
        ld hl,(u_af)
        push hl
        pop af
        ld bc,(u_bc)
        ld de,(u_de)
        ld hl,(u_hl)
        ld ix,(u_ix)
        push ix
kcall:  call F37D
kret:
        pop ix
        ld (u_bc),bc
        ld (u_de),de
        ld (u_hl),hl
        push af
        pop hl
        ld (u_af),hl
        ; results back: a filled-in buffer to where the caller had it
        ld hl,orig
        ld c,1
        ld d,BNC/256
d5:     ld a,(used)
        and c
        jr z,d6
        ld a,(mask)
        rrca
        rrca
        rrca
        rrca
        and c
        jr z,d6
        push hl
        push bc
        push de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ex de,hl
        ld l,0
        ld bc,256
        ld a,(mask)
        and 7
        cp 1
        jr z,d5b
        ld c,64                 ; with a second pointer near by: only a file info block's / a name's length
        ld b,0
d5b:    ldir
        pop de
        pop bc
        pop hl
d6:     inc d
        inc hl
        inc hl
        sla c
        bit 3,c
        jr z,d5
        ld hl,u_de              ; a returned pointer into a buffer: into the caller's string again
        call reloc
        ld hl,u_hl
        call reloc
        ld a,(fnow)
        cp 61h
        jr nz,d7
        ld hl,(code)            ; JOIN at $F37D does not know it (System 2.00, 2.3.3; Function 3.78)
        ld (u_bc),hl
        ld hl,0
        ld (code),hl
d7:     cp 6Fh
        jr nz,dret
        ld hl,0230h             ; MSXDOS2.SYS's version, ours to give (the kernel says 0)
        ld (u_de),hl
dret:   exx
        ex af,af'
        ld hl,(alts+6)
        push hl
        pop af
        ld bc,(alts+4)
        ld de,(alts+2)
        ld hl,(alts)
        ex af,af'
        exx
        ld ix,(k_ix)
        ld iy,(u_iy)
        ld bc,(u_bc)
        ld de,(u_de)
        ld hl,(u_af)
        push hl
        pop af
        ld sp,(u_sp)
        ld hl,(u_hl)
        ret

; DISKVECT (System 2.00, 2.3.2): A drive, A' the MSX-DOS 2 error, B flags, DE sector; C = 0 ignore, 1 retry, 2 abort
; to the program's routine (Function 3.80): A error, B drive, C flags, DE; A = 0 system's, 1 abort, 2 retry, 3 ignore
diskh:  ld c,b
        ld b,a
        ex af,af'
        ld hl,(errh)
        ld (dx+1),hl
        ld l,a
        ld a,h
        push hl
        ld hl,(errh)
        ld a,h
        or l
        pop hl
        ld a,l
        jr z,dabort             ; no prompt of our own in this test: abort
dx:     call 0
        cp 2
        ld c,1
        ret z
        cp 3
        ld c,0
        ret z
dabort: ld c,2
        ret
; BREAKVECT (2.3.3): A the code, B the secondary one; the stack as at the call
break:  ld sp,(u_sp)
        ld c,b
        ld b,a
        ld (code),bc
        ld hl,(abrt)
        ld a,h
        or l
        jp z,0
        ld (bx+1),hl
        ld a,b
        ld b,c
bx:     call 0
        ld b,a                  ; the routine may change the code
        ld c,0
        ld (code),bc
        jp 0

; (hl) a register's cell: when it points into buffer n in use, make it orig(n) + the offset
reloc:  inc hl
        ld a,(hl)
        sub BNC/256
        ret c
        cp 3
        ret nc
        ld e,a
        ld b,a
        inc b
        ld a,(used)
r1:     rrca
        djnz r1
        ret nc
        ld a,e
        add a,a
        ld e,a
        ld d,0
        push hl
        ld hl,orig
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        pop hl
        dec hl
        ld a,(hl)
        add a,e
        ld (hl),a
        inc hl
        ld a,0
        adc a,d
        ld (hl),a
        ret
mask:   db 0
fnow:   db 0

; bit 0 DE, 1 HL, 2 IX a pointer whose data the kernel copies; bits 4-6: it fills them in
ptab:   db 0,0,0,0,0,0,0,0,0,1,11h,0,0,0,0,11h                         ; 00-0F
        db 11h,11h,11h,11h,11h,11h,11h,11h,0,0,0,0,0,0,0,0              ; 10-1F
        db 0,11h,11h,11h,11h,0,11h,11h,11h,0,0,0,0,0,0,0                ; 20-2F
        db 0,11h,0,0,0,0,0,0,0,0,0,0,0,0,0,0                            ; 30-3F
        db 47h,44h,47h,1,1,0,0,0,0,0,0,0,1,1,3,3                        ; 40-4F
        db 1,1,0,2,2,0,0,0,0,11h,1,1,23h,0,11h,0                        ; 50-5F
        db 0,0,0,0,0,0,11h,0,0,0,0,13h,3,22h,0,0                        ; 60-6F
        db 0                                                            ; 70

; character BIOS calls (Program Interface Specification 2.4)
conout: ld e,c
        ld c,2
        jr bcall
conin:  ld c,8
        jr bcall
const:  ld c,0Bh
bcall:  jp entry
noret:  xor a
        ret

wboot:  ld sp,STK-100h        ; not the call handler's own
        ld a,(ramslt)
        ld h,40h
        call 0024h              ; the mapper RAM slot in page 1
        ei
        ld a,0C3h
        ld (0),a
        ld (5),a
        ld hl,BASE+103h
        ld (1),hl
        ld hl,entry
        ld (6),hl
        ld de,80h
        ld c,1Ah
        call entry
        ld de,cmdnam
        xor a
        ld c,43h
        call entry              ; open
        or a
        jp nz,fail
        ld a,b
        ld (handle),a
        ld de,100h
        ld hl,8000h
        ld c,48h
        call entry              ; read
        or a
        jp nz,fail
        ld a,(handle)
        ld b,a
        ld c,45h
        call entry              ; close
        ld sp,(6)
        ld hl,0
        push hl
        jp 100h
fail:   ld de,msg
        ld c,9
        call entry
fhlt:   jr fhlt
cmdnam: db "\COMMAND2.COM",0
msg:    db "stand-in: no COMMAND2.COM$"


start:  ld sp,STK-100h
        ld hl,diskw
        ld (0F323h),hl          ; DISKVE, BREAKV: pointers to a word with the routine's address (DOS 1, measured)
        ld hl,brkw
        ld (0F325h),hl
        ld de,0401h
        xor a
        call 0FFCAh
        ld (ramslt),a
        jp wboot
