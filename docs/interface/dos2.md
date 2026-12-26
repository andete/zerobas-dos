<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how MSXDOS2.SYS is started and what it can use

The first DOS 2 page: what phase 1 of [dos2-plan.md](../dos2-plan.md) measured. `[P]` is published by ASCII: System 2.00
(the MSX-DOS 2 System Specification, 1986), Function and Program Interface (2.20). `[M]` is measured black-box:
**in** = [dos2in_20261226.out](../../evidence/dos2in_20261226.out), **pub** =
[dos2pub_20261226.out](../../evidence/dos2pub_20261226.out). `[A]` is open. The kernels: 2.20 (cartridge in an NMS 8250,
128 KB), 2.30 (FS-A1ST), 2.31 (FS-A1GT).

## A. The start

The kernel calls the boot sector once at `$C01E` with carry clear, looks for MSXDOS2.SYS in the root of the boot drive and
then of every drive, reads it to `$0100` and jumps there `[P System 2.00, 2.2]`. At that moment `[M in]`:

| | on every kernel | differs |
| --- | --- | --- |
| registers | SP = `$C1F8`, interrupts on, AF = `$C344`, BC = `$0545` | the others |
| mapper segments, pages 0-3 | 3, 2, 1, 0 | |
| page 1 | | not RAM on the 2.20 machine (port A8h = F7h) |
| `$0000`-`$0002`, `$0005`-`$0007`, `$0080` | zero: writing the two jumps is MSXDOS2.SYS's work | |
| `$000C` `$0014` `$001C` `$0024` `$0030` `$0038` | filled in | |
| HOKVLD `$FB20` | `$01`: EXTBIO can be called | |
| HIMEM `$FC4A` | | `$E7F5` / `$E7BA` / `$E7B5` (2.20 / 2.30 / 2.31) |
| the mapper jump table (EXTBIO D = 4, E = 2) | `$F200` | |
| the mapper variable table (EXTBIO D = 4, E = 1) | | `$EF78` / `$EF66` / `$EF61` |
| segments: all, free, the system's | | 8, 2, 6 / 16, 6, 10 / 32, 22, 10 |

A file of 5266 bytes is loaded whole. How large it may be is not measured `[A]`; nor is a start from Disk BASIC by
`CALL SYSTEM`, with a command or without `[A]`.

## B. The kernel's entries

**The published entries are enough.** A stand-in MSXDOS2.SYS ([dos2pub.asm](../../probes/dos/dos2pub.asm), about 1 KB) that
passes every `$0005` call to `$F37D` runs the original COMMAND2.COM 2.31 on the three kernels: VER, MD, COPY, DIR, TYPE,
SET, a program, and 32 KB of file data across page 1 by handle and by FCB `[M pub]`. Microsoft's file is described as paging the
kernel in and calling it directly `[P System 2.00, 2.4]`, through entries whose addresses are not published; ours has no
need of them, and they are not measured.

What `$F37D` leaves to MSXDOS2.SYS:

| | |
| --- | --- |
| stack and parameters in page 1 | not allowed at `$F37D` `[P System 2.00, 2.3.1]`: strings, FCBs and file info blocks go through a buffer in page 3. File data into page 1 needs no buffer `[M pub]` |
| IX, IY, alternate registers | lost in the call; a program is promised them back: saved around it `[P]` |
| 63h (abort routine), 64h (disk-error routine) | not available there: 63h `[P Function, 3.79]`, 64h (error `$DC`, seen while writing the stand-in). MSXDOS2.SYS keeps both |
| 61h (join) | does not give the ended program's code: MSXDOS2.SYS remembers it `[P Function, 3.78]` |
| 6Fh (version) | gives BC, the kernel's; DE = 0 `[M in]`: MSXDOS2.SYS puts its own version in DE |
| a disk error | the kernel calls the routine behind `$F323`: A = the drive, C = the DOS 1 error code, **A' = the DOS 2 error code**, B = flags, DE = the sector; it returns C = 0 ignore, 1 retry, 2 abort `[P System 2.00, 2.3.2]`. `$F323` holds the address of a word that holds the routine's address, as on [DOS 1](rom-surface.md); aborting works `[M pub]` |
| a program's end | the kernel jumps to the routine behind `$F325`, A = the error, B = a second one, the stack as at the call `[P System 2.00, 2.3.3]` |

Open `[A]`: Ctrl-C and Ctrl-STOP; retry and ignore; the disk-change question; what is slower than the direct way; `BASIC`
and coming back from it.

## C. What a program finds

Under the original files, from AUTOEXEC.BAT as `D2IN one Two` `[M in]`:

| | 2.20 pair | 2.30 + 2.31 |
| --- | --- | --- |
| the `$0005` jump | `$D706` | `$D606` |
| the `$0000` jump | `$DE03` | `$DD03` |
| SP | `$D6FE` | `$D5FE` |
| AF, BC, DE, HL | `$0044`, `$00FF`, `$DDFF`, `$0000` | `$0044`, `$00FF`, `$DCFF`, `$0000` |

The same on the three kernels: **the size of a program's memory does not depend on the kernel.** All four pages are RAM,
segments 3, 2, 1, 0. The low bytes 06h and 03h are published.

## D. Between MSXDOS2.SYS and COMMAND2.COM

- After the 17 entries of the jump table at `($0001) - 3` comes a word at offset `$33`: the address of MSXDOS2.SYS's version
  text, ended by a zero byte. COMMAND2.COM's VER prints it; without the word that line is garbage `[M pub]`.
- "Not ready reading drive A:" and "Abort or Retry (A/R)?" do not appear with the stand-in, which leaves that answer out;
  "*** Disk operation aborted" does, so it is COMMAND2.COM's `[M pub]`.
- After a program that used the memory, COMMAND2.COM is loaded again from the file the SHELL item names
  ([environment.md](../command2/environment.md)); who does the loading is not measured `[A]`.
