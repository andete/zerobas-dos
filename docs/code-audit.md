<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Code against spec: the audit of 2026-12-15

Joost, 2026-12-15, after COPY's first version turned out to rest on guesses: does the code of MSXDOS.SYS and
COMMAND.COM do only what the spec pages say? Every observable behaviour or choice in
[src/msxdos/](../src/msxdos/) and [src/command/](../src/command/) was set beside the sentence that backs it and its tag
(`[M]` measured, `[P]` published, `[A]` assumed; [spec-plan.md](spec-plan.md)). About 60 rows of MSXDOS.SYS and 85 of
COMMAND.COM are backed by `[M]` or `[P]`. This page lists the rest -- the gaps -- by how each closes. A row that has
been fixed stays, marked **Done** with its commit; the line numbers are those of 2026-12-16
(the docs review, D-DOCREVIEW A17). The C list is as filed on 2026-12-15: some of its points have been measured
since, in M2's slices; the command and interface pages' Open lists are the current account.

The rule from now on: a behaviour no page states is measured and written down before it is coded.

## A. The code differs from a measured fact: change the code

| # | code | ours | measured | |
| --- | --- | --- | --- | --- |
| A1 | [resident.asm:464](../src/msxdos/resident.asm:464) (`cslt`; the `di` after the call, :494) | CALSLT / CALLF return with interrupts off | CALSLT to the main ROM's CHSNS returns with them on | [program-environment.md:104](interface/program-environment.md:104) | **Done 2026-12-19** (D-CALSLTEI) |
| A2 | [resident.asm:28](../src/msxdos/resident.asm:28) (`d_none`) | function FFh (and anything from 31h): A = 0, HL = 0, no call | FFh calls `$F368`, `$50A9` (HL = `$D606`), `$F36B`; what the caller gets back `[A]` | [rom-surface.md:231](interface/rom-surface.md:231) | **Done 2026-12-16** (c91075a): measured under Microsoft's (A = B = 0, F = 44h, DE and HL kept: [program-environment.md:126](interface/program-environment.md:126)) and coded so |
| A3 | [msxdos.asm:23-125](../src/msxdos/msxdos.asm:23), [resident.asm:250-283](../src/msxdos/resident.asm:250) | start: `$4030`, `$50A9`, the banner by STROUT, FOPEN / RDBLK through the dispatcher, SETDTA around RDBLK | `$4030`, the banner by DIRIO `$5454` one character a call, `$50A9`, FOPEN, RDBLK by plain CALL, no SETDTA | [rom-surface.md:275-291](interface/rom-surface.md:275) |
| A4 | [resident.asm:601](../src/msxdos/resident.asm:601) (`intr`) | `$0038` straight to the BIOS; no hooks | page 0 calls the disk ROM's RAM code at `+$A0` every interrupt, `+$146` before inter-slot calls, `+$18D` on page-1 switches (only `$003B` / `$004B` ruled not owed) | [rom-surface.md:178](interface/rom-surface.md:178) |
| A5 | [resident.asm:243](../src/msxdos/resident.asm:243) | COMMAND.COM re-entered with IY = `$DC5B` (our FCB copy, the reload's FCB) | IY = `$DA40` (Microsoft's FCB copy) | [shell.md:58](interface/shell.md:58) |
| A6 | [shell.asm:236-242](../src/command/shell.asm:236) | a program gets HL = 0, DE = `$0080`, SP; AF, BC, IX, IY left over | AF `$0044`, BC `$581A`, IX = drive A's DPB, IY `$DA40` | [program-environment.md:51](interface/program-environment.md:51) | **Done 2026-12-20** (D-BDOSREGS; HL as 1.11's, `$5800`) |
| A7 | [shell.asm](../src/command/shell.asm) | `$F23B` never touched | read and written every command (what is written `[A]`) | [shell.md:82](interface/shell.md:82) |
| A8 | [shell.asm:22-35](../src/command/shell.asm:22) | the prompt: CURDRV | SELDSK with E = FFh, then CURDRV (what it is for `[A]`) | [COPY.md:111](command/COPY.md:111) | **Done 2026-12-15** (cb04f16; and the count it answers checks a named drive: shell.md) |
| A9 | [cmdcopy.asm:225-232](../src/command/cmdcopy.asm:225) | COPY searches with an FCB of its own | searches with `$005C`, parsed again for each `+` source (the DE differs only; no screen or disk difference) | [COPY.md:92-94](command/COPY.md:92) |

