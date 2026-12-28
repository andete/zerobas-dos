<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The MSX-DOS 1 commands

| to | use |
| --- | --- |
| see what is on a disk | [DIR](DIR.md) |
| show a text file | [TYPE](TYPE.md) |
| copy or join files | [COPY](COPY.md) |
| rename files | [REN, RENAME](REN.md) |
| delete files | [DEL, ERASE](DEL.md) |
| prepare a new disk | [FORMAT](FORMAT.md) |
| set the date or the time | [DATE](DATE.md), [TIME](TIME.md) |
| set the screen width | [MODE](MODE.md) |
| go to BASIC | [BASIC](BASIC.md) |
| check what is written to disk | [VERIFY](VERIFY.md) |
| wait for a key, or add a remark, in a batch file | [PAUSE, REM](PAUSE_REM.md) |

| about | page |
| --- | --- |
| the prompt, starting programs, changing drive, editing a line | [The command line](command-line.md) |
| running several commands by themselves | [Batch files](batch.md) |
| what a message means and what to do | [Messages](messages.md) |

The commands of MSX-DOS 2 are on [their own pages](../command2/README.md).

## For implementers

The pages describe **MSX-DOS 1.03 with COMMAND.COM 1.11** (Tim Paterson's fixed build), measured on Microsoft's files. They were first measured
on 1.08; since 2026-12-19 every recorded answer is 1.11's ([D-CMD111](../../todo/done/D-CMD111.md)), and where 1.11 differs from 1.08 the page
says so. zerobas-dos's COMMAND.COM does the same; where it differs, the page says so in a line starting "zerobas-dos:", and the
[README](../../README.md#known-limits) lists the known differences. Its messages use Microsoft's wording, except the copyright line under the
start-up banner, which is our own.

Each page first tells how to use the command. "For implementers" at its end has every case measured, how the reference does it, call by call,
and under **Open** what has not been measured.

The tags after a statement say where it comes from:
- `[M]` measured on Microsoft's MSX-DOS 1.03, usually with a link to the run;
- `[P]` published in the MSX2 Technical Handbook (chapter 3);
- `[A]` not measured: an assumption, or an open question.

### The machines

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
