<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# COMMAND2.COM — the commands of MSX-DOS 2

What each command of MSX-DOS 2 does, as measured on ASCII's files: **MSXDOS2.SYS 2.30 with COMMAND2.COM 2.31**, on the
kernels 2.20 (Philips NMS 8250 with ASCII's cartridge), 2.30 (Panasonic FS-A1ST) and 2.31 (FS-A1GT). zerobas-dos's own
pair ([MSXDOS2.SYS](../dos2-build.md), [COMMAND2.COM](../command2-build.md)) and [separate programs](../tools2-build.md) do the same; where ours differs, the page says so. Released since 1.1. MSX-DOS 1's commands are in [docs/command](../command/README.md).

Each page first tells how to use the commands. A section "For implementers" at its end has the measurements, the details and what is still open.

Measured on emulated machines.

| page | what |
| --- | --- |
| [Files](files.md) | COPY, CONCAT, TYPE, DEL / ERA / ERASE, REN / RENAME, MOVE, ATTRIB; file specs |
| [Directories](directories.md) | DIR, CD / CHDIR, MD / MKDIR, RD / RMDIR, RNDIR, MVDIR, ATDIR |
| [Disk and system](system.md) | VOL, FORMAT, RAMDISK, ASSIGN, VERIFY, BUFFERS, VER, MODE, CLS, DATE, TIME, HELP |
| [Environment items](environment.md) | SET, PATH, ECHO and PROMPT, UPPER, REDIR, SHELL, TEMP and the rest |
| [Batch files, redirection, shells](batch.md) | `.BAT`, PAUSE, REM, ECHO, `>` `<` <code>&#124;</code>, COMMAND2, EXIT, BASIC |
| [The command line and errors](command-line.md) | editing, history, Ctrl-C and CTRL+STOP, disk errors |
| [The separate programs](utilities.md) | XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL, KMODE |

## Reading the pages

- `[M name]`: measured; the link is the recorded session, with every screen, the console output and the disk afterwards.
- `[P]`: ASCII's MSX-DOS 2.20 command manual says so. Where the files do something else, the page says that.
- `[A]`: assumed, not measured. **Open** lists what is not measured yet.

An error of a command is shown as an empty line and `*** ` with the text; an error about one file of several is shown as
`NAME -- text`, and the command goes on with the next.

## What differs between the kernels

The answers of the three kernels differ only in what this table shows. The order of the date shows in every session that prints one; for the rest see [M [system](../../tests/recorded2/d2_system.json), [datetime](../../tests/recorded2/d2_datetime.json), [format](../../tests/recorded2/d2_format.json), [shell](../../tests/recorded2/d2_shell.json)]:

| | 2.20 (NMS 8250) | 2.30, 2.31 (turbo R) |
| --- | --- | --- |
| the date format at the start | `mm-dd-yy` | `yy-mm-dd` |
| VERIFY at the start | `OFF` | `ON` |
| VER, first line | `MSX-DOS kernel version 2.20` | `... 2.30`, `... 2.31` |
| FORMAT's question (the disk ROM's text) | `1 - Single Side` / `2 - Double Side` | `1 - 1 side, double track` / `2 - 2 sides,double track` |

Whether the first two belong to the kernel or to the machine is not known.

## Programs on a disk without a volume id

A disk that MSX-DOS 1 formatted has no volume id. **The original COMMAND2.COM 2.31 starts no `.COM` file from such a disk**: `*** Wrong version of MSX-DOS`. The same
program starts from another drive, and batch files run. **Ours starts it**, on purpose (Joost, 2026-12-26). Measured on disks of which we took the id
away, on 2.20 and 2.30, not on one that MSX-DOS 1 really formatted
([dos2tools_prot](../../evidence/dos2tools_prot_20261226.out)). FIXDISK `/S` gives a disk its id ([utilities.md](utilities.md)).

## The recordings

[session2_probe.py](../../probes/dos/session2_probe.py) runs the scripts `probes/dos/runs/d2_*.txt` and keeps the answers in
`tests/recorded2/`. The 82 runs of phase 2 repeat exactly, and the older 2.20 pair of files gives other answers
([dos2rec_20261226.out](../../evidence/dos2rec_20261226.out), [dos2rec.sh](../../probes/dos/runs/dos2rec.sh)). The answers hold no
byte of ASCII's files: names, sizes and hashes only.
Which system calls the original makes for each command is in [dos2cmd_calls_20261226.out](../../evidence/dos2cmd_calls_20261226.out).

`d2_odd1` to `d2_odd6` and `d2_nest` were added for our own COMMAND2.COM: odd forms the first sessions left open. That made
109 runs ([command2-build.md](../command2-build.md)). 50 more scripts, 156 runs, are for the separate programs, damaged disks included
([tools2-build.md](../tools2-build.md)). Our files agree in all 299 runs recorded for 1.1 ([dos2ses](../../evidence/dos2ses_20261227.out)).
