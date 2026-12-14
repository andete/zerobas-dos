; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; absbridge -- D-ABSBRIDGE: where does Microsoft's MSX-DOS bridge a page-0 sector buffer?
;
; Runs under Microsoft's MSXDOS.SYS / COMMAND.COM (a .COM loader copies this to $C800 and jumps here). Absolute
; sector read + write-back of sector 1, buffer in page 3 ($C400) then page 0 ($2000), through ENTRY, after optionally
; putting OUR page-0 services (p0svc.inc) over Microsoft's at $001C, $0024, $0030, $0038. The variant comes from
; absbridge_v.inc, written by probes/dos/absbridge_probe.py:
;   VARIANT 1: $0005, Microsoft's page 0      VARIANT 2: $F37D, Microsoft's page 0
;   VARIANT 3: $F37D, our services             VARIANT 4: $0005, our services
; Header at $C700 ("ABBR", prog, done, variant at +6, ($0006) at +10); rows from $C710, 16 bytes each: buffer (word), RDABS A, F, WRABS A,
; F, status (0 both returned, 1 write skipped, 2 read hung, 3 write hung, 4 trap), -, first 4 bytes read, sum (word),
; trap entry (word).

        include "absbridge_v.inc"   ; VARIANT, ENTRY, INSTALL

SSW     equ 0300h
HDR     equ 0C700h
H_PS3   equ HDR+8
ROWS    equ HDR+16

        org 0C800h

start:  di
        ld sp,stack
        ld hl,HDR
        ld de,HDR+1
        ld bc,16+2*16-1
        ld (hl),0
        ldir
        ld hl,magic
        ld de,HDR
        ld bc,4
        ldir
        ld a,VARIANT
        ld (HDR+6),a
        ld hl,(0006h)           ; the TPA top this MSX-DOS gives (published, MSX2 TH ch.3 1.3)
        ld (HDR+10),hl
        in a,(0A8h)
        rlca
        rlca
        and 3
        ld (H_PS3),a
    if PRECALL                      ; variant 8: first what Microsoft's MSXDOS.SYS calls at its start (msxstart
        ld hl,0                     ; trace, 2026-12-03): $4030, then $50A9 with the registers it used. Page 1
        call 4030h                  ; still shows the disk ROM here, as at MSXDOS.SYS's entry.
        ld hl,0D606h
        ld de,0DC80h
        ld bc,0
        ld ix,0F195h
        ld iy,0C0ABh
        call 50A9h
        ld (HDR+12),a               ; what $50A9 returned in A
    endif
    if TRAPS                        ; stand-in variants: a DOS environment has RAM in pages 0-2 -- page 3's slot
        ld a,(H_PS3)                ; (after the disk ROM's DOS boot, page 1 still shows the disk ROM: transplant
        ld b,a                      ;  run, 2026-12-03)
        add a,a
        add a,a
        or b
        ld b,a
        add a,a
        add a,a
        add a,a
        add a,a
        or b                        ; ps * 55h
        ld c,a
        ld a,(H_PS3)
        ld e,a
        ld d,0
        ld hl,0FCC1h                ; EXPTBL: is that primary slot expanded?
        add hl,de
        bit 7,(hl)
        jr z,ramnx
        ld a,(0FFFFh)
        cpl
        rlca
        rlca
        and 3                       ; page 3's secondary slot
        ld b,a
        add a,a
        add a,a
        or b
        ld b,a
        add a,a
        add a,a
        add a,a
        add a,a
        or b
        ld (0FFFFh),a               ; every page: that secondary slot
ramnx:  ld a,c
        out (0A8h),a                ; every page: that primary slot
    endif
    if INSTALL
        ld hl,sswt
        ld de,SSW
        ld bc,sswe-sswt
        ldir
        ld a,0C3h
        ld (001Ch),a
        ld (0024h),a
        ld (0030h),a
        ld (0038h),a
        ld hl,cslt
        ld (001Dh),hl
        ld hl,enslt
        ld (0025h),hl
        ld hl,callf
        ld (0031h),hl
        ld hl,intfw
        ld (0039h),hl
    endif
    if TRAPS                        ; variant 5: every other page-0 entry records that it was reached
        ld hl,trents
trlp:   ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        cp 0FFh
        jr z,trx
        ld a,0CDh
        ld (de),a
        inc de
        ld a,trap & 0FFh
        ld (de),a
        inc de
        ld a,trap / 256
        ld (de),a
        jr trlp
trx:    ld a,0C3h
        ld (0005h),a
        ld hl,t5
        ld (0006h),hl
    endif
    if P3B                          ; variant 9: our own routine at $003B, the page-0 address the disk ROM's RAM code
        ld hl,p3bt                  ; calls to set a secondary slot register (bdosmap_split, ruling 2026-12-14),
        ld de,003Bh                 ; written from its measured effect: A = A8h with page 3 on the slot, D = the
        ld bc,p3be-p3bt             ; bits to set, E = their mask; returns L = the register before, A = the A8h
        ldir                        ; value restored
    endif
        ei
    if PAUSE                        ; variants 6 / 7: wait before the first sector call for the transplant harness
        ld a,1
        ld (HDR+7),a
pwait:  ld a,(HDR+7)
        cp 2
        jr nz,pwait
    endif
        xor a
        ld (rowi),a
rowlp:  ld a,(rowi)
        cp 2
        jp z,done
        ld hl,HDR+4
        inc (hl)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,ROWS
        add hl,de
        ld (recp),hl
        ld a,(rowi)
        add a,a
        ld e,a
        ld d,0
        ld hl,bufs
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (buf),de
        ld ix,(recp)
        ld (ix+0),e
        ld (ix+1),d
        ld hl,(buf)
        ld d,h
        ld e,l
        inc de
        ld bc,511
        ld (hl),55h
        ldir
        ld de,(buf)
        ld c,1Ah                ; SETDTA
        call ENTRY
        ld a,2
        ld (stat),a
        ld (row_sp),sp
        ld de,1
        ld hl,0100h             ; 1 sector, drive A
        ld c,2Fh                ; RDABS
        call ENTRY
        ld ix,(recp)
        ld (ix+2),a
        push af
        pop bc
        ld (ix+3),c
        ld hl,(buf)
        ld a,(hl)
        ld (ix+8),a
        inc hl
        ld a,(hl)
        ld (ix+9),a
        inc hl
        ld a,(hl)
        ld (ix+10),a
        inc hl
        ld a,(hl)
        ld (ix+11),a
        ld hl,(buf)
        ld bc,512
        ld de,0
sum:    ld a,(hl)
        add a,e
        ld e,a
        jr nc,sum1
        inc d
sum1:   inc hl
        dec bc
        ld a,b
        or c
        jr nz,sum
        ld (ix+12),e
        ld (ix+13),d
        ld a,(ix+2)
        or a
        jr nz,skipwr
        ld a,(ix+8)
        cp 0F9h
        jr nz,skipwr
        ld a,(ix+9)
        cp 0FFh
        jr nz,skipwr
        ld a,3
        ld (stat),a
        ld (row_sp),sp
        ld de,1
        ld hl,0100h
        ld c,30h                ; WRABS
        call ENTRY
        ld ix,(recp)
        ld (ix+4),a
        push af
        pop bc
        ld (ix+5),c
        ld (ix+6),0
        jr next
skipwr: ld ix,(recp)
        ld (ix+6),1
next:   ld hl,rowi
        inc (hl)
        jp rowlp

; our $0005 in variant 5: keep C, then trap
t5:     ld a,c
        ld (trapc),a
        ld hl,0005h+3
        push hl
; a page-0 entry was reached, or a service refused a request (p0svc.inc): (sp) = its entry + 3
trap:   pop hl
        dec hl
        dec hl
        dec hl
        ld ix,(recp)
        ld (ix+14),l
        ld (ix+15),h
        ld a,(trapc)
        ld (ix+7),a             ; C when the entry was $0005
        ld a,4
        ld (stat),a
        jr resume

; the harness sets PC here when a call has not returned for 10 s
hang_res:
        di
resume: ld sp,(row_sp)
        ld ix,(recp)
        ld a,(stat)
        ld (ix+6),a
        ei
        jr next

done:   ld a,1
        ld (HDR+5),a
fin:    jr fin

        include "p0svc.inc"

; ---- variant 9: copied to $003B; position-independent ----
p3bt:   push bc
        ld b,a
        in a,(0A8h)
        ld c,a                      ; the A8h value to restore
        ld a,b
        out (0A8h),a
        ld a,(0FFFFh)
        cpl
        ld l,a                      ; the secondary register before
        ld a,e
        cpl
        and l
        or d
        ld (0FFFFh),a
        ld a,c
        out (0A8h),a
        pop bc
        ret
p3be:

bufs:   dw 0C400h, 2000h
trents: dw 0000h, 0008h, 000Ch, 0010h, 0014h, 0018h, 0020h, 0028h, 002Ch, 0034h
    if P0X                          ; variant 10: also the two page-0 addresses the disk ROM's RAM code calls under
        dw 003Bh, 004Bh             ;  Microsoft's page 0 (bdosmap_split, ruling 2026-12-14)
    endif
        dw 0FFFFh
trapc:  db 0
magic:  db "ABBR"
rowi:   db 0
recp:   dw 0
buf:    dw 0
stat:   db 0
row_sp: dw 0
ints:   db 0
trapx:  dw 0
cf_af:  dw 0
cf_bc:  dw 0
cf_de:  dw 0
cf_hl:  dw 0
cf_slot: db 0
        ds 512                  ; nested inter-slot calls + the BIOS interrupt handler + the kernel: room (96 overflowed)
stack:

        end start
