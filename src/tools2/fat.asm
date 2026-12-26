; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; CHKDSK and UNDEL: a disk by its sectors -- its parameters, its FAT, its clusters (docs/tools2-build.md). The program sets
; aside PARS (32 bytes) and FATB (12 sectors).

FATMAX  equ 12                  ; sectors: more than a FAT of 12-bit cells can have, so no FAT is read in part

; the parameters of drive (drv), the kernel's buffers written and emptied; only a disk we can read: FAT12, 512 bytes
getpars: ld a,(drv)
        ld l,a
        ld de,PARS
        dos 31h
        or a
        jp nz,err
        call forget
        ld hl,(PARS+1)
        ld de,512
        or a
        sbc hl,de
        jr nz,gp9
        ld a,(PARS+12)
        dec a
        cp FATMAX
        jr nc,gp9
        ld hl,(PARS+9)          ; the last cluster, from the sectors: the block's own, +17, is one more [M]. 2 to 4086
        ld de,(PARS+15)         ; at most, each with a cell in the FAT
        or a
        sbc hl,de
        jr c,gp9
        ld a,(PARS+3)
gp1:    srl a
        jr c,gp2
        srl h
        rr l
        jr gp1
gp2:    inc hl
        ld (maxcl),hl
        ld de,2
        or a
        sbc hl,de
        jr c,gp9
        ld de,0FF6h-2
        sbc hl,de
        jr nc,gp9
        ld hl,(maxcl)
        call cellat
        ld a,(PARS+12)
        add a,a
        ld d,a                  ; the FAT's bytes
        ld e,0
        dec de
        ld bc,FATB+1
        or a
        sbc hl,bc
        inc hl
        inc hl                  ; the cell's last byte
        ex de,hl
        sbc hl,de
        ret nc
gp9:    ld a,E_NDOS
        jp err

forget: ld a,(drv)
        ld b,a
        ld d,0FFh
        dos 5Fh
        ret

; H sectors from DE on to BC, or from there to the disk
rdsec:  ld a,2Fh
        jr sec1
wrsec:  ld a,30h
sec1:   push ix
        push iy
        push af
        push hl
        push de
        ld d,b
        ld e,c
        dos 1Ah
        pop de
        pop hl
        ld a,(drv)
        dec a
        ld l,a
        pop af
        ld c,a
        call 5
        pop iy
        pop ix
        or a
        ret z
        jp err

; FAT number A (0 up) to BC: H, DE for rdsec
fatsec: ld hl,(PARS+4)
        ld de,(PARS+12)
        ld d,0
        inc a
fs1:    dec a
        jr z,fs2
        add hl,de
        jr fs1
fs2:    ex de,hl
        ld h,l
        ret
; all copies of the FAT from FATB
wrfats: xor a
wr1:    push af
        call fatsec
        ld bc,FATB
        call wrsec
        pop af
        inc a
        ld hl,PARS+6
        cp (hl)
        jr c,wr1
        ret

fatp:   dw FATB                 ; the FAT that is looked at: UNDEL has two
; where the cell of cluster HL stands: HL; carry: an odd one
cellat: ld d,h
        ld e,l
        srl h
        rr l
        push af
        add hl,de
        ld de,(fatp)
        add hl,de
        pop af
        ret
; HL = the cell of cluster HL. DE, BC kept
cell:   push de
        call cellat
        ld e,(hl)
        inc hl
        ld d,(hl)
        jr nc,ce1
        srl d
        rr e
        srl d
        rr e
        srl d
        rr e
        srl d
        rr e
ce1:    ld a,d
        and 15
        ld h,a
        ld l,e
        pop de
        ret
; the cell of cluster HL becomes DE; HL, DE, BC kept
setcell: push hl
        push de
        push bc
        ld b,d
        ld c,e
        call cellat
        jr c,sc1
        ld (hl),c
        inc hl
        ld a,(hl)
        and 0F0h
        or b
        ld (hl),a
        jr sc2
sc1:    ld a,c
        add a,a
        add a,a
        add a,a
        add a,a
        ld d,a
        ld a,(hl)
        and 15
        or d
        ld (hl),a
        inc hl
        ld a,b
        add a,a
        add a,a
        add a,a
        add a,a
        ld b,a
        ld a,c
        rrca
        rrca
        rrca
        rrca
        and 15
        or b
        ld (hl),a
sc2:    pop bc
        pop de
        pop hl
        ret
; carry: HL is a cluster of this disk. HL, DE, BC kept
valid:  ld a,h
        or a
        jr nz,va1
        ld a,l
        cp 2
        ccf
        ret nc
va1:    push hl
        push de
        ex de,hl
        ld hl,(maxcl)
        or a
        sbc hl,de
        ccf
        pop de
        pop hl
        ret
; Z: the cell HL ends a chain
isend:  ld a,h
        cp 0Fh
        ret nz
        ld a,l
        or 7
        inc a
        ret
; the first sector of cluster HL: DE
clsec:  dec hl
        dec hl
        ld a,(PARS+3)
cs1:    srl a
        jr c,cs2
        add hl,hl
        jr cs1
cs2:    ld de,(PARS+15)
        add hl,de
        ex de,hl
        ret
; bytes DE:HL as clusters: HL, FFFFh when they are too many
toclus: ld bc,511               ; up to whole sectors
        add hl,bc
        jr nc,tc1
        inc de
tc1:    ld l,h
        ld h,e
        ld e,d
        ld d,0
        srl e
        rr h
        rr l                    ; E:HL sectors
        ld a,(PARS+3)
        ld c,a
        dec a
        ld b,0
        push bc
        ld c,a
        add hl,bc
        jr nc,tc2
        inc e
tc2:    pop bc
tc3:    srl c
        jr c,tc4
        srl e
        rr h
        rr l
        jr tc3
tc4:    ld a,e
        or a
        ret z
        ld hl,0FFFFh
        ret
; HL clusters as bytes: DE:HL
tobytes: ld de,0
        ld a,(PARS+3)
tb1:    srl a
        jr c,tb2
        add hl,hl
        rl e
        jr tb1
tb2:    ld d,e
        ld e,h
        ld h,l
        ld l,0
        add hl,hl
        ex de,hl
        adc hl,hl
        ex de,hl
        ret
