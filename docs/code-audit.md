<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Code against spec: the audit of 2026-12-15

Joost, 2026-12-15, after COPY's first version turned out to rest on guesses: does the code of MSXDOS.SYS and
COMMAND.COM do only what the spec pages say? Every observable behaviour or choice in
[src/msxdos/](../src/msxdos/) and [src/command/](../src/command/) was set beside the sentence that backs it and its tag
(`[M]` measured, `[P]` published, `[A]` assumed; [spec-plan.md](spec-plan.md)). About 60 rows of MSXDOS.SYS and 85 of
COMMAND.COM are backed by `[M]` or `[P]`. This page lists the rest -- the gaps -- by how each closes. A row leaves
this page when its fix is committed.

The rule from now on: a behaviour no page states is measured and written down before it is coded.

## A. The code differs from a measured fact: change the code

| # | code | ours | measured | |
| --- | --- | --- | --- | --- |
| A1 | [resident.asm:119](../src/msxdos/resident.asm:119) | CALSLT / CALLF return with interrupts off | CALSLT to the main ROM's CHSNS returns with them on | [program-environment.md:92](interface/program-environment.md:92) |
| A2 | [resident.asm:258](../src/msxdos/resident.asm:258) | function FFh (and anything from 31h): A = 0, HL = 0, no call | FFh calls `$F368`, `$50A9` (HL = `$D606`), `$F36B`; what the caller gets back `[A]` | [rom-surface.md:231](interface/rom-surface.md:231) |
| A3 | [msxdos.asm:48-81](../src/msxdos/msxdos.asm:48) | start: `$4030`, `$50A9`, the banner by STROUT, SETDTA, FOPEN / RDBLK through `$F368` | `$4030`, the banner by DIRIO `$5454` one character a call, `$50A9`, FOPEN, RDBLK by plain CALL, no SETDTA | [rom-surface.md:275-293](interface/rom-surface.md:275) |
| A4 | [resident.asm:226-248](../src/msxdos/resident.asm:226) | `$0038` straight to the BIOS; no hooks | page 0 calls the disk ROM's RAM code at `+$A0` every interrupt, `+$146` before inter-slot calls, `+$18D` on page-1 switches (only `$003B` / `$004B` ruled not owed) | [rom-surface.md:177-180](interface/rom-surface.md:177) |
| A5 | [resident.asm:473](../src/msxdos/resident.asm:473) | COMMAND.COM re-entered with IY = `$DC5B` | IY = `$DA40` | [shell.md:56](interface/shell.md:56) |
| A6 | [shell.asm:224-229](../src/command/shell.asm:224) | a program gets HL = 0, DE = `$0080`, SP; AF, BC, IX, IY left over | AF `$0044`, BC `$581A`, IX = drive A's DPB, IY `$DA40` | [program-environment.md:39](interface/program-environment.md:39) |
| A7 | [shell.asm](../src/command/shell.asm) | `$F23B` never touched | read and written every command (what is written `[A]`) | [shell.md:80](interface/shell.md:80) |
| A8 | [shell.asm:33](../src/command/shell.asm:33) | the prompt: CURDRV | SELDSK with E = FFh, then CURDRV (what it is for `[A]`) | [COPY.md:111](command/COPY.md:111) | **Done 2026-12-15** (and the count it answers checks a named drive: shell.md).
| A9 | [cmdcopy.asm:209](../src/command/cmdcopy.asm:209) | COPY searches with an FCB of its own | searches with `$005C`, parsed again for each `+` source (the DE differs only; no screen or disk difference) | [COPY.md:95](command/COPY.md:95) |
| A10 | [shell.asm](../src/command/shell.asm) | fixed addresses whatever `($0006)` is | Microsoft's COMMAND.COM reads `($0007)`; whether its cells move with it `[A]` | [shell.md:85](interface/shell.md:85) |

## B. A page is out of date against the code: change the page

| # | page | says | is |
| --- | --- | --- | --- |
| B1 | [shell.md:82](interface/shell.md:82) | the warm start re-enters the resident part | COMMAND.COM reloaded and entered at `$0100` (as [rom-surface.md:316](interface/rom-surface.md:316)) |
| B2 | [build-design.md:81](build-design.md:81), [rom-surface.md:408](interface/rom-surface.md:408) | 03h-05h, 07h, 08h through `$F37D` / not measured | their de-facto entries, measured ([rom-surface.md:224](interface/rom-surface.md:224)) |
| B3 | [build-design.md:45](build-design.md:45) | CODEEND `$DB28`, stack to `$DB44` | `$DB34`, stack measured to `$DB48` ([msxdos.inc:20](../src/inc/msxdos.inc:20)) |
| B4 | [build-design.md:184](build-design.md:184) | COMMAND.COM's variables `$D380`-`$D5FF` | `$D300`-`$D5FF` |
| B5 | [resident.asm:371](../src/msxdos/resident.asm:371) (a comment) | SNEXT uses the copy SFIRST left | the caller's FCB is copied (the code and [program-environment.md:111](interface/program-environment.md:111)) |
| B6 | [rom-surface.md:320](interface/rom-surface.md:320) / [build-design.md:147](build-design.md:147) | the warm boot's `$50A9` "directly" / "by the entry's RET" | one wording |
| B7 | [COPY.md](command/COPY.md) | (nothing) | a one-to-one wildcard copy defaults to binary -- in the code header only |

## C. A visible choice no measurement backs: measure, write down, then code

Grouped by the script that will measure them on Microsoft's files (recorded, as cmd_copy2 was).

**C1. The line, the prompt, programs** (a new cmd_line2):

