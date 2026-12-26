; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; The resident part of MSXDOS2.SYS (docs/interface/dos2.md; docs/dos2-build.md). Assembled for $DB00 on its own;
; msxdos2.asm, the loader, includes its bytes and symbols.
;
; Every function goes to $F37D, the kernel's published entry (System Specification 2.00, 2.3). What that entry does not
; do for a program is done here: parameters and a stack in page 1, IX, IY and the alternate registers kept, functions
; 63h and 64h, the ended program's code for 61h, MSXDOS2.SYS's version for 6Fh; and the parts that are MSXDOS2.SYS's
; own: the disk-error question, a program's end, the CP/M BIOS table, loading COMMAND2.COM.

        include "../inc/msxdos2.inc"

        org RBASE
        db 22h,0,0,0,0,0        ; published: six bytes, the CP/M version and a serial number (Program Interface 2.3)
entry:  jp fast                 ; ($0005); the low byte 06h is published

; What each function points at. Low nibble, DE: 1 an FCB, 2 a string or a file info block, 3 a 64-byte buffer to fill,
; 4 a line buffer, 5 a string to '$'. High nibble: bit 0 HL a string, bit 1 IX a file info block to fill, bit 2 HL an
; 11-byte buffer to fill. (Function Specification; file data and environment strings need nothing: the kernel reaches
; them in the program's own RAM, System Specification 2.00, 2.3.1.) Bit 7: no pointer, but more to do than fast does.
; The table does not cross a page (fast).
ptab:   db 80h,0,0,0,0,0,0,0,0,5,4,0,0,0,80h,1                             ; 00-0F
        db 1,1,1,1,1,1,1,1,0,0,0,80h,80h,80h,80h,80h                             ; 10-1F
        db 80h,1,1,1,1,0,1,1,1,0,0,0,0,0,0,0                             ; 20-2F
        db 0,3,0,0,0,0,0,0,0,0,0,0,0,0,0,0                              ; 30-3F
        db 32h,20h,32h,2,2,0,0,0,0,0,0,0,2,2,12h,12h                    ; 40-4F
        db 2,2,0,10h,10h,0,0,0,0,3,2,2,42h,0,3,0                        ; 50-5F
        db 0,80h,80h,80h,80h,0,3,0,0,0,0,0,0,0,0,80h,0                                               ; 60-70
PTABN   equ $-ptab

; ---- a function call ----
; Most functions have no pointer and nothing to be done for them: registers saved, the kernel, registers back. The pushes
; fill the cells k_ix ... alt_hl, where break finds them; the kernel works on our stack below them.
fast:   ld (u_sp),sp
        ld sp,SAVTOP
        push ix
        push iy
        ex af,af'
        push af
        ex af,af'
        exx
        push bc
        push de
        push hl
        exx                     ; SP = STK0
        push hl
        push af
        xor a
        ld (LOADFL),a
        ld a,c
        cp PTABN
        jr nc,slow
        ld hl,ptab
        add a,l
        ld l,a
        ld a,(hl)
        or a
        jr nz,slow
        pop af
        pop hl
        call F37D
        exx
        pop hl
        pop de
        pop bc
        exx
        ex af,af'
        pop af
        ex af,af'
        pop iy
        pop ix
        ld sp,(u_sp)
        ret
slow:   pop hl
        ld (u_af),hl
        pop hl
        ld (u_hl),hl
        jr d0
; a call from inside a disk-error routine (diskh puts JR nested at fast: not in the jump at entry, which COMMAND2.COM's
; own $0005 does not come by) stays on the kernel's stack: the kernel
; would start that one afresh for any other (System Specification 2.00, 2.3.1)
nested: ld (u_sp),sp
        ld (u_hl),hl
        push af
        pop hl
        ld (u_af),hl
        ld (k_ix),ix
        ld (k_iy),iy
        ex af,af'
        exx
        ld (alt_hl),hl
        ld (alt_de),de
        ld (alt_bc),bc
        push af
        pop hl
        ld (alt_af),hl
        exx
        ex af,af'
        xor a
        ld (LOADFL),a
d0:     ld (u_de),de
        ld (u_bc),bc
        ld (u_ix),ix
        ld a,c
        ld (fn),a
        or a
        jp z,term0
        cp 0Eh
        jp z,seldsk
        cp 62h
        jp z,term
        cp 63h
        jp z,defab
        cp 64h
        jp z,defer
        ld b,0                  ; B: the function's pointers (ptab)
        cp PTABN
        jr nc,d1
        ld l,a
        ld h,0
        ld de,ptab
        add hl,de
        ld b,(hl)
d1:     xor a
        ld (used),a
        or b
        call nz,parin
again:  ld hl,(u_af)
        push hl
        pop af
        ld bc,(u_bc)
        ld de,(u_de)
        ld hl,(u_hl)
        ld ix,(u_ix)
kcall:  call F37D
kret:
kret2:  ld (u_bc),bc
        ld (u_de),de
        ld (u_hl),hl
        push af
        pop hl
        ld (u_af),hl
        ld a,(used)
        or a
        call nz,parout
        ld a,(fn)
        cp 61h
        jr z,join
        cp 6Fh
        jp z,vers6F
        cp 1Bh
        jr nz,unused
        ld (k_ix),ix            ; 1Bh returns two pointers there
        ld (k_iy),iy
        jp dret
unused: sub 1Ch                 ; 1Ch-20h: no functions, but not refused as the kernel does here
        cp 5
        jr c,dok
dret:   exx
        ex af,af'
        ld hl,(alt_af)
        push hl
        pop af
        ld bc,(alt_bc)
        ld de,(alt_de)
        ld hl,(alt_hl)
        ex af,af'
        exx
        ld ix,(k_ix)
        ld iy,(k_iy)
        ld bc,(u_bc)
        ld de,(u_de)
        ld hl,(u_af)
        push hl
        pop af
        ld hl,(u_hl)
        ld sp,(u_sp)
        ret

term0:  ld b,a                  ; 00h: 62h with code 0
term:   ld a,b
        ld b,0
        jp break1
defab:  ld (abrt),de
        jr dok
defer:  ld (errh),de
dok:    ld hl,0044h             ; A = 0, Z
        ld (u_af),hl
        jp dret
join:   ld hl,(code)            ; 61h at $F37D does not know how the program ended (Function Specification 3.77)
        ld (u_bc),hl
        ld hl,0
        ld (code),hl
        ld (u_hl),hl
        jp dret
vers6F: ld hl,DOSVER            ; 6Fh: the kernel's own answer has no MSXDOS2.SYS in it
        ld (u_de),hl
        jp dret

        ds BIOS-$

; ---- the CP/M BIOS table (Program Interface Specification 2.4), and the version text's address after it ----
        jp wboot
        jp wboot                ; ($0000); the low byte 03h is published
        jp const
        jp conin
        jp conout
        jp list
        jp punch
        jp reader
        rept 7
        jp noret
        endm
        jp lstst
        jp noret
        dw vertxt               ; COMMAND2's VER prints this one (measured: dos2.md, D)
vertxt: db "MSXDOS2.SYS version 2.30",0

; Straight to the machine, past redirection, Ctrl-C and tabs, on a stack of ours (STKW: STK0 may hold the call that a
; disk-error routine is in); all but AF and HL comes back. (dos2hand_20261226.out)
const:  call cons1              ; 0 or FFh
        or a
        ret z
        ld a,0FFh
        ret
cons1:  call bios
        dw 009Ch                ; CHSNS
conin:  call bios
        dw 009Fh                ; CHGET
conout: ld a,c
        call bios
        dw 00A2h                ; CHPUT
list:   ld a,c
        call bios
        dw 00A5h                ; LPTOUT
lstst:  call bios
        dw 00A8h                ; LPTSTT
punch:  ld a,c
        ld hl,AUXOUT
        jr aux
reader: ld hl,AUXIN
aux:    ld (bjp+1),hl
        push hl                 ; (no return address into a table: one word all the same)
        jr bio1
bios:   ld hl,bmain
        ld (bjp+1),hl
bio1:   pop hl                  ; what called gives the entry's address behind it, and is not gone back to
        ld (b_sp),sp
        ld sp,STKW
        push bc
        push de
        push ix
        push iy
        ex af,af'               ; CALSLT uses the alternate registers
        push af
        ex af,af'
        exx
        push bc
        push de
        push hl
        exx
bjp:    call 0
        exx
        pop hl
        pop de
        pop bc
        exx
        ex af,af'
        pop af
        ex af,af'
        pop iy
        pop ix
        pop de
        pop bc
        ld sp,(b_sp)
        ret
bmain:  ld e,(hl)
        inc hl
        ld d,(hl)
        push de
        pop ix
        ld iy,(EXPTBL-1)
        jp CALSLT
noret:  ld a,0FFh
        ret

; 0Eh: also the drive byte that CP/M programs read at $0004 (Program Interface 2.3). Which drives there are is asked
; before (18h, one bit each): a call after it would wipe the error code that 65h has to give.
seldsk: ld c,18h
        call F37D
        ld a,(u_de)
        cp 8
        jr nc,sd2
        ld b,a
        inc b
sd1:    srl l
        djnz sd1
        jr nc,sd2               ; no such drive
        ld (4),a
sd2:    ld bc,(u_bc)
        ld de,(u_de)
        push de
        call F37D
        pop de                  ; the kernel gives E + 1 back, the original the program's own E
        jp kret2

; ---- parameters in page 1: through buffers of ours. B = the function's ptab byte ----
; a pointer from $3F00 up counts: its data may reach page 1
inp1:   ld a,h
        sub 3Fh
        cp 41h
        ret

parin:  ld a,b
        ld (ptyp),a
        and 0Fh
        jr z,pi_hl
        ld hl,(u_de)
        call inp1
        jr nc,pi_hl
        ld (o_de),hl
        ld a,1
        ld (used),a
        ld de,BUFDE
        ld (u_de),de
        ld a,(ptyp)
        and 0Fh
        cp 5
        jr z,dollar
        call cpin
pi_hl:  ld a,(ptyp)
        and 50h
        jr z,pi_ix
        ld hl,(u_hl)
        call inp1
        jr nc,pi_ix
        ld (o_hl),hl
        ld a,(used)
        or 2
        ld (used),a
        ld de,BUFHL
        ld (u_hl),de
        ld a,2
        call cpin
pi_ix:  ld a,(ptyp)
        and 20h
        ret z
        ld hl,(u_ix)
        call inp1
        ret nc
        ld (o_ix),hl
        ld a,(used)
        or 4
        ld (used),a
        ld de,BUFIX
        ld (u_ix),de
        ld bc,64
        ldir
        ret

; HL to DE, as much as its type A asks: 1 an FCB, 3 64 bytes, 4 a line buffer; 2 a string, or a block of 64 (FFh first)
cpin:   ld bc,37
        dec a
        jr z,cp1
        ld c,64
        dec a
        jr z,cpstr
        dec a
        jr z,cp1
        ld c,(hl)               ; a line buffer: its size byte, + 2
        inc bc
        inc bc
cp1:    ldir
        ret
cpstr:  ld a,(hl)
        inc a
        jr z,cp1
        ld b,0FFh
cps1:   ld a,(hl)
        ld (de),a
        inc hl
        inc de
        or a
        ret z
        djnz cps1
        xor a                   ; longer than any path: cut, and the kernel refuses it
        ld (de),a
        ret

; 09h with its string in page 1: buffers full, one call each. Drops parin's return address.
dollar: pop af
dol1:   ld hl,(o_de)
        ld de,BUFDE
        ld b,0FFh
dol2:   ld a,(hl)
        ld (de),a
        cp '$'
        jr z,dol3
        inc hl
        inc de
        djnz dol2
        ld (o_de),hl
        ld a,'$'
        ld (de),a
        ld de,BUFDE
        ld c,09h
        call F37D
        jr dol1
dol3:   jp again                ; the last piece: as any other call

; results: what the kernel filled in to where the program has it, and pointers into our buffers made its own again
parout: ld a,(used)
        rrca
        jr nc,po_hl
        ld a,(ptyp)
        and 0Fh
        cp 2
        jr z,po_ptr             ; a string or block, a string to '$': read only
        cp 5
        jr z,po_ptr
        ld hl,BUFDE
        ld de,(o_de)
        call cpin
po_ptr: ld a,(fn)
        cp 51h                  ; returns a time in DE
        jr z,po_hl
        ld hl,u_de
        call reloc
po_hl:  ld a,(ptyp)
        and 40h
        jr z,po_ix
        ld a,(used)
        and 2
        jr z,po_ix
        ld hl,BUFHL
        ld de,(o_hl)
        ld bc,11
        ldir
po_ix:  ld a,(used)
        and 4
        jr z,po_end
        ld hl,BUFIX
        ld de,(o_ix)
        ld bc,64
        ldir
        ld (u_de),de            ; as the original leaves it
po_end: ld a,(fn)
        cp 59h                  ; those that return a pointer in HL
        jr z,po_e1
        cp 5Bh
        jr z,po_e1
        cp 5Ch
        jr z,po_e1
        cp 5Eh
        ret nz
po_e1:  ld hl,u_hl

; (HL): a returned register. In BUFDE or BUFHL while that is in use: the program's own pointer + the offset
reloc:  push hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld bc,(o_de)
        ld hl,BUFDE
        ld a,(used)
        rrca
        call c,rel1
        ld bc,(o_hl)
        ld hl,BUFHL
        ld a,(used)
        and 2
        call nz,rel1
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
        ret
rel1:   ex de,hl                ; HL the value, DE the buffer
        push hl
        or a
        sbc hl,de
        ld a,h
        or a
        jr nz,rel2
        add hl,bc
        pop de
        ex de,hl                ; DE the program's address
        ret
rel2:   pop de
        ret

; ---- DISKVECT (System Specification 2.00, 2.3.2): A the drive, A' the MSX-DOS 2 error, B flags, DE the sector; on the
; kernel's stack, inside a call of ours. Returns C = 0 ignore, 1 retry, 2 abort ----
diskh:  ld c,b
        inc a
        ld b,a                  ; as function 64h's routine wants it: 1 = A:
        ld a,(nest)
        or a
        ld a,2
        jp nz,dh_out            ; an error inside an error routine: abort
        ex af,af'
        ld (e_code),a
        ld (e_bc),bc
        ld (e_de),de
        ld hl,CALLV             ; the call that failed is not over: keep its record
        ld de,CALLS
        ld bc,CALLN
        ldir
        ld a,1
        ld (nest),a
        ld hl,256*(nested-fast-2)+18h
        ld (fast),hl            ; JR nested
        ld bc,0070h             ; the question goes to the console, whatever is redirected (Function 3.92)
        ld a,1
        call entry
        ld a,b
        ld (redir),a
        ld hl,(errh)
        ld a,h
        or l
        jr z,ask
        ld (dx+1),hl
        push ix                 ; the routine may destroy these (Function 3.80), the kernel wants them back
        push iy
        exx
        push bc
        push de
        push hl
        exx
        ld a,(e_code)
        ld bc,(e_bc)
        ld de,(e_de)
dx:     call 0
        exx
        pop hl
        pop de
        pop bc
        exx
        pop iy
        pop ix
        or a                    ; 0: the system asks; 2 retry, 3 ignore; 1 and, as the original has it, any other: abort
        jr z,ask
        ld c,1
        cp 2
        jr z,dh_end
        dec c
        cp 3
        jr z,dh_end
        ld c,2
        jr dh_end
ask:    call question
dh_end: push bc
        ld a,(redir)
        ld b,a
        ld c,70h
        ld a,1
        call entry
        ld hl,CALLS
        ld de,CALLV
        ld bc,CALLN
        ldir
        call unnest
        pop bc
        ret
dh_out: ld c,a
        ret
unnest: xor a
        ld (nest),a
        ld hl,73EDh
        ld (fast),hl            ; LD (u_sp),SP again
        ret

; the question; C = the answer as DISKVECT returns it
question:
        call crlf
        ld a,(e_code)
        call explain
        ld hl,t_read
        ld a,(e_bc)
        rrca
        jr nc,q1
        ld hl,t_write
q1:     call puts
        ld hl,t_drive
        call puts
        ld a,(e_bc+1)
        call letter
        call crlf
q2:     ld hl,t_ar
        ld a,(e_bc)
        and 2                   ; ignore not recommended: not shown, though I works (command manual, disk errors)
        jr nz,q3
        ld hl,t_ari
q3:     call puts
        call key
        and 0DFh
        ld c,2
        cp 'A'
        ret z
        dec c
        cp 'R'
        ret z
        dec c
        cp 'I'
        ret z
        jr q2

; ---- BREAKVECT (2.3.3): A why, B a second code; the stack as at the call ----
break:  ld hl,nest              ; from inside an error routine: the outer call ends
        ld c,(hl)
        ld (hl),0
        inc c
        dec c
        jr z,break1
        ld hl,73EDh
        ld (fast),hl            ; LD (u_sp),SP again
        ex af,af'
        ld a,b
        ld hl,CALLS
        ld de,CALLV
        ld bc,CALLN
        ldir
        ld b,a
        ex af,af'
break1: ld sp,(u_sp)            ; (the kernel enters with it; function 62h does not)
        ld hl,(abrt)
        ld (bx+1),hl
        ld d,a
        ld a,h
        or l
        ld a,d
        jr z,bdone
        exx                     ; IX, IY and the alternate registers as the program had them (Function 3.79)
        ex af,af'
        ld hl,(alt_af)
        push hl
        pop af
        ld bc,(alt_bc)
        ld de,(alt_de)
        ld hl,(alt_hl)
        ex af,af'
        exx
        ld ix,(k_ix)
        ld iy,(k_iy)
bx:     call 0                  ; the routine may change the codes, or never return
bdone:  ld sp,STKW
        ld h,a
        ld l,b
        ld (code),hl            ; 61h's B and C
        ld a,(seg0)             ; page 0 is where the way back starts
        call putp0
        jp 0

; ---- the warm boot: whoever loaded a program puts its own address at $0001; this one starts the shell ----
wboot:  ld sp,STKW
        call unnest
        ld a,(ramslt)
        ld h,40h
        call ENASLT
        ld a,(ramslt)
        ld h,80h
        call ENASLT
        ld a,(seg1)
        call putp1
        ld a,(seg2)
        call putp2
        ei
        ld hl,0
        ld (abrt),hl
        ld (errh),hl
        ld a,(code+1)           ; .OKCMD, .BADCM: a shell that ran the command it was given, or did not find it. It runs
        cp 8Ch                  ; again as it is in memory: nothing loaded, no handle closed; $0037 = 0 tells it so, $FF:
        jr z,silent             ; loaded. LOAD_FLAG (Program Interface, 3.5; dos2shell_20261226.out)
        cp 8Eh
        jr z,silent
        ld bc,0061h             ; join 0: handles, segments and processes of whatever ran before are gone
        call entry
        ld a,0FFh
        ld (lflag),a
        ld a,b
        or a
        jr z,wb1
        push af                 ; "*** why it ended"
        call crlf
        ld hl,t_stars
        call puts
        pop af
        call explain
        call crlf
        jr wb1
silent: ld hl,0
        ld (code),hl
        xor a
        ld (lflag),a
wb1:    ld a,0C3h
        ld (0),a
        ld (5),a
        ld hl,BIOS+3
        ld (1),hl
        ld hl,entry
        ld (6),hl
        ld de,80h
        ld c,1Ah
        call entry
        ld a,(lflag)
        or a
        jr z,wbrun
        ld de,cmdnam            ; COMMAND2.COM in the root of the drive we were started from; not the SHELL item, which
        ld a,1                  ; is COMMAND2.COM's own (dos2shell_20261226.out)
        ld c,43h
        call entry
        or a
        jr nz,insert
wbread: ld de,TPA
        ld hl,RBASE-TPA
        ld c,48h
        push bc
        call entry
wbclos: pop bc
        push af
        ld c,45h
        call entry
        pop af
        or a
        jr nz,insert
wbrun:  ld hl,once              ; the command line stands for the first start only
        ld a,(hl)
        ld (hl),0
        ld (80h),a
        ld a,(lflag)
        ld (LOADFL),a
        ld sp,RBASE
        ld hl,0
        push hl                 ; a RET ends it
        ld bc,00FFh
        ld de,RBASE-1
        xor a
wbgo:   jp TPA
insert: call crlf
        ld hl,t_ins
        call puts
        ld a,(cmdnam)
        sub 'A'-1
        call letter
        call crlf
        ld hl,t_key
        call puts
        call key
        jp wb1

; ---- small ones ----
key:    ld c,0Bh                ; keys typed before the question do not answer it [M wkerr]
        call entry
        or a
        jr z,key1
        ld c,8
        call entry
        jr key
key1:   ld c,8                  ; a key, shown if it has a picture, and a new line (Enter, ESC, BS, TAB show nothing: measured)
        call entry
        push af
        cp ' '
        call nc,putc
        call crlf
        pop af
        ret
letter: add a,'A'-1             ; a drive, 1 = A:
        call putc
        ld a,':'
putc:   ld e,a
        ld c,2
        jp entry
crlf:   ld a,13
        call putc
        ld a,10
        jr putc
puts:   ld a,(hl)
        or a
        ret z
        push hl
        call putc
        pop hl
        inc hl
        jr puts
explain:                        ; print the text of error A
        ld b,a
        ld de,EXPL
        ld c,66h
        call entry
        ld hl,EXPL
        jr puts
putp0:  jp 0                    ; the mapper routines PUT_P0, P1, P2 (Program Interface 5.3), filled in at the start
putp1:  jp 0
putp2:  jp 0

t_read: db " reading",0
t_write: db " writing",0
t_drive: db " drive ",0
t_ar:   db "Abort or Retry (A/R)? ",0
t_ari:  db "Abort, Retry or Ignore (A/R/I)? ",0
t_stars: db "*** ",0
t_ins:  db "Insert COMMAND2.COM disk in drive ",0
t_key:  db "Press any key to continue... ",0
cmdnam: db 'A:\COMMAND2.COM',0  ; the drive filled in at the start
diskw:  dw diskh
brkw:   dw break
once:   db 0                    ; the command line's length, until the first shell has it
r_fend:

; ---- variables, zero at the start; not in the file ----
r_vars:
e_code: ds 1                    ; the disk error: code; flags and drive; sector
e_bc:   ds 2
e_de:   ds 2
redir:  ds 1
b_sp:   ds 2                    ; a BIOS entry's caller
nest:   ds 1                    ; not 0 inside DISKVECT
abrt:   ds 2                    ; 63h's routine
errh:   ds 2                    ; 64h's
code:   ds 2                    ; how the last program ended: second code, code
lflag:  ds 1                    ; LOAD_FLAG for the shell: its calls below would clear the cell itself
ramslt: ds 1
seg0:   ds 1                    ; the TPA's segments
seg1:   ds 1
seg2:   ds 1
EXPL:   ds 64
BUFIX:  ds 64
BUFHL:  ds 256
BUFDE:  ds 258
        ds 128                  ; 30 used in dos2hand_20261226.out: the kernel has a stack of its own
STK0:                           ; every call but those from a disk-error routine
CALLV:                          ; the call going on
alt_hl: ds 2                    ; the alternate registers, IY and IX to give back: fast pushes them
alt_de: ds 2
alt_bc: ds 2
alt_af: ds 2
k_iy:   ds 2
k_ix:   ds 2
SAVTOP:
u_sp:   ds 2
u_af:   ds 2                    ; the registers as given, then as returned
u_bc:   ds 2
u_de:   ds 2
u_hl:   ds 2
u_ix:   ds 2
o_de:   ds 2                    ; the program's pointer, where a buffer stands in for it
o_hl:   ds 2
o_ix:   ds 2
fn:     ds 1
ptyp:   ds 1
used:   ds 1                    ; bit 0 BUFDE, 1 BUFHL, 2 BUFIX in use
CALLN   equ $-CALLV
CALLS:  ds CALLN                ; the call a disk error interrupted
        ds 288                  ; 148 used there
STKW:                           ; the start and the warm boot, which make calls themselves
r_vend:
