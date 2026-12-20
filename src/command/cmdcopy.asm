; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COPY (docs/command/COPY.md). Included by shell.asm.
;   COPY src[/A|/B][+src...] [target][/A|/B]     a switch sets the mode of the file before it and of those after it
; The target decides the form: a fixed name, or any target after '+', gathers every source file into one (named by
; the pattern over the first source's name; "1 file copied"); otherwise a name with '?' -- or none, or a drive alone,
; both all '?' -- makes one target per source file, its '?' from the source's name (the names shown when the source
; has wildcards). Text mode (/A) reads a source up to its first Ctrl-Z and ends the target with one; binary (/B)
; copies every byte. With no switch: text when several files go into one, else binary. The calls follow Microsoft's
; (COPY.md, "How it runs"): every source read into the buffer first, then each target made, written, closed; a full
; buffer written out and the source and target opened again. COMMAND.COM 1.11 (D-CMD111): a file copied onto itself
; is refused ("File cannot be copied onto itself"); each target of a one-to-one copy, or one source into one target,
; keeps its own source's date and time when read and written binary; a target nothing was read for is made empty
; (0 bytes). All measured: COPY.md, cmd_copy, cmd_copy2, cmd_open_files, m2_copycalls, cmd111_20261219.out.

CP_A    equ 1                   ; a mode: text
CP_B    equ 2                   ; binary
CP_MAX  equ 8                   ; sources at most
CP_END  equ CBASE-1             ; the buffer: $0100 up to just below the shell, $C2FF unmoved (COPY.md, "How it runs"); it moves with it (D-M4RELOC)
CP_HDR  equ 45                  ; a target's header in it: its FCB (37 bytes), CP_DEND, CP_FLG, CP_DATE
CP_DEND equ 37                  ;   where its bytes end, once ended
CP_FLG  equ 39                  ;   bit 0 made, bit 1 ended
CP_DATE equ 40                  ;   its (last) source's date and time, as FOPEN gave them (4 bytes)

copy:   xor a                   ; ---- the parse: sources and target, each a pointer and a mode
        ld (cpn),a
        ld (cpmode),a
        ld (cpjoin),a
        ld hl,0
        ld (cptgt),hl
        ld hl,cpmode            ; a switch before any file: no file to give it to
        ld (cplast),hl
        ld hl,(tailpos)
cpp1:   ld a,(hl)
        cp 13
        jr z,cpp6
        cp '+'
        jr z,cpp2
        cp '/'
        jr z,cpp3
        call issep
        jr nz,cpp4
cpp1a:  inc hl
        jr cpp1
cpp2:   ld (cpjoin),a           ; the next name is one more source
        jr cpp1a
cpp3:   inc hl                  ; /A or /B: this file's mode and the following files'
        ld a,(hl)
        call upcase
        ld c,CP_A
        cp 'A'
        jr z,cpp3a
        ld c,CP_B
        cp 'B'
        jr nz,cpp1a             ; another letter: ignored
cpp3a:  ld a,c
        ld (cpmode),a
        ex de,hl
        ld hl,(cplast)
        ld (hl),a
        ex de,hl
        jr cpp1a
cpp4:   ex de,hl                ; a name: DE
        ld a,(cpn)
        or a
        jr z,cpp5               ; the first is a source
        ld a,(cpjoin)
        or a
        jr nz,cpp5              ; after '+': a source
        ld hl,(cptgt)
        ld a,h
        or l
        jr nz,cpp5a             ; a third name: ignored
        ld (cptgt),de
        ld hl,cptmode
        jr cpp5b
cpp5:   ld a,(cpn)
        cp CP_MAX
        jr nc,cpp5a
        inc a
        ld (cpn),a
        dec a
        ld l,a                  ; the entry: cpsrc + 3 x n
        add a,a
        add a,l
        ld l,a
        ld h,0
        ld bc,cpsrc
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
cpp5b:  ld a,(cpmode)
        ld (hl),a
        ld (cplast),hl
