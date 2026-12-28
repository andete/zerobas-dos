<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos roadmap

The plan the project started from is [docs/spec-plan.md](docs/spec-plan.md); how to work is [docs/dev-workflow.md](docs/dev-workflow.md). One
file per item under `todo/`; the stub lines below are generated (`python3 tools/todo_items.py --index`).

## Phase 0 — measure before any code

*Phase 0 led into the code: M1-M4 are done (docs/build-design.md §5). The open items below stayed under this heading as they were filed; they are current work.*

- [x] **MASK THE REFERENCE'S CODE IN RAM BEFORE ANY CAPTURE (D-P0MASK, 2026-12-03).** -> [D-P0MASK](todo/done/D-P0MASK.md) <!-- item:done/D-P0MASK -->

- [x] **WHAT THE DISK ROM'S OWN $F37D ANSWERS WITH NO MSXDOS.SYS LOADED (D-P0F37D, decides contract B).** -> [D-P0F37D](todo/done/D-P0F37D.md) <!-- item:done/D-P0F37D -->
- [x] **UNDER MICROSOFT'S MSXDOS.SYS, DOES RDABS / WRABS WITH THE DMA IN PAGE 0 WORK ON THE VG-8020 + NMS 1200 AND...** -> [D-P0ABSBUF](todo/done/D-P0ABSBUF.md) <!-- item:done/D-P0ABSBUF -->
- [x] **WHAT DOES MICROSOFT'S MSXDOS.SYS BRIDGE FOR PAGE-0 SECTOR BUFFERS ON THE NMS 8250? (D-ABSBRIDGE, 2026-12-03).** -> [D-ABSBRIDGE](todo/done/D-ABSBRIDGE.md) <!-- item:done/D-ABSBRIDGE -->

- [x] **INVENTORY OF CONTRACTS A-D: EVERY CELL AND ENTRY, [P] OR [A] (D-P0SURFACE).** -> [D-P0SURFACE](todo/done/D-P0SURFACE.md) <!-- item:done/D-P0SURFACE -->

- [x] **WHICH CORPUS PROGRAMS USE MORE THAN $0005 AND PAGE 0 (D-P0CORPUS).** -> [D-P0CORPUS](todo/done/D-P0CORPUS.md) <!-- item:done/D-P0CORPUS -->

