<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# What is still to be done

Releases 1.0, 1.0.1, 1.1 and 1.1.1 are out; this is what is left. Smaller things that are not measured yet are under **Open** on each page of the
documentation. Each line links to a file with the details ([how items are filed](docs/dev-workflow.md#todo-items)).

- [ ] [Test on real MSX computers](todo/open/D-HARDWARE.md) (D-HARDWARE) <!-- item:open/D-HARDWARE -->

# Done

## MSX-DOS 2

- [x] [Phase 1: how MSXDOS2.SYS is started and what it asks of the kernel](todo/done/D-DOS2SIZE.md) (D-DOS2SIZE) <!-- item:done/D-DOS2SIZE -->
- [x] [Phase 2: every command recorded under the original files](todo/done/D-DOS2REC.md) (D-DOS2REC) <!-- item:done/D-DOS2REC -->
- [x] [Phase 3: our MSXDOS2.SYS](todo/done/D-DOS2SYS.md) (D-DOS2SYS) <!-- item:done/D-DOS2SYS -->
- [x] [Phase 4: our COMMAND2.COM](todo/done/D-DOS2CMD.md) (D-DOS2CMD) <!-- item:done/D-DOS2CMD -->
- [x] [Phase 5: our XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK and UNDEL](todo/done/D-DOS2TOOLS.md) (D-DOS2TOOLS) <!-- item:done/D-DOS2TOOLS -->
- [x] [Phase 6: other people's programs under our files](todo/done/D-DOS2PROG.md) (D-DOS2PROG) <!-- item:done/D-DOS2PROG -->
- [x] [MSX-DOS 2 in the release: files and documentation](todo/done/D-DOS2REL.md) (D-DOS2REL) <!-- item:done/D-DOS2REL -->
- [x] [Help files for the HELP command of MSX-DOS 2](todo/done/D-HELPFILES.md) (D-HELPFILES) <!-- item:done/D-HELPFILES -->
- [x] [Three programs that behave differently under our MSX-DOS 2 files, explained](todo/done/D-DOS2ODD.md) (D-DOS2ODD) <!-- item:done/D-DOS2ODD -->
- [x] [MSX-DOS 2 on a hard disk with ASCII's own kernel](todo/done/D-DOS2HD.md) (D-DOS2HD) <!-- item:done/D-DOS2HD -->

## MSX-DOS 1

- [x] [`%0` in AUTOEXEC.BAT is empty, as Microsoft's](todo/done/D-AUTOEXEC0.md) (D-AUTOEXEC0) <!-- item:done/D-AUTOEXEC0 -->
- [x] [The registers a system call returns, as Microsoft's](todo/done/D-BDOSREGS.md) (D-BDOSREGS) <!-- item:done/D-BDOSREGS -->
- [x] [Follow COMMAND.COM 1.11 instead of 1.08](todo/done/D-CMD111.md) (D-CMD111) <!-- item:done/D-CMD111 -->
- [x] [Our files on every openMSX machine with a disk drive](todo/done/D-MSWEEP.md) (D-MSWEEP) <!-- item:done/D-MSWEEP -->
- [x] [Interrupts after CALSLT and CALLF, as Microsoft's](todo/done/D-CALSLTEI.md) (D-CALSLTEI) <!-- item:done/D-CALSLTEI -->
- [x] [MSX-DOS moves down when the disk ROM needs more memory](todo/done/D-M4RELOC.md) (D-M4RELOC) <!-- item:done/D-M4RELOC -->
- [x] [All recorded scripts in CI, on C-BIOS 0.35](todo/done/D-M3CBIOS.md) (D-M3CBIOS) <!-- item:done/D-M3CBIOS -->
- [x] [The review of the documentation before the first public release](todo/done/D-DOCREVIEW.md) (D-DOCREVIEW) <!-- item:done/D-DOCREVIEW -->

## Measurements before the code was written

- [x] [Keep the original's code out of every memory capture](todo/done/D-P0MASK.md) (D-P0MASK) <!-- item:done/D-P0MASK -->
- [x] [What the disk ROM's own `$F37D` answers without MSXDOS.SYS](todo/done/D-P0F37D.md) (D-P0F37D) <!-- item:done/D-P0F37D -->
- [x] [Do absolute disk reads and writes work with a buffer in page 0?](todo/done/D-P0ABSBUF.md) (D-P0ABSBUF) <!-- item:done/D-P0ABSBUF -->
- [x] [How Microsoft's MSXDOS.SYS handles sector buffers in page 0 on the NMS 8250](todo/done/D-ABSBRIDGE.md) (D-ABSBRIDGE) <!-- item:done/D-ABSBRIDGE -->
- [x] [The same on the CF-3300: not a data cell in page 3](todo/done/D-ABSCODE.md) (D-ABSCODE) <!-- item:done/D-ABSCODE -->
- [x] [Inventory of every cell and entry that programs, the ROM and the two files share](todo/done/D-P0SURFACE.md) (D-P0SURFACE) <!-- item:done/D-P0SURFACE -->
- [x] [Which programs use more than the published interface](todo/done/D-P0CORPUS.md) (D-P0CORPUS) <!-- item:done/D-P0CORPUS -->
- [x] [The reference transcripts of Microsoft's files](todo/done/D-P0BASELINE.md) (D-P0BASELINE) <!-- item:done/D-P0BASELINE -->
- [x] [Provenance check of zerobas's kernel specification](todo/done/D-KABIPROV.md) (D-KABIPROV) <!-- item:done/D-KABIPROV -->

## Tools

- [x] [Adapt the scripts copied from zerobas when each is first used](todo/done/D-TOOLADAPT.md) (D-TOOLADAPT) <!-- item:done/D-TOOLADAPT -->
