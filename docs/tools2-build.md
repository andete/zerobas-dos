<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how our separate tools are built

XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL and KMODE. What they do is described in [command2/utilities.md](command2/utilities.md); the plan is
[dos2-plan.md](dos2-plan.md). They follow ASCII's programs of the 2.31 set, and run on our system files and on the original ones.
Released since 1.1.

`make dos2` makes them in `build/` from [src/tools2](../src/tools2):

| | bytes | the original | source |
| --- | --- | --- | --- |
| XCOPY.COM | 2353 | 9992 | `xcopy.asm`, `spec.asm`, `walk.asm` |
| XDIR.COM | 1408 | 7062 | `xdir.asm`, `spec.asm`, `walk.asm` |
| CHKDSK.COM | 4018 | 7701 | `chkdsk.asm`, `fat.asm` |
| DISKCOPY.COM | 1053 | 7259 | `diskcopy.asm` |
| FIXDISK.COM | 522 | 646 | `fixdisk.asm` |
| UNDEL.COM | 2034 | 3953 | `undel.asm`, `spec.asm`, `fat.asm` |
| KMODE.COM | 834 | 903 | `kmode.asm` |

`lib.asm` is in all of them: output, questions, the command line. `spec.asm` splits a file specification, `walk.asm` goes through directories, `fat.asm` reads
and writes a disk by its sectors.

**The originals' system calls are not recorded** (on 2026-12-26 the numbers of the functions they call were, for six sessions, for an hour; taken out the same day, not used) (the ruling of 2026-12-26 names COMMAND2.COM only, [spec-plan.md](spec-plan.md)). Ours were written from their screens, the disks they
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

## KMODE

The mode is asked and set through the extended BIOS, device 17 (published); the two functions were measured with a program of ours
([kanjibio.asm](../probes/dos/kanjibio.asm)): E = 0 gives the mode in A (0 off, else the kanji mode + 1), E = 1 sets it, and without a
driver A comes back unchanged.

`/S` keeps the disk's parameters and the volume id in the boot sector and puts 205 bytes of ours behind them. The kernel calls them at the start, in Disk
BASIC's surroundings (System Specification 2.00, 2.2). They offer the statement `CALL KANJI0` to `KANJI3` to each cartridge, as BASIC does (MSX2 Technical
Handbook, chapter 5). On the FS-A1ST and FS-A1GT that call does not come back; BASIC's hook `H.NEWS` is reached instead, so ours takes control back there
[M [kmodeboot_marks](../evidence/kmodeboot_marks_20261227.out)]. How the original does it is not known.

[kmodeboot_probe.py](../probes/dos/kmodeboot_probe.py) starts the machine from the disk that KMODE left. In 27 of 30 cases on the three kernels ours and the original
give the same mode, the same free memory and the same screens; the other three are the disk without a volume id, from which the original COMMAND2.COM starts no program
([original](../evidence/kmodeboot_orig_20261227.out), [ours](../evidence/kmodeboot_ours_20261227.out)).

## How they compare

Repeat everything with [dos2tools.sh](../probes/dos/runs/dos2tools.sh).

| | |
| --- | --- |
| all recorded sessions, final files | 299 of 299 agree ([dos2ses](../evidence/dos2ses_20261227.out)) |
| the tools' sessions, first builds | 156 of 156 agree on the original system files ([dos2tools_tools](../evidence/dos2tools_tools_20261226.out)), 156 of 156 with all files ours ([dos2tools_all](../evidence/dos2tools_all_20261226.out)): 50 scripts on kernels 2.20, 2.30 and 2.31, 6 on a machine with two drives. Screens, both FATs, directories and files are compared |
| random disks | CHKDSK on 112 disks with random damage, UNDEL after random deletions on 80: all good, and as the original but for one thing on 3 of them, the new size of a file of 64 MB or more ([dos2tools_fuzz](../evidence/dos2tools_fuzz_20261226.out)) |

The random part ([toolfuzz_probe.py](../probes/dos/toolfuzz_probe.py)) also judges the disk **without the original**: CHKDSK without `/F` changes no
byte; after `/F` no chain has an invalid cell, sizes fit, nothing is lost, and no file's contents changed; after UNDEL no cluster is in two files, and a file
that is back under its name holds what it held. It found two things the scripts had missed: CHKDSK's line about disks without a volume id, and how
UNDEL cuts a chain.

The differences we know of are on [the command page](command2/utilities.md#differences-from-the-originals).

## Open

- Real hardware. Hard disks: only in the emulator. On ASCII's kernels with partitions up to 31 MB all is as with the originals ([harddisk_ascii](../evidence/harddisk_ascii_20261228.out)). With the Nextor 2.1.4 kernel: on partitions of 4 and 15 MB CHKDSK, UNDEL, XCOPY and XDIR work; on 100 MB (FAT16)
  XCOPY and XDIR do, and CHKDSK and UNDEL refuse the disk [M [harddisk](../evidence/harddisk_20261227.out)]. The originals do not work there either, with other messages:
  CHKDSK asks Abort or Retry after "Not a DOS disk", UNDEL ends with "Not enough memory" [M [harddisk_orig](../evidence/harddisk_orig_20261227.out)]. DISKCOPY, FIXDISK and KMODE /S have not been tried there.
- A write error half-way: only a write-protected disk was tried.
