<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The separate programs: XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL, KMODE

ASCII's `.COM` files from the 2.31 set, and ours: programs of the same names that do the same ([tools2-build.md](../tools2-build.md)). Where ours
differs, the page says so. The shell puts an empty line before and after each of them.

`d:` is a drive; without it, the current one. A wrong option or a word too many gives `*** Invalid parameter` or
`*** Too many parameters`, and nothing is done.

## `XCOPY` `[M [xcopy](../../tests/recorded2/d2_xcopy.json), [xcopyodd](../../tests/recorded2/d2_xcopyodd.json), [xcopyfull](../../tests/recorded2/d2_xcopyfull.json), [xcopydup](../../tests/recorded2/d2_xcopydup.json), [twodrives](../../tests/recorded2/d2_twodrives.json)]`

`XCOPY [files [target]] [/A] [/E] [/H] [/M] [/P] [/S] [/T] [/W] [/V]` `[P]`. Each name is printed, `(read only)` or `(hidden)` after it, then ` 4 files copied`.

- **Unlike COPY it keeps read-only** on the copy, and does not write over a read-only file: `RO.TXT (read only) -- Cannot copy onto read only file`.
- `/A`: only files with the archive attribute. `/M`: the same, and clears it: a second `/M` copies nothing.
- `/S`: the directories below too. An empty one is named, but made only with `/E`.
- `/P` asks `TWO.TXT - Copy (Y/N)? ` per file; `/W` waits once at the start; `/T` gives today's date.
- A target that does not exist is a **file** name: `XCOPY SUB H:\S1` made a file S1.
- Onto itself, or two files that would get one name: `ONE.TXT -- Duplicate destination filename`. Nothing found is no error: ` 0 files copied`.

**Ours:** on a machine with one drive it reads as many files as fit before it asks for the other disk, so the disks change less often.

## `XDIR` `[M [xdir](../../tests/recorded2/d2_xdir.json), [xdirodd](../../tests/recorded2/d2_xdirodd.json), [xdirhid](../../tests/recorded2/d2_xdirhid.json)]`

`XDIR [files] [/H]` `[P]`: the files of a directory and of all below it, three blanks deeper each time, directories as `\SUB\DEEP`. With a pattern the
directories are still all named. The last line counts files only. Hidden files and directories only with `/H`.

**Ours:** `XDIR \SUB\.` is headed `A:\SUB`; the original writes `A:\` there.

## `CHKDSK` `[M [chkdsk](../../tests/recorded2/d2_chkdsk.json), [chklost](../../tests/recorded2/d2_chklost.json), [chkcross](../../tests/recorded2/d2_chkcross.json), [chkdir](../../tests/recorded2/d2_chkdir.json), [chkfull](../../tests/recorded2/d2_chkfull.json), [chknoid](../../tests/recorded2/d2_chknoid.json) and 22 more, d2_chk*]`

`CHKDSK [d:] [/F]` `[P]`. On a good disk:

```
     354K total disk space
      31K in 5 user files
       1K in 1 directory
     322K available disk space
```

A line whose number would be 0 is left out, but for the first and the last. `/F` comes after the drive.

**Without `/F` nothing is written to the disk.** The report is the same with "would be" in it, and begins with `Errors found but /F option not given.` /
`Disk will not be corrected.` On a disk without a volume id, as MSX-DOS 1 formats it, the first line is `Disk is not formatted by MSX-DOS2`.

It goes through the directories in order and into each one at once. What it says below a file's path, and what `/F` does:

| message | when | with `/F` |
| --- | --- | --- |
| `First cluster number is invalid, entry truncated.` | the file starts at cluster 1 or behind the disk's last | it has no clusters |
| `Contains invalid cluster, entry truncated.` | its chain runs into a free, bad or impossible cluster | the chain ends there |
| `Invalid sub-directory converted to file.` | a directory without clusters, or without `.` and `..` | it is a file |
| `Invalid sub-directory corrected.` | `.` or `..` points to another place | they point right |
| `Allocation error, file size adjusted.` | the size does not fit the number of clusters | the size of all its clusters |

Then the **lost clusters**: in use, and of no file.

```
3 lost clusters found in 2 chains.
Convert lost chains to files (Y/N)? Y

