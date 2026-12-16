; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
; CLAIM (D-M4RELOC, m4_claim.sh): a test cartridge whose INIT claims N bytes of RAM, as a cartridge with a work area
; of its own does: HIMEM ($FC4A, published) := $F380 - N, once (a 16 KB image may be mirrored and its INIT run twice:
; the second run sees HIMEM moved and returns -- zerobas measured that with its claimonce.asm). Scanned before the
; disk ROM, it makes the disk ROM lay out its RAM N bytes lower (zerobas D-DISKROMHOST 4(d)). N is the word at $4010,
; patched per run by m4_claim.sh. Our own code; only the published HIMEM cell.
HIMEM   equ 0FC4Ah
        org 4000h
        db "AB"
        dw init, 0, 0, 0
        ds 6, 0
claimn: dw 16                   ; $4010: N
init:   ld hl,(HIMEM)
        ld de,0F380h
        or a
        sbc hl,de
        ret nz
        ld hl,0F380h
        ld de,(claimn)
        sbc hl,de
        ld (HIMEM),hl
        ret