cpp5a:  xor a
        ld (cpjoin),a
        ex de,hl
        call wordend
        jr cpp1
cpp6:   ld a,(cpn)
        or a
        jp z,nofile
                                ; ---- every drive first, the sources' and the target's: one not there and
        ld b,a                  ; nothing is opened, "0 files copied" (cmd_drive)
        ld hl,cpsrc
cpv1:   push bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        inc hl
        push hl
        ex de,hl
        ld de,dirfcb
        call pfcb
        pop hl
        pop bc
        ld a,(dirfcb)
        inc a
        jp z,cpinv
        djnz cpv1
        ld hl,(cptgt)           ; no target: its mode is the last switch's
        ld a,h
        or l
        jr nz,cpt1
        ld a,(cpmode)
        ld (cptmode),a

cpt1:   ld de,cmdfcb            ; ---- the target's pattern
        call fcbclr
        ld hl,(cptgt)
        ld a,h
        or l
        jr z,cpt2
        ld de,cmdfcb
        call pfcb
        ld a,(cmdfcb)
        inc a
        jp z,cpinv
cpt2:   ld hl,cmdfcb+1          ; no name: all '?' (the source's)
        ld b,11
        call dqm
cpt3:   ld hl,cmdfcb+1
        call haswild
        ld c,a
        ld a,(cpn)
        dec a
        ld a,0
        jr nz,cpt4              ; '+': gathered into one, whatever the target (T1.TXT+T2.TXT *.CAT gives T1.CAT)
        ld a,c
cpt4:   ld (cpone),a            ; one source, '?' in the target: one to one

        ld hl,(cpsrc)           ; ---- the default mode: text when several files go into one
        ld de,dirfcb
        call pfcb
        ld hl,dirfcb+1
        call haswild            ; A: the first source has wildcards
        ld (cpwild),a
        ld c,a
        ld a,(cpn)
        dec a
        or c
        ld c,CP_B
        jr z,cpd1               ; one source, no wildcard
        ld a,(cpone)
        or a
        jr nz,cpd1              ; one to one
        ld c,CP_A
cpd1:   ld a,c
        ld (cpdef),a

        ld hl,0                 ; ---- the files: all read first, then the targets made and written (COPY.md, "How
        ld (cpcnt),hl           ; it runs")
        ld (cphdr),hl
        ld (cpfiles),hl
        ld hl,TPA
        ld (cpout),hl
        xor a
        ld (cpidx),a
        call cptmd              ; the date may be kept: one-to-one or one source, binary, not a device (the one
        ld c,0                  ; file is counted when the target is closed)
        cp CP_B
        jr z,cpk1
        inc c
cpk1:   ld a,(cpn)
        dec a
        or c
        ld (cpkeep),a           ; 0: may be kept
cpf1:   ld a,(cpidx)            ; source number cpidx
        ld l,a
        add a,a
        add a,l
        ld l,a
        ld h,0
        ld bc,cpsrc
        add hl,bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        or a
        jr nz,cpf2
        ld a,(cpdef)
cpf2:   ld (cpsmode),a
        cp CP_B
        jr z,cpf2a
        ld (cpkeep),a           ; text: not kept
cpf2a:  ex de,hl
        ld de,dirfcb
        call pfcb
        ld a,(dirfcb)
        inc a
        jp z,nofile             ; no such source: nothing made that was not already written
        ld hl,dirfcb
        call isdev
        jr nz,cpf2b
        ld (cpkeep),a           ; a device: not kept (A is not 0: a letter of its name)
cpf2b:  ld hl,dirfcb+1
        call haswild
        ld (cpswild),a
        ld c,F_SFIRST
        call dsearch
        inc a
        jp z,nofile
cpf3:   ld a,(dirfcb)           ; this match: the search's drive, the name found
        ld (srcfcb),a
        ld hl,dta+1
        ld de,srcfcb+1
        ld bc,11
        ldir
        call fcbz
        ld a,(cpone)            ; one to one, or one source with no wildcard, onto the same drive byte and name:
        or a                    ; "File cannot be copied onto itself", nothing opened, "0 files copied" (COMMAND.COM
        jr nz,cps0              ; 1.11, D-CMD111: 1A 11 09; 1.08 copied it, and cut a file longer than its buffer
        ld a,(cpn)              ; short). (A:T1.TXT onto T1.TXT, drive bytes 1 and 0, is copied: 1.11's not measured)
        dec a
        ld hl,cpwild
        or (hl)
        jr nz,cpf3a
cps0:   call cpname
        ld hl,srcfcb
        ld de,dstfcb
        ld b,12
cps1:   ld a,(de)
        cp (hl)
        jr nz,cpf3a
        inc hl
        inc de
        djnz cps1
        ld de,t_self
        call prs
        call crlf
        ld hl,0
        ld (cpcnt),hl
        jp cpcount
cpf3a:  ld hl,(cpfiles)
        inc hl
        ld (cpfiles),hl
        call cpfile
        ld a,(cpswild)          ; the next match: only for a name with wildcards
        or a
        jr z,cpf9
        ld c,F_SNEXT
        call dsearch
        inc a
        jr nz,cpf3
cpf9:   ld hl,cpidx
        inc (hl)
        ld a,(cpn)
        cp (hl)
        jp nz,cpf1
        ld a,(cpone)            ; gathered: its target ends, one file
        or a
        jr nz,cpf9b
        call cpend
        ld hl,1
        ld (cpcnt),hl
cpf9b:  call cpwrite            ; the targets
cpcount:
        ld hl,(cpcnt)           ; "N file(s) copied"
        call pfiles
        ld de,t_copied
        jp prs

cpinv:  ld hl,0                 ; a drive not there: the message, CR LF (1.11; 1.08: none), "0 files copied"
        ld (cpcnt),hl
        call baddrv
        call crlf
        jr cpcount

; cptmd: A = the target's mode
cptmd:  ld a,(cptmode)
        or a
        ret nz
        ld a,(cpdef)
        ret

; cpfile: the source in srcfcb (drive, name; the rest 0): one to one, a header of its own (the name shown when from
; wildcards); gathered, the one header, made for the first source
cpfile: ld a,(cpone)
        or a
        jr z,cpl1
        ld a,(cpwild)
        or a
        jr z,cpo1
        ld hl,srcfcb+1
        call pname
        call crlf
cpo1:   ld hl,(cpcnt)
        inc hl
        ld (cpcnt),hl
        call cphnew
        call cpread1
        jr cpend
cpl1:   ld hl,(cphdr)
        ld a,h
        or l
        call z,cphnew
        jp cpread1

; cphnew: a header at cpout for a target named by the pattern over srcfcb's name; the buffer written out first when
; the header and a byte do not fit
cphnew: ld hl,(cpout)
        ld de,CP_HDR+1
        add hl,de
        ld de,CP_END
        or a
        sbc hl,de
        call nc,cpwrite
        call cpname             ; dstfcb: the name
        ld hl,(cpout)
        ld (cphdr),hl
        ex de,hl
        ld hl,dstfcb
        ld bc,12
        ldir
        ld b,CP_HDR-12          ; the rest of the header 0: not made, not ended
        xor a
cph1:   ld (de),a
        inc de
        djnz cph1
        ld (cpout),de
        ret

; cpend: the current target has all its sources: a Ctrl-Z in text mode when anything was read for it; its end noted
cpend:  ld hl,(cphdr)
        ld a,h
        or l
        ret z
        call cptmd
        cp CP_A
        jr nz,cpe2
        ld hl,(cphdr)           ; anything: bytes after the header, or written before
        ld de,CP_HDR
        add hl,de
        ld de,(cpout)
        or a
        sbc hl,de
        jr nz,cpe1
        ld hl,(cphdr)
        ld de,CP_FLG
        add hl,de
        bit 0,(hl)
        jr z,cpe2
cpe1:   ld hl,(cpout)           ; room for the Ctrl-Z: else write out first
        ld de,CP_END
        or a
        sbc hl,de
        call nc,cpwrite
        ld hl,(cpout)
        ld (hl),1Ah
        inc hl
        ld (cpout),hl
cpe2:   ld hl,(cphdr)
        ld de,CP_DEND
        add hl,de
        ld de,(cpout)
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl                  ; CP_FLG: ended
        set 1,(hl)
        ld hl,0
        ld (cphdr),hl
        ret

; cpname: the target's name into dstfcb: the pattern's drive, its '?' from the source's name
cpname: ld a,(cmdfcb)
        ld (dstfcb),a
        ld hl,cmdfcb+1
        ld de,srcfcb+1
        ld bc,dstfcb+1
        ld a,11
cpo2:   push af
        ld a,(hl)
        cp '?'
        jr nz,cpo3
        ld a,(de)
cpo3:   ld (bc),a
        inc hl
        inc de
        inc bc
        pop af
        dec a
        jr nz,cpo2
        ret

; cpread1: open srcfcb and read it into the buffer in its mode (text: up to a Ctrl-Z); a full buffer is written out,
; the source opened again and read on
cpread1:
        ld de,srcfcb
        ld c,F_FOPEN
        call BDOS
        inc a
        ret z
        ld hl,srcfcb+20         ; its date and time into the target's header: each target keeps its own (1.11)
        ld de,(cphdr)
        ld a,CP_DATE
        add a,e
        ld e,a
        adc a,d
        sub e
        ld d,a
        ld bc,4
        ldir
        ld hl,srcfcb            ; records of one byte, from record 0
        call fcbrec
cpr1:   ld de,(cpout)           ; as much as fits
        ld hl,CP_END
        or a
        sbc hl,de
        jr nz,cpr2
        call cpwrite            ; full: written out, the source opened again at its record
        ld hl,srcfcb
        call cpreopen           ; (records of one byte again)
        ret z
        jr cpr1
cpr2:   push hl
        ld c,F_SETDTA
        call BDOS
        pop hl
        push hl
        ld de,srcfcb
        ld c,F_RDBLK
        call BDOS
        pop bc                  ; asked for; HL = read
        ld a,h
        or l
        ret z
        ld de,(cpout)
        push hl
        push bc
        ld a,(cpsmode)
        cp CP_A
        jr nz,cpr4
        ld b,h                  ; text: up to a Ctrl-Z
        ld c,l
        ld h,d
        ld l,e
        ld a,1Ah
        cpir
        jr nz,cpr4
        dec hl                  ; the Ctrl-Z: the end of this source
        ld (cpout),hl
        pop bc
        pop hl
        ret
cpr4:   pop bc
        pop hl
        push hl
        add hl,de
        ld (cpout),hl
        pop hl
        or a
        sbc hl,bc
        jr z,cpr1               ; all that was asked for: there may be more
        ret

; cpreopen: FOPEN the FCB at HL again, its random record kept, records of one byte; Z if it failed
cpreopen:
        push hl
        ld de,33
        add hl,de
        ld de,cprr
        ld bc,4
        ldir
        pop de
        push de
        ld c,F_FOPEN
        call BDOS
        pop hl
        inc a
        ret z
        push hl
        call fcbrec             ; its random record: from cprr, below
        pop hl
        ld de,33
        add hl,de
        ex de,hl
        ld hl,cprr
        ld bc,4
        ldir
        or 1                    ; NZ
        ret

; cpwrite: every header in the buffer, in order: made (FMAKE) or opened again (FOPEN), its bytes written, the date
; and time kept if they may be, closed. A target nothing was read for is made empty (1.11). A target not yet
; ended moves to the buffer's start, to go on
cpwrite:
        ld hl,TPA
cpw1:   ld de,(cpout)
        or a
        sbc hl,de
        add hl,de
        jp nc,cpw9              ; past the last
        ld (cpwh),hl
        ld de,(cphdr)           ; its end: cpout for the one still being read, else as noted
        or a
        sbc hl,de
        add hl,de
        ld de,(cpout)
        jr z,cpw2
        ld de,CP_DEND
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
cpw2:   ld (cpwe),de
        ld hl,(cpwh)            ; the length
        ld bc,CP_HDR
        add hl,bc
        ex de,hl
        or a
        sbc hl,de
        ld (cpwl),hl            ; (nothing to write: made all the same, a file of 0 bytes, as 1.11 -- 1.08 made none)
        ld hl,(cpwh)
        ld de,CP_FLG
        add hl,de
        bit 0,(hl)
        jr nz,cpw3
        set 0,(hl)
        ld de,(cpwh)
        ld c,F_FMAKE
        call BDOS
        inc a
        jr z,cpw8
        ld hl,(cpwh)
        call fcbrec
        jr cpw4
cpw3:   ld hl,(cpwh)            ; made before: opened again, at its record
        call cpreopen
        jr z,cpw8
cpw4:   ld hl,(cpwh)
        ld de,CP_HDR
        add hl,de
        ex de,hl
        ld c,F_SETDTA
        call BDOS
        ld hl,(cpwl)
        ld de,(cpwh)
        ld c,F_WRBLK            ; (0 records: the size set to 0)
        call BDOS
        ld a,(cpkeep)           ; the date kept? binary, not a device, and one file for this target: one to one
        or a                    ; (each its own, 1.11), or gathered from a single file
        jr nz,cpw5
        ld a,(cpone)
        or a
        jr nz,cpw4a
        ld hl,(cpfiles)
        dec hl
        ld a,h
        or l
        jr nz,cpw5
cpw4a:  ld hl,(cpwh)            ; its source's date and time, from its header
        ld bc,CP_DATE
        add hl,bc
        push hl
        ld hl,(cpwh)
        ld bc,20
        add hl,bc
        ex de,hl
        pop hl
        ld bc,4
        ldir
cpw5:   ld de,(cpwh)
        ld c,F_FCLOSE
        call BDOS
cpw8:   ld hl,(cpwe)            ; the next header
        jp cpw1
cpw9:   ld hl,(cphdr)           ; one not ended goes on: its header to the buffer's start
        ld a,h
        or l
        ld de,TPA
        jr z,cpw9a
        ld bc,CP_HDR
        ldir
        ld hl,TPA
        ld (cphdr),hl
cpw9a:  ld (cpout),de
        ret

; haswild: A not 0 ('?') if the 11 characters at HL hold a '?', else 0
haswild:
        ld b,11
hw1:    ld a,(hl)
        inc hl
        cp '?'
        ret z
        djnz hw1
        xor a
        ret

; fcbrec: the FCB at HL: records of one byte (+14 = 1, +15 = 0), random record 0 (+33-36); A = B = 0, D = 0
fcbrec: ld de,14
        add hl,de
        ld (hl),1
        inc hl
        ld (hl),0
        ld e,33-15
        add hl,de
        xor a
        ld b,4
fcr1:   ld (hl),a
        inc hl
        djnz fcr1
        ret

; isdev: Z if the FCB at HL names a device (CON, PRN, LST, AUX, NUL; the extension not looked at)
isdev:  inc hl                  ; five spaces after three characters
        push hl
        ld bc,3
        add hl,bc
        ld b,5
isd1:   ld a,(hl)
        cp ' '
        jr nz,isd9
        inc hl
        djnz isd1
        pop hl
        ld de,t_devs
isd2:   ld a,(de)
        or a
        jr z,isd8
        push hl
        push de
        ld b,3
isd3:   ld a,(de)
        cp (hl)
        jr nz,isd4
        inc hl
        inc de
        djnz isd3
isd4:   pop de
        pop hl
        ret z
        inc de
        inc de
        inc de
        jr isd2
isd8:   inc a                   ; NZ
        ret
isd9:   pop hl
        ret                     ; NZ

t_devs: db "CONPRNLSTAUXNUL", 0
t_copied: db " copied$"
t_self: db "File cannot be copied onto itself$"