- The template at the first prompt is linebuf as RAM left it: never cleared, and a program's stack reaches it ([shell.asm:47](../src/command/shell.asm:47)).
- The date typed at the cold start becomes the first template ([cmddate.asm:46](../src/command/cmddate.asm:46)).
- BUFIN's maximum, 127 ([shell.asm:48](../src/command/shell.asm:48)), and a LF after BUFIN's CR ([shell.asm:52](../src/command/shell.asm:52)).
- A blank line leaves `$005C` / `$0080` as they were ([shell.asm:85](../src/command/shell.asm:85)).
- `C:` alone, `C:ARGS`, `DIR C:` with C not a drive: Bad command ([shell.asm:150](../src/command/shell.asm:150), [cmddir.asm:45](../src/command/cmddir.asm:45)); text after `X:`; a lower-case drive.
- `ARGS.TXT` runs ARGS.COM; `AR*` runs the first match ([shell.asm:179](../src/command/shell.asm:179)).
- A .COM longer than the TPA: loaded to CBASE, run cut short, no message ([shell.asm:201](../src/command/shell.asm:201)).

**C2. The parse** (a new cmd_parse2; [program-environment.md:167-189](interface/program-environment.md:167) lists them `[A]`):

- tab; `;` `=` `+` `.` ending a command name; a lower-case drive in an FCB; FCB +12..+35 and `$007C`.
- `1.2.3 X`; `A/BC`; `A*B.C`; `[` `]` and control characters; a later `"`; a tail past 127 characters.

**C3. DIR** (a new cmd_dir2):

- `/w` `/p` in lower case and unknown switches ([cmddir.asm:9](../src/command/cmddir.asm:9)).
- `/W` at 80 columns; the `/P` row count against CRTCNT ([cmddir.asm:164](../src/command/cmddir.asm:164)).
- Hour 0 as `12a` ([cmddate.asm:133](../src/command/cmddate.asm:133)).
- DIR following LINLEN, not the screen mode ([shell.md:86](interface/shell.md:86)).
- Date format 2 and `$F30E` ≥ 3 ([cmddate.asm:79](../src/command/cmddate.asm:79)).

**C4. TYPE, DEL, REN** (a new cmd_delren2):

- `TYPE C:X`, `DEL C:X`, `DEL` with no name.
- `DEL *` (a blank extension: asked or not).
- Lower-case `y` (on a disk where it may delete).
- `REN X` with no new name.
- `REN X B:Y`, `REN B:X Y` (`$006C`'s drive is ignored, [cmdfile.asm:116](../src/command/cmdfile.asm:116)).

**C5. COPY** (a new cmd_copy3):

- `COPY A+B` with no target (joined into A?).
- `A/B+B C` (does a switch carry to later sources?).
- Nine sources (ours keeps eight).
- A third plain name.
- `/a` `/b` in lower case.
- `COPY` alone.
- Invalid source or target drives.
- A wildcard to a fixed target matching one file (joined, text?).
- A one-to-one wildcard copy whose first file overflows the buffer (whose date is kept).
- A missing `+` source after a write-out.
- Full directory and full disk.
- The Ctrl-Z at an exactly full buffer; `/A` with an empty file.
- The date kept through FCB +20 / +22 before FCLOSE: write that into [program-environment.md](interface/program-environment.md) from [m2_copycalls](../scratchpad/m2_copycalls_20261215.out) and cmd_copy.

**C6. MSXDOS.SYS's assumptions** (mostly what the disk ROM needs, measured through the interface):

- `$F304` / `$F305` written as Microsoft's does ([resident.asm:319](../src/msxdos/resident.asm:319)).
- The FCB copy and BUFIN's copy at `$DA40` ([resident.asm:298](../src/msxdos/resident.asm:298)).
- A = 01h at the de-facto entries.
- The 37-byte copy-back for SFIRST / SNEXT / WRRND / WRZER.
- The RET entry for areas of 10 words or fewer ([resident.asm:475](../src/msxdos/resident.asm:475)).
- EI before entering COMMAND.COM.
- The load FCB's record size by `inc` after FOPEN, relying on +14 = 0 ([resident.asm:494](../src/msxdos/resident.asm:494)): no page states FOPEN's +14.
- RDBLK's result unchecked (a read error, a 0-byte or oversized COMMAND.COM).
- The reload key without echo.
- Drives above B.
- Disk-error codes 21h-FDh.
- The error line from C alone.
- The registers the handler keeps.
- Lower-case a/r/i.
- A typed-ahead key at the disk-error question (possibly against [rom-surface.md:127](interface/rom-surface.md:127)).
- Ctrl-C there.
- The Ctrl-C handler's release wait.
- `^C` printed with registers other than Microsoft's (DE `$D612`, HL `$D76D`).
- The batch question by CONOUT where Microsoft's uses STROUT ([rom-surface.md:80](interface/rom-surface.md:80) against [shell.md:59](interface/shell.md:59): to check).
- RDSLT / WRSLT / CALSLT / ENASLT on page 3.
- The early stack at `$DC00`.
- The halt and its text when the disk ROM's RAM reaches into ours ([msxdos.asm:83](../src/msxdos/msxdos.asm:83)).
- 1Ch-20h, 25h, 29h through `$F37D`.
- `$D61B`-`$D6D4` zeroed.

## D. Planned in M2's slices already

- AUTOEXEC.BAT at a cold start ([shell.md:95](interface/shell.md:95)); `.BAT` after `.COM` ([command-line.md:18](command/command-line.md:18)).
- The date typed at the cold-start prompt and "Invalid date" ([DATE.md:19](command/DATE.md:19)).
- The batch state `$D619` / `$D61B`-`$D6D4` ([batch.md](command/batch.md)).

All slice 4 ([build-design.md](build-design.md) 5.1): **done 2026-12-16** ([m2_slice4_judge_20261216.out](../scratchpad/m2_slice4_judge_20261216.out)).