## B. A page is out of date against the code: change the page

| # | page | says | is |
| --- | --- | --- | --- |
| B1 | [shell.md:84](interface/shell.md:84) (`$F340`) | a warm start (CALL SYSTEM) re-enters the resident part | COMMAND.COM reloaded and entered at `$0100` (as [rom-surface.md:317](interface/rom-surface.md:317) and [msxdos.asm:110-112](../src/msxdos/msxdos.asm:110)) |
| B2 | [build-design.md:97](build-design.md:97), [rom-surface.md:410](interface/rom-surface.md:410) | 03h-05h, 07h, 08h through `$F37D` / not measured | their de-facto entries, measured ([rom-surface.md:224](interface/rom-surface.md:224)) | **Done 2026-12-16** (the docs review, D-DOCREVIEW A2 / A16) |
| B3 | [build-design.md:52](build-design.md:52) | CODEEND `$DB28`, stack to `$DB44` | `$DB34`, stack measured to `$DB48` ([msxdos.inc:30](../src/inc/msxdos.inc:30)) | **Done 2026-12-16** (69c3045) |
| B4 | [build-design.md](build-design.md) section 4 | COMMAND.COM's variables `$D380`-`$D5FF` | `$D300`-`$D5FF` | **Done**: section 4 now places the variables from CBASE (VARBASE), not at fixed addresses |
| B5 | [resident.asm:141](../src/msxdos/resident.asm:141) (a comment) | SNEXT uses the copy SFIRST left | the caller's FCB is copied (the code's `FCB` flag on the same line, and [program-environment.md:121](interface/program-environment.md:121)) | **Done**: the comment is corrected |
| B6 | [rom-surface.md:321](interface/rom-surface.md:321) / [build-design.md:163](build-design.md:163) | the warm boot's `$50A9` "directly" / "by the entry's RET" | one wording |
| B7 | [COPY.md](command/COPY.md) | (nothing) | a one-to-one wildcard copy defaults to binary -- in the code header only |

## C. A visible choice no measurement backs: measure, write down, then code

Grouped by the script that will measure them on Microsoft's files (recorded, as cmd_copy2 was).

**C1. The line, the prompt, programs** (a new cmd_line2):

- The template at the first prompt is linebuf as RAM left it: never cleared, and a program's stack reaches it ([shell.asm:49](../src/command/shell.asm:49)).
- The date typed at the cold start becomes the first template ([cmddate.asm:13](../src/command/cmddate.asm:13)).
- BUFIN's maximum, 127 ([shell.asm:50](../src/command/shell.asm:50)), and a LF after BUFIN's CR ([shell.asm:47](../src/command/shell.asm:47)).
- A blank line leaves `$005C` / `$0080` as they were ([shell.asm:66](../src/command/shell.asm:66)).
- `C:` alone, `C:ARGS`, `DIR C:` with C not a drive ([shell.asm:143](../src/command/shell.asm:143), [cmddir.asm:47](../src/command/cmddir.asm:47)): measured since, "Invalid drive specification" (cmd_drive, cb04f16); left: text after `X:`; a lower-case drive.
- `ARGS.TXT` runs ARGS.COM; `AR*` runs the first match ([shell.asm:180](../src/command/shell.asm:180)).
- A .COM longer than the TPA: loaded to CBASE, run cut short, no message ([shell.asm:230](../src/command/shell.asm:230)).

