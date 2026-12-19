; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; VERIFY, MODE, PAUSE, REM (VERIFY.md, MODE.md, PAUSE_REM.md; their calls in the references and
; m2_slice4_20261216.out). Included by shell.asm.

; VERIFY ON / VERIFY OFF: function 2Eh with E = 1 / 0; anything else "Invalid parameter", no call
verify: ld hl,(tailpos)
        call skipsp
        call upnext
        cp 'O'
        jr nz,badpar
        call upnext
        ld e,1
        cp 'N'
        jr z,vfy1
        dec e
        cp 'F'
        jr nz,badpar
        call upnext
        cp 'F'
        jr nz,badpar
vfy1:   ld a,(hl)
        call issep
        jr nz,badpar
        ld c,F_SETVF
        jp BDOS
upnext: ld a,(hl)               ; the character at HL, upper-cased; HL past it
        inc hl
        jp upcase

; MODE n, 1-40 (1-80 on MSX2, D-CMD111): up to 32 the width of SCREEN 1 (LINL32) and INIT32, above it SCREEN 0's (LINL40) and INITXT -- the
; screen cleared, no $0005 call (m2_slice4: the BIOS through page 0's CALSLT); else "Invalid parameter"
mode:   ld hl,(tailpos)
        call skipsp
        ld a,2
        call getnum
        jr c,badpar
        ld a,(hl)
        call issep
        jr nz,badpar
        ld a,c
        or a
        jr z,badpar
        cp 41                   ; 1-40; 41-80 on an MSX2 or later only, as COMMAND.COM 1.11 (D-CMD111: MODE 41 and
        jr c,mod0               ; 80 on the NMS 8250 / 8255, "Invalid parameter" on the MSX1 machines), told by the
        cp 81                   ; main ROM's MSX version byte at $002D (0: MSX1; MSX2 TH ch.2)
        jr nc,badpar
        ld a,(EXPTBL)
        ld hl,002Dh
        call RDSLT
        ei
        or a
        jr z,badpar
        ld a,c
mod0:   ld ix,INIT32
        cp 33
        jr c,mod1
        ld (LINL40),a
        ld ix,INITXT
        jr mod2
mod1:   ld (LINL32),a
mod2:   ld iy,(EXPTBL-1)        ; IYH: the main ROM's slot
        jp CALSLT

badpar: ld de,t_badpar
        jr prs

; PAUSE [text]: "Strike a key when ready " and a key (08h: not echoed, 1.11); a Ctrl-C there is MSXDOS.SYS's (batch.md)
pause:  ld de,t_strike
        call prs
        ld c,F_INNOE            ; (no echo, 1.11; 1.08: CONIN, echoed)
        jp BDOS

t_badpar: db "Invalid parameter$"

; ---- BASIC and FORMAT: handed to the disk ROM (BASIC.md, FORMAT.md; rom-surface.md route 2) --------------------------
; Both as Microsoft's: the disk ROM into page 1 by its RAM routine $F368, then its entry. The tail at $0080 and the
; FCBs at $005C / $006C are set as for any command (docmd); BASIC's file name reaches the ROM there -- the ROM reads
; nothing of ours but the stack (m2_basic_20261216.out: HL = $D06E at Microsoft's jump is not read).
; BASIC: a jump to $4022, no return (CALL SYSTEM reloads MSXDOS.SYS).
basic:  call DROMON
        jp DRBASIC

; FORMAT: a call of $4025 with HL = $0100 and BC = $C200 as Microsoft's (which of them the ROM reads is not measured:
; the TPA up to COPY's buffer); the ROM runs the whole dialogue and comes back to the prompt
format: ld a,1                  ; the ROM's dialogue printed: CR LF at the prompt (1.11)
        ld (outf),a
        call DROMON
        ld hl,TPA
        ld bc,0C200h
        jp DRFMT