\FILE0001.CHK recovered, size 2K
\FILE0002.CHK recovered, size 1K
```

- `N` makes them free: `3K disk space freed`. Any other key asks again.
- The files are in the root directory, numbered from the last chain of the disk to the first; numbers in use are left out. With
  the root full: `Root directory full, cannot recover remaining file.`, and the rest stays lost.
- Stopped at the question, the repairs above it are on the disk `[M [chkstop](../../tests/recorded2/d2_chkstop.json)]`.

Last, clusters that **two files** have: `\B.BIN` / `   Is cross linked at cluster 28.` for each such file. **Nothing is done about them**, with
`/F` neither: copy the files to another disk, and look which one is good.

`/F` writes both FATs even when nothing is wrong, and takes away what UNDEL needs `[M [chkund](../../tests/recorded2/d2_chkund.json)]`. So: **UNDEL first, CHKDSK /F after it.**

**Ours:**

- A file of 64 MB or more by its directory entry, on a damaged disk: the original gives it a new size that is too small, and finds the
  same file wrong again the next time. Ours gives it the size of its clusters.
- On a write-protected disk ours stops at the first repair; the original, after the question. When a write error is answered
  with Ignore, the original says `Error writing FAT 1.`, ours says nothing more ([dos2tools_prot](../../evidence/dos2tools_prot_20261226.out)).

## `DISKCOPY` `[M [diskcopy](../../tests/recorded2/d2_diskcopy.json), [twodrives](../../tests/recorded2/d2_twodrives.json), [dcopyb](../../tests/recorded2/d2_dcopyb.json), [dcopyx](../../tests/recorded2/d2_dcopyx.json), [dcopyask](../../tests/recorded2/d2_dcopyask.json), [dcopybad](../../tests/recorded2/d2_dcopybad.json), [dcopydel](../../tests/recorded2/d2_dcopydel.json), [dcopy1](../../tests/recorded2/d2_dcopy1.json)]`

`DISKCOPY [d: [d:]] [/X]` `[P]`. Asks for the drives it was not given, then to insert the disks. A target of another kind (two sides, or the RAM disk, for a one-sided source):
`*** The two disks are incompatible with each other`. At the end `Diskcopy finished ok` and `Copy more disks (Y/N)? `. With `/X` it asks nothing.

- The target has to be formatted. **It keeps its own boot sector and so its own volume id**: the copy is another disk to the
  kernel. All other sectors are the source's.
- A file deleted on the source can be brought back on the copy.

## `FIXDISK` `[M [fixdisk](../../tests/recorded2/d2_fixdisk.json), [fixodd](../../tests/recorded2/d2_fixodd.json), [fixold](../../tests/recorded2/d2_fixold.json), [fixolds](../../tests/recorded2/d2_fixolds.json)]`

`FIXDISK [d:] [/S]` `[P]`. For disks that MSX-DOS 1 formatted. `Disk in drive A: will only be able to boot MSX-DOS`, a key, and it is done. The files are untouched.

- Without `/S` only the disk's parameters in the boot sector are written `[P]`; on a disk where they were right nothing changes. The disk still has no volume id, and UNDEL does not work on it.
- **With `/S` it gets a whole MSX-DOS 2 boot sector with a volume id**: UNDEL works from then on.
- On a RAM disk: `*** Cannot format this drive`.

## `UNDEL` `[M [undel](../../tests/recorded2/d2_undel.json), [undelold](../../tests/recorded2/d2_undelold.json), [undelbig](../../tests/recorded2/d2_undelbig.json), [undelodd](../../tests/recorded2/d2_undelodd.json), [undelmix](../../tests/recorded2/d2_undelmix.json), [undelre](../../tests/recorded2/d2_undelre.json), [undelfat2](../../tests/recorded2/d2_undelfat2.json), [undelx](../../tests/recorded2/d2_undelx.json)]`

`UNDEL [files]` `[P]`. Prints each name it brings back, and behind it:

| | |
| --- | --- |
| `(sub-directory)` | a directory, empty; its files come back with a second `UNDEL SUB` |
| `renamed as FILE0001.UDL` | the name is in use by now |
| `file size adjusted` | not all its clusters could be found |

- A hidden file comes back visible.
- **As soon as something new has been written, what was deleted before is gone**: `*** File not found`. RENAME and another DEL do no harm.
- On a disk without a volume id: `*** Can't undelete on this disk` (FIXDISK `/S` helps, for files deleted after it).

### Why: what the kernel leaves on the disk

Measured on kernels 2.20, 2.30 and 2.31, which do the same ([dos2del](../../evidence/dos2del_20261226.out)). When MSX-DOS 2 deletes a file or a directory, it

- puts E5h in the first byte of the directory entry, as MSX-DOS 1 does, and the character that stood there in byte 12;
- frees the clusters **in the first FAT only**: the second still has the whole chain;
- puts 1 in byte 26h of the boot sector, in front of the volume id. The next time a cluster is given out, the second FAT becomes like the first
  and the byte 0.

UNDEL restores the first FAT and the entry. A file comes back when its first cluster is free and no other deleted file's chain goes on into it; it
ends where its chain stops being its own.

## `KMODE` `[M [kmode](../../tests/recorded2/d2_kmode.json), [kmodeon](../../tests/recorded2/d2_kmodeon.json), [kmodes](../../tests/recorded2/d2_kmodes.json)]`

`KMODE 0|1|2|3|OFF` puts the text screen in one of the four kanji modes or back to normal text. `KMODE [0|1|2|3|OFF] /S [d:]` changes the disk instead.

- It needs a kanji driver that is started: `CALL KANJI` in BASIC, or a disk with `/S`. Without one: `*** Kanji driver is not installed` and
  `*** use "CALL KANJI" under BASIC.` The FS-A1ST, the FS-A1GT and the MSX-DOS 2 cartridge (2.20) have a driver.
- `KMODE` alone: `*** Missing parameter`. Another mode: `*** Invalid parameter`. In kanji mode the kernel gives its error texts in Japanese.
- **`/S`** says `Disk in drive A: will only be able to boot MSX-DOS 2` and waits for a key, which is not shown. It writes the boot sector only; the disk's parameters
  and the volume id stay, and a disk without a volume id gets none. **A machine started from that disk has the driver, in that mode**; with `OFF` or
  no mode the driver is there and the screen normal `[M [kmodeboot](../../evidence/kmodeboot_orig_20261227.out)]`. The mode of the moment does not change.
- The driver takes 768 bytes of a program's memory on the FS-A1ST and FS-A1GT when the disk starts it, none on the cartridge (same runs).
- `/S` on a RAM disk: `*** Cannot format this drive`. What follows `/S` has to be a drive: else `*** Invalid drive`; more after that is `*** Too many parameters`.
- Ours: the question of `/S` is in English also in kanji mode, where the original asks in Japanese.

## Open

- XCOPY and DISKCOPY on one drive are compared by eye only: how often the disks change depends on the memory.
- The original CHKDSK on hard disk partitions other than one of 15 MB, where it does the same as ours, and one of 100 MB (FAT16), where neither works
  ([harddisk_orig](../../evidence/harddisk_orig_20261227.out)); UNDEL on a write-protected disk.
- The tools in kanji mode.