**C2. The parse** (a new cmd_parse2; [program-environment.md:167-189](interface/program-environment.md:167) lists them `[A]`):

- tab; `;` `=` `+` `.` ending a command name; a lower-case drive in an FCB; FCB +12..+35 and `$007C`.
- `1.2.3 X`; `A/BC`; `A*B.C`; `[` `]` and control characters; a later `"`; a tail past 127 characters.

**C3. DIR** (a new cmd_dir2):

- `/w` `/p` in lower case and unknown switches ([cmddir.asm:9](../src/command/cmddir.asm:9)).
- `/W` at 80 columns; the `/P` row count against CRTCNT ([cmddir.asm:192](../src/command/cmddir.asm:192)).
- Hour 0 as `12a` ([cmddate.asm:155](../src/command/cmddate.asm:155)).
- DIR following LINLEN, not the screen mode ([shell.md:87-88](interface/shell.md:87)).
- Date format 2 and `$F30E` ≥ 3 ([cmddate.asm:385](../src/command/cmddate.asm:385)).

**C4. TYPE, DEL, REN** (a new cmd_delren2):

- `TYPE C:X`, `DEL C:X`, `DEL` with no name.
- `DEL *` (a blank extension: asked or not).
- Lower-case `y` (on a disk where it may delete).
- `REN X` with no new name.
- `REN X B:Y`, `REN B:X Y` (`$006C`'s drive is ignored, [cmdfile.asm:119](../src/command/cmdfile.asm:119)).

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
- The date kept through FCB +20 / +22 before FCLOSE: write that into [program-environment.md](interface/program-environment.md) from [m2_copycalls](../evidence/m2_copycalls_20261215.out) and cmd_copy.

**C6. MSXDOS.SYS's assumptions** (mostly what the disk ROM needs, measured through the interface):

- `$F304` / `$F305` written as Microsoft's does (the code no longer writes them).
- The FCB copy and BUFIN's copy at `$DA40` (ours: at FCBBUF, [resident.asm:63](../src/msxdos/resident.asm:63)).
- A = 01h at the de-facto entries.
- The 37-byte copy-back for SFIRST / SNEXT / WRRND / WRZER.
- The RET entry for areas of 10 words or fewer (ours always jumps, [resident.asm:246](../src/msxdos/resident.asm:246)).
- EI before entering COMMAND.COM.
- The load FCB's record size by `inc` after FOPEN, relying on +14 = 0 ([resident.asm:266](../src/msxdos/resident.asm:266)): no page states FOPEN's +14.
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
- The batch question by CONOUT where Microsoft's uses STROUT ([rom-surface.md:80](interface/rom-surface.md:80) against [shell.md:61](interface/shell.md:61): to check).
- RDSLT / WRSLT / CALSLT / ENASLT on page 3.
- The early stack at `$DC00`.
- The halt and its text when the disk ROM's RAM reaches into ours: since D-M4RELOC ours moves down by whole pages, as Microsoft's, and stops with its own "not enough memory" text only past 25 pages ([msxdos.asm:130](../src/msxdos/msxdos.asm:130), `nomem`).
- 1Ch-20h, 25h, 29h through `$F37D` ([rom-surface.md:410](interface/rom-surface.md:410)).
- `$D61B`-`$D6D4` zeroed.

## D. Planned in M2's slices already

- AUTOEXEC.BAT at a cold start ([shell.md:97-98](interface/shell.md:97)); `.BAT` after `.COM` ([command-line.md:21](command/command-line.md:21): measured since, the first `.COM` or `.BAT` in the directory wins).
- The date typed at the cold-start prompt and "Invalid date" ([DATE.md:26](command/DATE.md:26)).
- The batch state `$D619` / `$D61B`-`$D6D4` ([batch.md](command/batch.md)).

All slice 4 ([build-design.md](build-design.md) 5.1): **done 2026-12-16** ([m2_slice4_judge_20261216.out](../evidence/m2_slice4_judge_20261216.out)).