- [x] **THE SWAP MATRIX'S REFERENCE TRANSCRIPTS (D-P0BASELINE).** -> [D-P0BASELINE](todo/done/D-P0BASELINE.md) <!-- item:done/D-P0BASELINE -->
- [x] **SEVEN RECORDED SCRIPTS WAIT OUT OF CI FOR A NEWER ZEROBAS DISK ROM THAN C-BIOS 0.34'S (D-M3CBIOS).** -> [D-M3CBIOS](todo/done/D-M3CBIOS.md) <!-- item:done/D-M3CBIOS -->
- [x] **COMMAND.COM 1.11: HOW THE FIXED BUILD DIFFERS FROM THE 1.08 WE FOLLOW (D-CMD111).** -> [D-CMD111](todo/done/D-CMD111.md) <!-- item:done/D-CMD111 -->
- [x] **THE REGISTERS A BDOS CALL RETURNS, AND HL AT A PROGRAM'S ENTRY, AS MICROSOFT'S (D-BDOSREGS).** -> [D-BDOSREGS](todo/done/D-BDOSREGS.md) <!-- item:done/D-BDOSREGS -->
- [x] **MSX-DOS 2, PHASE 1: SIZE IT -- HOW MSXDOS2.SYS IS STARTED AND WHAT IT ASKS OF THE KERNEL (D-DOS2SIZE).** -> [D-DOS2SIZE](todo/done/D-DOS2SIZE.md) <!-- item:done/D-DOS2SIZE -->
- [x] **MSX-DOS 2, PHASE 2: RECORD EVERY COMMAND UNDER THE ORIGINAL FILES (D-DOS2REC).** -> [D-DOS2REC](todo/done/D-DOS2REC.md) <!-- item:done/D-DOS2REC -->
- [x] **MSX-DOS 2, PHASE 3: OUR MSXDOS2.SYS, UNDER THE ORIGINAL COMMAND2.COM (D-DOS2SYS).** -> [D-DOS2SYS](todo/done/D-DOS2SYS.md) <!-- item:done/D-DOS2SYS -->
- [x] **MSX-DOS 2, PHASE 4: OUR COMMAND2.COM (D-DOS2CMD).** -> [D-DOS2CMD](todo/done/D-DOS2CMD.md) <!-- item:done/D-DOS2CMD -->
- [x] **MSX-DOS 2, PHASE 6: OTHER PEOPLE'S PROGRAMS UNDER OUR MSXDOS2.SYS AND COMMAND2.COM (D-DOS2PROG).** -> [D-DOS2PROG](todo/done/D-DOS2PROG.md) <!-- item:done/D-DOS2PROG -->
- [x] **MSX-DOS 2 IN THE RELEASE BUILD: THE FILES AND THE DOCUMENTATION (D-DOS2REL).** -> [D-DOS2REL](todo/done/D-DOS2REL.md) <!-- item:done/D-DOS2REL -->
- [x] **MSX-DOS 2, PHASE 5: OUR XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK AND UNDEL (D-DOS2TOOLS).** -> [D-DOS2TOOLS](todo/done/D-DOS2TOOLS.md) <!-- item:done/D-DOS2TOOLS -->
- [x] **OUR PAGE-0 CALSLT / CALLF RETURN WITH INTERRUPTS OFF, MICROSOFT'S WITH THE ROUTINE'S OWN STATE (D-CALSLTEI).** -> [D-CALSLTEI](todo/done/D-CALSLTEI.md) <!-- item:done/D-CALSLTEI -->
- [x] **RUN OUR PAIR AGAINST MICROSOFT'S ON EVERY OPENMSX MACHINE WITH A DISK DRIVE (D-MSWEEP).** -> [D-MSWEEP](todo/done/D-MSWEEP.md) <!-- item:done/D-MSWEEP -->
- [x] **MSX-DOS MOVES DOWN WHEN THE DISK ROM'S RAM STARTS LOWER; OURS NOW MOVES TOO (D-M4RELOC).** -> [D-M4RELOC](todo/done/D-M4RELOC.md) <!-- item:done/D-M4RELOC -->

- [x] **PROVENANCE CHECK ON ZEROBAS'S KERNEL ABI SPEC BEFORE CONTRACT B RELIES ON IT (D-KABIPROV).** -> [D-KABIPROV](todo/done/D-KABIPROV.md) <!-- item:done/D-KABIPROV -->
- [x] **CF-3300: THE PAGE-0 WRABS BRIDGE IS NOT A PAGE-3 DATA CELL -- CODE AREAS NEXT, PENDING A RULING (D-ABSCODE,...** -> [D-ABSCODE](todo/done/D-ABSCODE.md) <!-- item:done/D-ABSCODE -->

- [ ] **ADAPT THE TOOLS COPIED FROM ZEROBAS AS EACH IS FIRST USED (D-TOOLADAPT).** -> [D-TOOLADAPT](todo/open/D-TOOLADAPT.md) <!-- item:open/D-TOOLADAPT -->
- [ ] **`%0` IN AUTOEXEC.BAT IS EMPTY UNDER MICROSOFT'S FILES, OURS GIVES THE NAME (D-AUTOEXEC0, 2026-12-28).** -> [D-AUTOEXEC0](todo/open/D-AUTOEXEC0.md) <!-- item:open/D-AUTOEXEC0 -->

## Release — the first public release (2026-12-16)

- [x] **THE DOCS REVIEW BEFORE THE FIRST PUBLIC RELEASE: SIX REVIEWERS' FINDINGS (D-DOCREVIEW).** -> [D-DOCREVIEW](todo/done/D-DOCREVIEW.md) <!-- item:done/D-DOCREVIEW -->
