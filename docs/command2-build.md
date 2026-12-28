<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how our COMMAND2.COM is built

What it does is described command by command in [command2/](command2/README.md); the plan is [dos2-plan.md](dos2-plan.md); its
other half is [dos2-build.md](dos2-build.md). It follows ASCII's COMMAND2.COM 2.31 and runs on our MSXDOS2.SYS and on the
original one. Released since 1.1.

`make dos2` makes `build/COMMAND2.COM`: 12160 bytes (the original: 15708).

## In memory

| from the first shell | |
| --- | --- |
| `$0100` | the transient part: prompt, commands, batch files. Never written to. Every program is loaded over it |
| `$3100` | its variables, one line buffer, and up to `$4000` COPY's first record |
| `$4000` | the buffer of COPY, CONCAT, TYPE and FORMAT, up to `$D400` |
| `$A480` | a copy of the transient part |
| `$D400` | 512 bytes for the stack |
| `$D600` | the resident part, 1024 bytes: it loads a program, takes over at its end; the state of the batch file and the pipe |
| `$DA00` | the environment as it was before this shell, put back at EXIT |

A program finds `$D600` in `($0006)`, as with the original. Another shell inside this one goes right below `$D600`.

## Decisions

- **Back after a program.** The resident part takes a checksum of the copy and moves it to `$0100`. If the program has overwritten the
  copy, it looks whether `$0100` still holds us, which is so after a shell inside this one; only then is the file read
  again, by the SHELL item, else from the root of the drive we came from, else after asking for the disk.
- **Buffers on sector and page boundaries.** The kernel splits a transfer where a 16K page ends, and each split costs a turn of the
  disk. So the buffer begins at `$4000` and each file's data on a multiple of 512.
- **COPY reads as many files as fit before it writes**, 32 at most. The source is still open when the target is
  made: that is how a copy onto itself is noticed.
- **Published calls and addresses**, with one exception, the way into BASIC: the disk ROM's `$F368` and its entry `$4022`, which are measured ([rom-surface.md](interface/rom-surface.md)): the 40h-70h functions, EXTBIO for the mapper, and the BIOS for MODE. FORMAT and the
  rest go through the kernel. Which calls the original makes, and in what order, was looked at
  ([dos2cmd_calls](../evidence/dos2cmd_calls_20261226.out); allowed by the ruling of 2026-12-26, [spec-plan.md](spec-plan.md)); nothing they point at was.
- **Screen texts** a user has to recognise are the original's, but not all: HELP's list and the copyright line under VER are ours.

## How it compares

Repeat everything with [dos2cmd.sh](../probes/dos/runs/dos2cmd.sh).

| | |
| --- | --- |
| recorded sessions | 299 of 299 agree on the original MSXDOS2.SYS and 299 of 299 on ours, with the seven tools ours too ([dos2ses](../evidence/dos2ses_20261227.out); the first 109: [dos2cmd_rec](../evidence/dos2cmd_rec_20261226.out), [dos2cmd_both](../evidence/dos2cmd_both_20261226.out)) |
| allowed to differ there | the copyright lines, the file's own hash, a file's time by up to 16 s and on the screen by a minute, and one CONCAT name (below) |
| what a program finds | the same memory, page 0, stack, FCBs, environment and handles; IX, IY and the alternate registers hold something else ([dos2cmd_in](../evidence/dos2cmd_in_20261226.out)) |
| speed | 24 command lines: 72 to 74 s, the original 73 to 77 s. The largest loss is 0.3 s, for a DIR on the 3.5 MHz machine ([dos2cmd_time](../evidence/dos2cmd_time_20261226.out), the build of 26 December) |

## Differences on purpose

- `CONCAT *.DOC *.OUT` makes A1.OUT, after the first source. The original takes a name that seems left over from an earlier command; the manual
  asks for a target without wildcards ([files.md](command2/files.md)).
- 17 shells fit inside the first one, 23 with the original ([dos2cmd_deep](../evidence/dos2cmd_deep_20261226.out)): ours needs its resident part above `$8000`.
- A program on a disk without a volume id, as MSX-DOS 1 formats it, starts; the original refuses it ([command2/README.md](command2/README.md)). Ruled by Joost, 2026-12-26.

- **When the disk is needed after a program.** The original finds itself again as long as `$9800-$D5FF` or `$0300-$3EFF` is whole, so a program
  of at most 512 bytes may overwrite all high memory; ours needs `$A480-$D3FF` ([dos2keep11](../evidence/dos2keep11_20261228.out); the original's side: [dos2keep](../evidence/dos2keep_20261227.out)). On the other side ours lets a program use 3 KB
  more before the disk is needed.

## Open

- Real hardware; a machine whose disk interfaces take more memory; kanji mode with 16-bit characters.
- `/P` of the file commands, a disk changed in the middle of a command, and the other points under **Open** on the command pages: written by the
  manual, not compared.
- How deep the stack goes has not been measured.
- Help files for `HELP name`.
- Programs of others: 234 have been started by it; three differences are not explained ([dos2-build.md](dos2-build.md), **Open**).
