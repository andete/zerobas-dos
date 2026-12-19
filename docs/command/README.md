<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# COMMAND.COM — the commands

What each of COMMAND.COM's built-in commands does, one page each. The pages describe **MSX-DOS 1.03 with
COMMAND.COM 1.11** (Tim Paterson's fixed build) as measured on Microsoft's files; they were first measured on 1.08,
and since 2026-12-19 every recorded answer is 1.11's (D-CMD111). Where 1.11 differs from 1.08, the page says so. zerobas-dos's COMMAND.COM matches them; where it differs, the
page says so in a line starting "zerobas-dos:", and the [README](../../README.md#status) lists the known
differences. Its messages use Microsoft's wording, except the copyright line under the start-up banner, which is
our own.

The pages have been measured on emulated machines only; zerobas-dos has not yet run on a real MSX.

| page | what |
| --- | --- |
| [The command line](command-line.md) | the prompt, editing a line, changing drive, running programs |
| [Batch files](batch.md) | `.BAT` files, `%1`-`%9`, AUTOEXEC.BAT |
| [BASIC](BASIC.md) | going to Disk BASIC |
| [COPY](COPY.md) | copying and joining files |
| [DATE](DATE.md) | showing and setting the date |
| [DEL / ERASE](DEL.md) | deleting files |
| [DIR](DIR.md) | listing files |
| [FORMAT](FORMAT.md) | formatting a disk |
| [MODE](MODE.md) | the screen width |
| [PAUSE and REM](PAUSE_REM.md) | waiting for a key; comments |
| [REN / RENAME](REN.md) | renaming files |
| [TIME](TIME.md) | showing and setting the time |
| [TYPE](TYPE.md) | showing a file |
| [VERIFY](VERIFY.md) | the verify switch |
| [Messages](messages.md) | every message, when it appears and which keys it then takes |

## Reading the pages

Each page starts with what the command does and how to use it. A part headed **Implementation notes** follows for
people writing a DOS: how the reference does it, call by call. **Open** lists what has not been measured.

The tags after a statement say where it comes from:
- `[M]` measured on Microsoft's MSX-DOS 1.03, usually with a link to the run;
- `[P]` published in the MSX2 Technical Handbook (chapter 3);
- `[A]` not measured yet: an assumption, or an open question.

## The machines

The behaviour was measured on four machines in [openMSX](https://openmsx.org):
- the National CF-3300 (MSX1, date format YY-MM-DD, 29 columns at start);
- the Philips VG-8020 with the HBD-F1 drive (MSX1, date format MM-DD-YY, 36 columns or more at start);
- the Philips NMS 8250 (MSX2, MM-DD-YY, with a clock);
- the NMS 8255 (its two-drive sibling).

The early runs were compared step by step across the first three
([compare_20261203.out](../../evidence/compare_20261203.out)). Apart from timing, they differ only in:
- the date's form and DATE's input order (the date format);
- DIR's layout (the screen width);
- the date prompt at a cold start, and the dates on written files (the clock).

Each page says which of these applies.
