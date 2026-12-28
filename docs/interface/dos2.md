<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how MSXDOS2.SYS is started and what it can use

What the MSX-DOS 2 kernel hands to MSXDOS2.SYS, and what a program finds. For people who write a system file for MSX-DOS 2 (A, B and D) or programs (C).
How ours is built: [dos2-build.md](../dos2-build.md).

The tags: `[P]` is published by ASCII: System 2.00
(the MSX-DOS 2 System Specification, 1986), Function and Program Interface (2.20). `[M]` is measured black-box:
**in** = [dos2in_20261226.out](../../evidence/dos2in_20261226.out), **pub** =
[dos2pub_20261226.out](../../evidence/dos2pub_20261226.out), **shell** =
[dos2shell_20261226.out](../../evidence/dos2shell_20261226.out) (a program of ours in COMMAND2.COM's place), **hand** =
[dos2hand_20261226.out](../../evidence/dos2hand_20261226.out), **call** =
[dos2call_20261226.out](../../evidence/dos2call_20261226.out), **low** = [dos2low_20261227.out](../../evidence/dos2low_20261227.out), **flag** = [dos2flag_20261227.out](../../evidence/dos2flag_20261227.out), **himem** =
[dos2himem_20261226.out](../../evidence/dos2himem_20261226.out). `[A]` is open. The kernels: 2.20 (cartridge in an NMS 8250,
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

A file of 5266 bytes is loaded whole. How large it may be is not measured `[A]`.

**From Disk BASIC**, `CALL SYSTEM` starts the file again: SP = `$C1FA`, and `$F340` is not 0 (F3h), as it is at a boot.
A command given to it, `CALL SYSTEM("DIR")`, is at `$0080` as a length byte and the text; without one, or with an empty
one, the length is 0 `[M himem]`.

**Where it places itself: below `($F349)`.** That cell is the lowest address the kernel uses in page 3, HIMEM as it was when
the kernel had taken its memory. A program that wants to stay in memory lowers it (and HIMEM), goes to BASIC and comes back
with `CALL SYSTEM`; the original then places itself below that program `[M low, on 2.30 and 2.31]`:

- the CP/M BIOS table's page is the high byte of `($F349)` − `$0A07`, so `($0001)` is that page + 03h; its bottom is two
  pages lower. `$E7BA` gives `$DD03`, `$E707` too, `$E706` gives `$DC03`;
- the lowest page for the table is `$C2`. With `($F349)` at `$CC00` or less it does not start, without
  a message or with a crash; from about `$C400` down the disk ROM itself says "Not enough memory" (seen once, no run kept);
- HIMEM alone is not looked at: with that lowered to as little as `$DF00` it stays where it was `[M himem]`, and
  `CALL SYSTEM` works after `CLEAR 200,&HD000` [M [clear](../../tests/recorded2/d2_clear.json)].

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
| 6Fh (version) | gives BC, the kernel's; DE = 0 `[M in]`: MSXDOS2.SYS puts its own version in DE. A program that calls `$F37D` itself gets the kernel's answer under the original too: it leaves that entry alone `[M flag]` |
| LOAD_FLAG `$0037` | cleared at every `$0005` call (D) `[M flag]` |
| a disk error | the kernel calls the routine behind `$F323`: A = the drive, C = the DOS 1 error code, **A' = the DOS 2 error code**, B = flags, DE = the sector; it returns C = 0 ignore, 1 retry, 2 abort `[P System 2.00, 2.3.2]`. IX, IY and the alternate registers must come back as they were `[M hand]`. `$F323` holds the address of a word that holds the routine's address, as on [DOS 1](rom-surface.md); aborting works `[M pub]` |
| a program's end | the kernel jumps to the routine behind `$F325`, A = the error, B = a second one, the stack as at the call `[P System 2.00, 2.3.3]` |
| 0Eh (select a drive) | the kernel gives E + 1 back; MSXDOS2.SYS gives E as it was, and keeps the drive at `$0004` when it exists `[M call]` |
| 1Ch-20h | no functions: A = 0 through `$0005`, error `$DC` at `$F37D` `[M call]` |
| AUX in the BIOS table | the kernel's jumps `$F371` (in) and `$F374` (out); without a serial driver they give 1Ah and do nothing `[M hand]`. How these were found: [spec-plan.md](../spec-plan.md), Rulings, 2026-12-27 |

Ctrl-C, CTRL+STOP, abort, retry and ignore, the disk-change question, `BASIC` and back all work through these entries:
every recorded session, 299 of 299, agrees with ours in the original's place ([dos2ses_20261227.out](../../evidence/dos2ses_20261227.out)).
The first 88: [dos2ours_20261226.out](../../evidence/dos2ours_20261226.out).
What it costs in time is in [dos2-build.md](../dos2-build.md).

## C. What a program finds

Under the original files, from AUTOEXEC.BAT as `D2IN one Two` `[M in]`:

| | 2.20 pair | 2.30 + 2.31 |
| --- | --- | --- |
| the `$0005` jump | `$D706` | `$D606` |
| the `$0000` jump | `$DE03` | `$DD03` |
| SP | `$D6FE` | `$D5FE` |
| AF, BC, DE, HL | `$0044`, `$00FF`, `$DDFF`, `$0000` | `$0044`, `$00FF`, `$DCFF`, `$0000` |

The same on the three kernels: **the size of a program's memory does not depend on the kernel.** All four pages are RAM,
segments 3, 2, 1, 0. The low bytes 06h and 03h are published. `$D606` is COMMAND2.COM's: its resident part, `$0500`
below MSXDOS2.SYS's own entry, `$DB06`; the BIOS table at `$DD00` is MSXDOS2.SYS's `[M shell]`.

**The program's own routines** `[M hand]`. The disk-error routine (64h) is called with A = the error, B = the drive (1 = A:),
C = the flags, DE = the sector (`$FFFF`: none) and may make the calls marked `*` in the Function Specification, with
strings in page 1 too. Its answer: 0 the system asks, 1 abort, 2 retry, 3 ignore; **any other value aborts**, without a
question. The abort routine (63h) is called with A = the code and B = the second one (after a disk error `$9D` and the
error itself; after 62h the program's code and 0), and with IX, IY and the alternate registers as they were at the call.
What it returns in A and B is the program's end code; `POP HL`, `RET` goes on behind the call that failed. Both routines
are gone when the program has ended.

**The BIOS table** `[M hand]` goes straight to the machine's own routines: no redirection, a tab is not turned into
spaces, Ctrl-C is a key like any other (03h). CONST gives 0 or FFh; CONOUT and PUNCH give the character back in A; READER
1Ah without a serial driver; LSTST 0 without a printer; the disk entries FFh. LIST waits for a printer. All registers but
AF and HL come back.

## D. Between MSXDOS2.SYS and COMMAND2.COM

**What the shell is given** `[M shell]` (SP and DE are in the probe's output, not in the kept file). The file is loaded at `$0100` from the root of the drive the system was started from,
and entered with SP = `$DCFE`, 0 on the stack, AF = `$0044`, BC = `$00FF`, DE = `$DCFF`, HL = 0; `($0006)` = `$DB06`,
`($0001)` = `$DD03`, DMA `$0080`, both FCBs zero, the environment empty, no handle open but the standard five.

| cell | |
| --- | --- |
| `$0080` | the first time a length and a command: `A:\AUTOEXEC.BAT A:` at a boot, whether that file exists or not; from BASIC the command of `CALL SYSTEM`, else `A:\REBOOT.BAT A:`. Every later time the length is 0 and the text still there |
| `$0037` | **FFh when the shell was loaded, 0 when it runs again as it is in memory** (below). It is LOAD_FLAG of the Program Interface, 3.5 `[P]`. COMMAND2.COM needs it: with 0 at the start there is no SHELL item after AUTOEXEC.BAT. **Every `$0005` call clears it**, whichever function; a program started at the prompt finds FFh `[M flag]`. So it says "just loaded, nothing called yet", and a program can tell that it was entered again |
| `($0001) - 3 + $33` | the address of MSXDOS2.SYS's version text, ended by a zero byte. VER prints it `[M pub]` |

**When the shell ends** `[M shell]`, by RET, `JP 0`, 00h or 62h:

| it ended with | |
| --- | --- |
| 0 | COMMAND2.COM is loaded again |
| 8Ch (.OKCMD), 8Eh (.BADCM) | nothing is printed or loaded: the copy in memory is entered again, its handles still open, `$0037` = 0. So COMMAND2.COM ends once it has run the command it was given |
| any other code | an empty line, `*** `, the code's text (66h), then loaded again: `*** Ctrl-C pressed`, `*** Ctrl-STOP pressed`, `*** Disk operation aborted` |

- COMMAND2.COM gives a program an entry of its own, below MSXDOS2.SYS's. The six bytes in front of it, `($0006)` − 6, are 00 16 00
  00 00 00 `[M flag]`; they are published as a version and a serial number for CP/M programs `[P Program 2.3]`.
- MSXDOS2.SYS does not look at the SHELL item, nor at the current drive: always `\COMMAND2.COM` on the start drive. Loading by
  the SHELL item ([environment.md](../command2/environment.md)) is done by COMMAND2.COM's own resident part.
- **Without the file**: an empty line, `Insert COMMAND2.COM disk in drive A:`, `Press any key to continue... `, a key, and
  again.
- **Keys typed before such a question do not answer it**: they are read (`08h`) for as long as `0Bh` says one is waiting. So a key hit too early does
  not abort a program [M [wkerr](../../tests/recorded2/d2_wkerr.json)].
- **A disk error** that no routine of the program takes: an empty line, `Not ready reading drive A:`, then
  `Abort or Retry (A/R)? `. A, R or I, in lower case too; I works though it is not named. Another key repeats only the
  question. A key from 20h up is shown. Ctrl-C and CTRL+STOP abort.
- The start prints `MSX-DOS version 2.30`, a copyright line and an empty line; nothing when `CALL SYSTEM` started it.
- With the system on drive B only, the kernel starts Disk BASIC.
