; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; warm -- build-design blockers (2026-12-14): what the warm boot gives the next program, the Ctrl-C target word, and
; the setup for the reload-size test. One program, a mode letter as its argument (WARM S, WARM C, ...):
;   S  save a copy of $0000-$0007 (+ "WARM") at $A000, set the DMA to $9000, write OUR bytes 5Ah A5h into $0003-$0004
;      and C9h 5Ah A5h into $0005-$0007, then end by RET (to the $0000 on its stack)
;   F  the same, but end with function 00h, called through a copy of the $0005 jump taken before the change
;   C  check: "M+" if the copy survived; per byte $0000-$0007 '=' as saved, 'x' still OUR byte, '?' neither (no value
;      is printed); "D=" the current drive (19h); then SFIRST with the DMA left as found: 'A' if $0080-$009F changed,
;      'B' if $9000-$901F changed (both filled with EEh first), and SFIRST's A
;   D  select drive B (0Eh, E = 1), print "D.", end
;   K  Ctrl-C: keep the word at $F325 (never printed), put OUR routine's address there, print "K?", CONIN; our routine
;      records "TRAP", SP, port A8h and IFF2 at $A100, puts the word back and jumps to it. If CONIN returns: "R=" A
;   J  as K, but $F325 points to a word of ours that holds our routine's address (an indirect pointer); our routine
;      then hands on through the word the original $F325 points to
;   G  disk error: $F323 points to a word of ours holding OUR routine's address; print "G?", wait for a key (CONIN:
;      the session ejects the disk first), then RDABS (2Fh) of drive A's sector 0 into $9000. Our routine, entered on
;      the error, records "DERR", AF, BC, DE, HL, SP, port A8h and IFF2 at $A110 (an interface crossing into our code),
;      puts $F323 back and hands on, registers restored, through the word the original $F323 points to. If RDABS
;      returns: "R=" A
;      G with a digit: 0 (or none) RDABS sector 0 (the session ejects the disk: "Not ready"); 1 RDABS sector 1440,
;      past the end of a 720 KB disk (zerobas's D-DISKVE case); 2 RDABS sector 0 then WRABS it back (the session
;      swaps in a write-protected copy: "Write protect"); 3 SFIRST "????????.???" on drive A (the session swaps in a
;      disk with a bad media byte / FAT: the BDOS logs it in); 4 FOPEN "BAD.TXT" on drive A, then RDSEQ up to 40 times (5 KB: past the 4 KB file)
;      while A = 0 (the session swaps in a disk of ours whose file has a broken cluster chain); "N=" the records read (hex), "R=" the last A. The record also gets two class letters, P for the original
;      $F323 pointer and H for the handler address it holds: K from ($0006) up (MSXDOS.SYS's memory), C in $C000 up to
;      ($0006) (COMMAND.COM's resident area), T below $C000 -- a class, never a value
;   H  as G, but our routine does not hand on: it RETurns with the registers it was entered with -- or, with a digit
;      after the H (WARM H 1), with C := that digit (who prints the
;      prompt -- the ROM or MSXDOS.SYS's handler -- and called or jumped: a RET after a jump would crash)
;   E  as G, but OUR routine's address straight in $F323 (the direct form, a control); hands on to the original as is
;   T  print the $A100 record ("T SP=.... A8=.. EI=.") or "T none", then the $A110 record ("E AF=... ") or "E none"
;   Z  print "Z.", fill $0800-$C3FF with A5h (COMMAND.COM's resident part included, so the check fails), end: the
;      reload test's set-up (fake.asm reads the bytes past its end)

SAVE    equ 0A000h
TREC    equ 0A100h
EREC    equ 0A110h
DMA2    equ 9000h

        org 0100h

start:  ld hl,0081h
skip:   ld a,(hl)
        inc hl
        cp ' '
        jr z,skip
        ld (mode),a
        push hl
hd:     ld a,(hl)                   ; an optional digit after the mode letter (H's C)
        inc hl
        cp ' '
        jr z,hd
        sub '0'
        cp 10
        jr nc,hd1
        ld (hval),a
        ld a,1
        ld (hflag),a
hd1:    pop hl
        ld a,(mode)
        cp 'S'
        jp z,mset
        cp 'F'
        jp z,mset
        cp 'C'
        jp z,mchk
        cp 'D'
        jp z,mdrv
        cp 'K'
        jp z,mkey
        cp 'J'
        jp z,mkey
        cp 'G'
        jp z,merr
        cp 'E'
        jp z,merr
        cp 'H'
        jp z,merr
        cp 'T'
        jp z,mtrp
        cp 'Z'
        jp z,mzap
        ld de,s_what
        jp prt

; ---- S / F ----
mset:   ld hl,0
        ld de,SAVE
        ld bc,8
        ldir
        ld hl,s_warm
        ld bc,4
        ldir
        ld hl,(0006h)               ; the $0005 jump's target, for F's function 00h
        ld (bjp+1),hl
        ld de,s_set
        call prt
        ld hl,DMA2
        call fill32
        ld de,DMA2
        ld c,1Ah
        call 0005h
        ld hl,clob
        ld de,0003h
        ld bc,5
        ldir
        ld a,(mode)
        cp 'F'
        ret nz
        ld c,0
bjp:    jp 0

; ---- C ----
mchk:   ld hl,SAVE+8
        ld de,s_warm
        ld b,4
        ld c,'+'
mg:     ld a,(de)
        cp (hl)
        jr z,mg1
        ld c,'-'
mg1:    inc hl
        inc de
        djnz mg
        ld a,c
        ld (sfa),a                  ; (pch destroys C)
        ld e,'M'
        call pch
        ld a,(sfa)
        ld e,a
        call pch
        ld e,' '
        call pch
        ld ix,0                     ; IX walks $0000-$0007, IY the saved copy
        ld iy,SAVE
        ld b,40
by:     ld a,(ix+0)
        ld e,'='
        cp (iy+0)
        jr z,by2
        ld e,'?'
        ld a,b                      ; bytes 3..7 (B = 5..1): compare with OUR byte
        cp 6
        jr nc,by2
        push ix
        pop hl
        ld de,clob-3
        add hl,de
        ld a,(ix+0)
        cp (hl)
        ld e,'?'
        jr nz,by2
        ld e,'x'
by2:    push bc
        call pch
        pop bc
        inc ix
        inc iy
        djnz by
        ld de,s_drv
        call prt
        ld c,19h
        call 0005h
        call phex
        ld hl,0080h
        call fill32
        ld hl,DMA2
        call fill32
        ld de,fcb
        ld c,11h
        call 0005h
        ld (sfa),a
        ld e,' '
        call pch
        ld hl,0080h
        call chg32
        ld e,'A'
        call nz,pch
        ld hl,DMA2
        call chg32
        ld e,'B'
        call nz,pch
        ld e,' '
        call pch
        ld a,(sfa)
        call phex
        ld de,s_nl
        jp prt

; ---- D ----
mdrv:   ld e,1
        ld c,0Eh
        call 0005h
        ld de,s_d
        jp prt

; ---- K / T ----
mkey:   ld hl,TREC
        ld (hl),0
        ld hl,(0F325h)
        ld (ksave),hl
        ld hl,ctrap
        ld a,(mode)
        cp 'J'
        jr nz,mk0
        ld (kvec),hl
        ld hl,kvec
mk0:    ld (0F325h),hl
        ld de,s_k
        call prt
        ld c,1
        call 0005h
        push af
        ld hl,(ksave)
        ld (0F325h),hl
        ld de,s_r
        call prt
        pop af
        call phex
        ld de,s_nl
        jp prt

ctrap:  ld (TREC+4),sp
        push af
        ld a,i                      ; P/V = IFF2
        ld a,0
        jp po,ct1
        inc a
ct1:    ld (TREC+7),a
        in a,(0A8h)
        ld (TREC+6),a
        ld a,'T'
        ld (TREC),a
        ld a,'R'
        ld (TREC+1),a
        ld a,'A'
        ld (TREC+2),a
        ld a,'P'
        ld (TREC+3),a
        pop af
        ld hl,(ksave)
        ld (0F325h),hl
        ld a,(mode)
        cp 'J'
        jr nz,ct2
        ld e,(hl)                   ; J: the original word is a pointer too
        inc hl
        ld d,(hl)
        ex de,hl
ct2:    jp (hl)

mtrp:   call ttrp
        ld a,(EREC)
        cp 'D'
        jr nz,enone
        ld a,(EREC+3)
        cp 'R'
        jr nz,enone
        ld de,s_eaf
        call prt
        ld hl,EREC+4
        ld b,5                      ; AF BC DE HL SP
ew:     push bc
        push hl
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,h
        push hl                     ; the BDOS call inside phex clobbers HL
        call phex
        pop hl
        ld a,l
        call phex
        ld e,' '
        call pch
        pop hl
        inc hl
        inc hl
        pop bc
        djnz ew
        ld de,s_ta8
        call prt
        ld a,(EREC+14)
        call phex
        ld de,s_tei
        call prt
        ld a,(EREC+15)
        add a,'0'
        ld e,a
        call pch
        ld de,s_pc
        call prt
        ld a,(EREC+16)
        ld e,a
        call pch
        ld de,s_hc
        call prt
        ld a,(EREC+17)
        ld e,a
        call pch
        ld de,s_nl
        jp prt
enone:  ld de,s_eno
        jp prt

; ---- G / E ----
merr:   ld hl,EREC
        ld (hl),0
        ld hl,(0F323h)
        ld (esave),hl
        ld hl,etrap
        ld a,(mode)
        cp 'E'
        jr z,me0
        ld (evec),hl
        ld hl,evec
me0:    ld (0F323h),hl
        ld hl,(esave)               ; the class letters (before anything changes)
        call klass
        ld (EREC+16),a
        ld hl,(esave)
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        call klass
        ld (EREC+17),a
        ld de,s_g
        call prt
        ld c,1
        call 0005h
        ld de,DMA2
        ld c,1Ah
        call 0005h
        ld a,(mode)
        cp 'G'
        ld a,0
        jr nz,mv0
        ld a,(hval)
mv0:    ld de,0                     ; sector 0
        cp 1
        jr nz,mv1
        ld de,1440
mv1:    cp 4
        jr nz,mv1a
        ld de,bfcb                  ; 4: open BAD.TXT and read along its chain
        ld c,0Fh
        call 0005h
        or a
        jr nz,mv2
        ld b,40
mv4:    push bc
        ld de,bfcb
        ld c,14h
        call 0005h
        pop bc
        or a
        jr nz,mv4e
        djnz mv4
mv4e:   push af
        ld a,40
        sub b
        ld (nrec),a
        ld de,s_n
        call prt
        ld a,(nrec)
        call phex
        pop af
        jr mv2
mv1a:   cp 3
        jr nz,mv1b
        ld de,sfcb                  ; 3: a directory search makes the BDOS log in the disk
        ld c,11h
        call 0005h
        jr mv2
mv1b:   push af
        ld hl,0100h                 ; H = 1 sector, L = drive A
        ld c,2Fh
        call 0005h
        pop bc
        ld c,a
        ld a,b
        cp 2
        ld a,c
        jr nz,mv2
        ld de,0                     ; 2: write sector 0 back (fails on the protected copy)
        ld hl,0100h
        ld c,30h
        call 0005h
mv2:
        push af
        ld hl,(esave)
        ld (0F323h),hl
        ld de,s_r
        call prt
        pop af
        call phex
        ld de,s_nl
        jp prt

etrap:  ld (EREC+12),sp
        ld (EREC+10),hl
        ld (EREC+8),de
        ld (EREC+6),bc
        push af
        pop hl
        ld (EREC+4),hl
        ld a,i
        ld a,0
        jp po,et1
        inc a
et1:    ld (EREC+15),a
        in a,(0A8h)
        ld (EREC+14),a
        ld hl,s_derr
        ld de,EREC
        ld bc,4
        ldir
        ld hl,(esave)
        ld (0F323h),hl
        ld a,(mode)
        cp 'E'
        jr z,et2
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
et2:    ld (ejp+1),hl
        ld a,(mode)
        cp 'H'
        jr nz,et3
        ld hl,retop                 ; H: the jump goes to a RET -- back to whoever entered us
        ld (ejp+1),hl
et3:    ld bc,(EREC+6)
        ld a,(mode)
        cp 'H'
        jr nz,et4
        ld a,(hflag)
        or a
        jr z,et4
        ld a,(hval)
        ld c,a
et4:    ld de,(EREC+8)
        ld hl,(EREC+4)
        push hl
        pop af
        ld hl,(EREC+10)
ejp:    jp 0
retop:  ret

klass:  ld a,h                     ; HL -> A = 'K' / 'C' / 'T'
        cp 0C0h
        ld a,'T'
        ret c
        push de
        ld de,(0006h)
        or a
        sbc hl,de
        pop de
        ld a,'C'
        ret c
        ld a,'K'
        ret

ttrp:   ld a,(TREC)
        cp 'T'
        jr nz,tnone
        ld a,(TREC+3)
        cp 'P'
        jr nz,tnone
        ld de,s_tsp
        call prt
        ld a,(TREC+5)
        call phex
        ld a,(TREC+4)
        call phex
        ld de,s_ta8
        call prt
        ld a,(TREC+6)
        call phex
        ld de,s_tei
        call prt
        ld a,(TREC+7)
        add a,'0'
        ld e,a
        call pch
        ld de,s_nl
        jp prt
tnone:  ld de,s_tno
        jp prt

; ---- Z ----
mzap:   ld de,s_z
        call prt
        ld hl,0800h
        ld (hl),0A5h
        ld de,0801h
        ld bc,0C400h-0801h
        ldir
        ret

; ---- helpers ----
fill32: ld b,32
f32:    ld (hl),0EEh
        inc hl
        djnz f32
        ret
chg32:  ld b,32                     ; NZ if any of 32 bytes at HL is not EEh
c32:    ld a,(hl)
        cp 0EEh
        ret nz
        inc hl
        djnz c32
        ret                         ; Z
pch:    ld c,2
        jp 0005h
prt:    ld c,9
        jp 0005h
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
nib1:   ld e,a
        jp pch

mode:   db 0
sfa:    db 0
ksave:  dw 0
esave:  dw 0
hflag:  db 0
hval:   db 0
evec:   dw 0
kvec:   dw 0
clob:   db 5Ah, 0A5h, 0C9h, 5Ah, 0A5h
fcb:    db 0, "???????????"
        ds 25
s_warm: db "WARM"
s_set:  db "S.", 13, 10, "$"
s_drv:  db " D=$"
s_d:    db "D.", 13, 10, "$"
s_k:    db "K?$"
s_r:    db 13, 10, "R=$"
s_tsp:  db "T SP=$"
s_ta8:  db " A8=$"
s_tei:  db " EI=$"
s_tno:  db "T none", 13, 10, "$"
s_eno:  db "E none", 13, 10, "$"
s_eaf:  db "E AF BC DE HL SP: $"
s_n:    db "N=$"
nrec:   db 0
bfcb:   db 1, "BAD     TXT"
        ds 24
sfcb:   db 1, "???????????"
        ds 24
s_g:    db "G?$"
s_pc:   db " P=$"
s_hc:   db " H=$"
s_derr: db "DERR"
s_z:    db "Z.", 13, 10, "$"
s_nl:   db 13, 10, "$"
s_what: db "?", 13, 10, "$"
