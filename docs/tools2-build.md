<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how our separate tools are built

XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK and UNDEL. What they do is described in [command2/utilities.md](command2/utilities.md); the plan is
[dos2-plan.md](dos2-plan.md). They follow ASCII's programs of the 2.31 set, and run on our system files and on the original ones. Tested on emulated machines only.
They are in the release build (`make release`), **not published yet**.

`make dos2` makes them in `build/` from [src/tools2](../src/tools2):

| | bytes | the original | source |
| --- | --- | --- | --- |
| XCOPY.COM | 2353 | 9992 | `xcopy.asm`, `spec.asm`, `walk.asm` |
| XDIR.COM | 1408 | 7062 | `xdir.asm`, `spec.asm`, `walk.asm` |
| CHKDSK.COM | 4018 | 7701 | `chkdsk.asm`, `fat.asm` |
| DISKCOPY.COM | 1053 | 7259 | `diskcopy.asm` |
| FIXDISK.COM | 522 | 646 | `fixdisk.asm` |
| UNDEL.COM | 2034 | 3953 | `undel.asm`, `spec.asm`, `fat.asm` |

`lib.asm` is in all of them: output, questions, the command line. `spec.asm` splits a file specification, `walk.asm` goes through directories, `fat.asm` reads
and writes a disk by its sectors.

**The originals' system calls were not recorded** (the ruling of 2026-12-26 names COMMAND2.COM only, [spec-plan.md](spec-plan.md)). Ours were written from their screens, the disks they
left, and the published function specification.

## CHKDSK

- It reads the first FAT and keeps one byte of notes per cluster. It takes FAT12 disks with 512-byte sectors and refuses the rest
  with `*** Not a DOS disk`, so that no FAT is ever judged in part.
- **Only directories and FATs are written**, never a sector of a file, and only with `/F`.
- **The order of writing.** A repaired directory sector, then both FATs, and only then the question about lost clusters. For recovered files the FAT goes before the
  root directory. Stopped at any point, a cluster is at worst lost, never in two files because of us.
- A directory that contains itself is not entered twice, and more than 32 levels are not followed.
- The kernel's buffers are written and emptied before the first sector is read, and again at the end.

## UNDEL

It reads both FATs and notes for each deleted cluster which one goes on into it; of two, the last counts. So every cluster belongs to one chain
and no chain is a circle. The first FAT is written before the directory.

## FIXDISK and DISKCOPY

FIXDISK writes nothing itself: the kernel's `_FORMAT` (67h) does, with A = FEh, or FFh for `/S`. DISKCOPY leaves the target's boot sector alone, but for the byte
that says that UNDEL can find something.

## How they compare

Repeat everything with [dos2tools.sh](../probes/dos/runs/dos2tools.sh).

| | |
| --- | --- |
| recorded sessions | 156 of 156 agree on the original system files ([dos2tools_tools](../evidence/dos2tools_tools_20261226.out)), 156 of 156 with all files ours ([dos2tools_all](../evidence/dos2tools_all_20261226.out)): 50 scripts on kernels 2.20, 2.30 and 2.31, 6 on a machine with two drives. Screens, both FATs, directories and files are compared |
| random disks | CHKDSK on 112 disks with random damage, UNDEL after random deletions on 80: all good, and as the original but for one thing on 3 of them, the new size of a file of 64 MB or more ([dos2tools_fuzz](../evidence/dos2tools_fuzz_20261226.out)) |

The random part ([toolfuzz_probe.py](../probes/dos/toolfuzz_probe.py)) also judges the disk **without the original**: CHKDSK without `/F` changes no
byte; after `/F` no chain has an invalid cell, sizes fit, nothing is lost, and no file's contents changed; after UNDEL no cluster is in two files, and a file
that is back under its name holds what it held. It found two things the scripts had missed: CHKDSK's line about disks without a volume id, and how
UNDEL cuts a chain.

The differences we know of are on the command page, under **Ours**.

## Open

- Real hardware, and hard disks: nothing larger than 720K has been tried.
- A write error half-way: only a write-protected disk was tried.
