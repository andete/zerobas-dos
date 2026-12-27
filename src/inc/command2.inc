; Copyright (c) 2026 Joost Yervante Damad
; SPDX-License-Identifier: BSD-2-Clause
;
; COMMAND2.COM: addresses, the resident part's state, error codes (docs/command2-build.md). [P] published, [M] measured.

DOS     equ 0005h               ; [P]
TPA     equ 0100h
LOADFL  equ 0037h               ; LOAD_FLAG [P Program Interface, 3.5]: not 0 when a program was just loaded
FCB1    equ 005Ch
FCB2    equ 006Ch
TAIL    equ 0080h
CALSLT  equ 001Ch               ; [P] IY high the slot, IX the address
ENASLT  equ 0024h               ; [P]
RDSLT   equ 000Ch               ; [P]
EXPTBL  equ 0FCC1h              ; the main ROM's slot [P]
EXTBIO  equ 0FFCAh              ; [P]
LINL40  equ 0F3AEh              ; [P]
LINL32  equ 0F3AFh              ; [P]
INITXT  equ 006Ch               ; [P]
INIT32  equ 006Fh               ; [P]
DROMON  equ 0F368h              ; the disk ROM into page 1        [rom-surface.md]
DRBASIC equ 4022h               ; the disk ROM's Disk BASIC entry [rom-surface.md]

TR      equ TPA                 ; the transient part runs where the file is loaded
CBUF    equ 4000h               ; from here to (cend): what COPY, CONCAT, TYPE, FORMAT read into. At a page's start: a
                                ; transfer is split where a 16K page ends, and each split costs time
STKGAP  equ 0200h               ; between its copy and the resident part: the program's stack

RSIZE   equ 0400h               ; the resident part without the saved environment: code and state 512 bytes, BBUF, PARM, CMDL
PROGTOP equ 0159h               ; free above the largest program: its first stack [M, seen with a program of $D3A7 bytes; no run kept]

; the resident part's state, from IY (resident.asm: rstate = its start + 9)
S_VEC   equ 0                   ; what stood at ($0001) + 1 before us
S_BIOS  equ 2                   ; ($0001)
S_SUM   equ 4                   ; the transient part's checksum
S_CHK   equ 6                   ; its length, in 128 bytes
S_SLOT  equ 7                   ; the RAM's slot
S_SEG   equ 8                   ; the segments of page 0-2
S_PUT   equ 11                  ; PUT_P0
S_PPRG  equ 13                  ; processes to go back to: from a program,
S_PBASE equ 14                  ; from a typed line (a batch file's level),
S_PLINE equ 15                  ; from a line of a batch file,
S_PSTG  equ 16                  ; from one command of a pipe
S_CODE2 equ 17                  ; the last program's end: the second code,
S_CODE  equ 18                  ; the code
S_HIN   equ 19                  ; the pipe's file being read, being written: handles
S_HOUT  equ 20
S_NEXT  equ 21                  ; the next command of the line: its low address in CMDL
S_NST   equ 22                  ; how many there are
S_BAT   equ 23                  ; batch file: 0 none, 1 reading, 2 its last line runs, 3 to be opened (its path in BBUF)
S_BH    equ 24                  ; its handle, 0 when closed
S_BP    equ 25                  ; the next character in BBUF
S_BN    equ 26                  ; how many are left (a word)
S_ONCE  equ 28                  ; the shell ends after this command
S_RAN   equ 29                  ; a program ran since the last prompt
S_DRV   equ 31                  ; the drive we came from, a letter
S_PAGE  equ 32                  ; the resident part's first page
S_RUN   equ 33                  ; jp r_run
S_CSUM  equ 36                  ; jp r_csum
S_COPY  equ 39                  ; where the transient part's copy is
S_DIRTY equ 41                  ; it has been overwritten by a command of ours

E_OVDEST equ 81h
E_COPY  equ 82h
E_NOCAT equ 84h
E_NOHELP equ 86h
E_BADNO equ 87h
E_IOPT  equ 88h
E_NOPAR equ 89h
E_INP   equ 8Ah
E_IPARM equ 8Bh
E_OKCMD equ 8Ch
E_BUFUL equ 8Dh
E_BADCM equ 8Eh
E_INERR equ 9Bh
E_ABORT equ 9Dh
E_STOP  equ 9Fh
E_NRAMD equ 0BBh
E_ITIME equ 0BDh
E_IDATE equ 0BEh
E_EOF   equ 0C7h
E_FOPEN equ 0CAh
E_FILEX equ 0CBh
E_DIRX  equ 0CCh
E_IATTR equ 0CFh
E_NODIR equ 0D6h
E_NOFIL equ 0D7h
E_IPATH equ 0D9h
E_IDRV  equ 0DBh
E_NORAM equ 0DEh
E_WDISK equ 0F5h
E_WFILE equ 0F4h

dos     macro f
        ld c,f
        call DOS
        endm
