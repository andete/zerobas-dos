; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; bootin -- D-P0SURFACE, contract A: what a MSXDOS.SYS finds at its entry.
;
; Put on a COPY of the oracle disk in place of MSXDOS.SYS (probes/dos/bootin_probe.py), so the disk ROM and the
; disk's boot sector start it. Published (MSX2 Technical Handbook ch.3 1.3, "Procedure for invoking MSX-DOS", step 7):
; "MSXDOS.SYS is loaded from 100H, and the execution jumps to 100H". So this is assembled for $0100 and checks that
; it is entered there (a jump anywhere else lands in the NOP-free entry check below and is recorded as such).
;
; Records at $C700 (page 3, the probe's own): "BOOT", done (+5), then from +8: AF BC DE HL IX IY SP (words, as found),
; AF' BC' DE' HL' (+22), I (+30), IFF (+31: 1 on, 0 off), port A8h (+32), the secondary-slot register of page 3's
; primary slot (+33, or FFh when it is not expanded), entered at $0100 (+34: 1), the tail marker present (+35: 1),
; then three calls (+40, 8 bytes each: status 0 returned / 2 hung, A, F, -, HL, BC):
;   T2 CALL $F37D, C = 0Ch (version)
;   T3 CALL $0005, C = 0Ch (version)
;   T1 RDSLT ($000C) of our own byte $C7F0 in page 3's slot (expect A = 5Ah)
; run in the order ORDER1, ORDER2, ORDER3 (bootin_pad.inc; 2, 3, 1 by default). Page 0's $0005-$0007 -- the published
; BDOS entry and the TPA's top word -- are copied as found: at entry to +64, after test N to +64 + 4 * N. Nothing of
; ours writes page 0 below $0100.

REC     equ 0C700h

        org 0100h

        jp entry_a              ; entered at $0100 (published)
        ds 0300h-0103h          ; NOPs: a jump past $0100 slides to entry_b
entry_b:
        ld (r_sp),sp
        ld sp,stack
        push af
        ld a,2
        ld (kind),a
        pop af
        jr entry_c
entry_a:
        ld (r_sp),sp            ; everything as found, before anything changes it
        ld sp,stack
        push af
        ld a,1
        ld (kind),a
        pop af
entry_c:
        push af
        push bc
        push de
        push hl
        push ix
        push iy
        ex af,af'
        push af
        ex af,af'
        exx
        push bc
        push de
        push hl
        exx
        ld a,i
        push af                 ; I and P/V (IFF2)
        ; header
        ld hl,REC
        ld de,REC+1
        ld bc,80-1
        ld (hl),0
        ldir
        ld hl,magic
        ld de,REC
        ld bc,4
        ldir
        ld a,0FFh               ; tests not run yet
        ld (REC+40),a
        ld (REC+48),a
        ld (REC+56),a
        pop af                  ; I / IFF2: read twice (an interrupt during LD A,I reads P/V 0)
        ld (REC+30),a
        ld a,0
        jp po,iff1
        ld a,1
iff1:   ld b,a
        ld a,i
        jp po,iff2
        ld b,1
iff2:   ld a,b
        ld (REC+31),a
        pop hl
        ld (REC+26),hl          ; HL'
        pop hl
        ld (REC+24),hl          ; DE'
        pop hl
        ld (REC+22),hl          ; BC'  (+22 BC', +24 DE', +26 HL', +28 AF')
        pop hl
        ld (REC+28),hl          ; AF'
        pop hl
        ld (REC+18),hl          ; IY
        pop hl
        ld (REC+16),hl          ; IX
        pop hl
        ld (REC+14),hl          ; HL
        pop hl
        ld (REC+12),hl          ; DE
        pop hl
        ld (REC+10),hl          ; BC
        pop hl
        ld (REC+8),hl           ; AF
        ld hl,(r_sp)
        ld (REC+20),hl          ; SP
        in a,(0A8h)
        ld (REC+32),a
        rlca
        rlca
        and 3
        ld (ps3),a
        ld e,a
        ld d,0
        ld hl,0FCC1h            ; EXPTBL (MSX2 TH appendix 4)
        add hl,de
        ld a,0FFh
        bit 7,(hl)
        jr z,noexp
        ld a,(0FFFFh)
        cpl
noexp:  ld (REC+33),a
        ; entered at $0100 (1) or somewhere past it (2, via the NOP slide)
        ld a,(kind)
        ld (REC+34),a
        ; the whole file loaded? the tail marker is at the file's last bytes
        ld hl,tail
        ld de,tailmark
        ld b,4
tchk:   ld a,(de)
        cp (hl)
        jr nz,tbad
        inc hl
        inc de
        djnz tchk
        ld a,1
        ld (REC+35),a
tbad:
        ld de,REC+64
        call snap5
        call report             ; the harness saves the record here (a reset may follow a test)
        jp next_test

; the next test in ORDER1..3, or done
next_test:
        ld a,(seq_i)
        cp 3
        jp z,done
        ld e,a
        inc a
        ld (seq_i),a
        ld d,0
        ld hl,order
        add hl,de
        ld a,(hl)
        cp 1
        jp z,t1go
        cp 2
        jp z,t2go
        jp t3go

; page 0's $0005-$0007 to (DE)
snap5:  ld hl,0005h
        ld bc,3
        ldir
        ret

        ; T2: $F37D version
t2go:   ld a,2
        ld (stage),a
        ld ix,REC+48
        ld (ix+0),2
        ld (row_sp),sp
        ld c,0Ch
        call 0F37Dh
        ld ix,REC+48
        call store
        ld de,REC+72
        call snap5
        call report
        jp next_test
        ; T3: $0005 version
t3go:   ld a,3
        ld (stage),a
        ld ix,REC+56
        ld (ix+0),2
        ld (row_sp),sp
        ld c,0Ch
        call 0005h
        ld ix,REC+56
        call store
        ld de,REC+76
        call snap5
        call report
        jp next_test
        ; T1: RDSLT our own byte (last: on zerobas's ROM it resets the machine)
t1go:   ld a,5Ah
        ld (0C7F0h),a
        ld ix,REC+40
        ld (row_sp),sp
        ld a,(ps3)
        ld b,a
        ld a,(REC+33)
        cp 0FFh
        ld a,b
        jr z,t1ne
        ld a,(REC+33)
        rlca
        rlca
        and 3                   ; page 3's secondary slot
        rlca
        rlca
        or b
        or 80h
t1ne:   ld hl,0C7F0h
        ld (ix+0),2
        push af
        ld a,1
        ld (stage),a
        pop af
        call 000Ch
        ld ix,REC+40
        call store
        ld de,REC+68
        call snap5
        call report
        jp next_test
done:   ld a,1
        ld (REC+5),a
fin:    jr fin

report: ret                     ; a breakpoint here saves the record (probes/dos/bootin_probe.py)

store:  ld (ix+0),0
        ld (ix+1),a
        push af
        pop de
        ld (ix+2),e
        ld (ix+4),l
        ld (ix+5),h
        ld (ix+6),c
        ld (ix+7),b
        ret

; the harness sets PC here when a call has not returned for 10 s: go on with the test after the one that hung
hang_res:
        ld sp,stack
        call report
        jp next_test

magic:  db "BOOT"
tailmark: db "TAIL"
ps3:    db 0
stage:  db 0
seq_i:  db 0
order:  db ORDER1, ORDER2, ORDER3
kind:   db 0
r_sp:   dw 0
row_sp: dw 0
        ds 128
stack:
        include "bootin_pad.inc"    ; PAD: bytes of padding (6000 by default: larger than Microsoft's 2432)
        ds PAD
tail:   db "TAIL"

        end entry_a
