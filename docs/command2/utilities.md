<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The separate programs: XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL

ASCII's `.COM` files from the 2.31 set. Ours are planned after COMMAND2.COM ([dos2-plan.md](../dos2-plan.md)). All of them end with an empty line.

## `XCOPY` `[M [xcopy](../../tests/recorded2/d2_xcopy.json), [twodrives](../../tests/recorded2/d2_twodrives.json)]`

`XCOPY [files [target]] [/A] [/E] [/H] [/M] [/P] [/S] [/T] [/W] [/V]` `[P]`. Each name is printed, `(read only)` or `(hidden)` after it, then ` 4 files copied`.

- **Unlike COPY it keeps read-only** on the copy, and does not write over a read-only file: `RO.TXT (read only) -- Cannot copy onto read only file`.
- `/A`: only files with the archive attribute. `/M`: the same, and clears it: a second `/M` copies nothing.
- `/S`: the directories below too. An empty one is named, but made only with `/E`.
- `/P` asks `TWO.TXT - Copy (Y/N)? ` per file; `/W` waits once at the start; `/T` gives today's date.
- A target that does not exist is a **file** name: `XCOPY SUB H:\S1` made a file S1.
- Onto itself: `ONE.TXT -- Duplicate destination filename`. Nothing found is no error: ` 0 files copied`.

## `XDIR` `[M [xdir](../../tests/recorded2/d2_xdir.json)]`

`XDIR [files] [/H]` `[P]`: the files of a directory and of all below it, three blanks deeper each time, directories as `\SUB\DEEP`. With a pattern the
directories are still all named. The last line counts files only. Hidden files and directories only with `/H`.

## `CHKDSK` `[M [chkdsk](../../tests/recorded2/d2_chkdsk.json)]`

`CHKDSK [d:] [/F]` `[P]`. On a good disk:

```
     354K total disk space
      31K in 5 user files
       1K in 1 directory
     322K available disk space
```

The directory line is left out when there is none. **A damaged disk is not measured yet.**

## `DISKCOPY` `[M [diskcopy](../../tests/recorded2/d2_diskcopy.json), [twodrives](../../tests/recorded2/d2_twodrives.json)]`

`DISKCOPY [d: [d:]] [/X]` `[P]`. Asks for the drives it was not given, then to insert the disks. A target of another kind (two sides, or the RAM disk, for a one-sided source):
`*** The two disks are incompatible with each other`. At the end `Diskcopy finished ok` and `Copy more disks (Y/N)? `. The copy, on a disk
formatted with one side as the source was, has all the files. An unformatted target is not measured.

## `FIXDISK` `[M [fixdisk](../../tests/recorded2/d2_fixdisk.json)]`

`FIXDISK [d:] [/S]` `[P]`. `Disk in drive A: will only be able to boot MSX-DOS`, a key, and it is done. The files are untouched. What it writes in the boot sector
is not recorded.

## `UNDEL` `[M [undel](../../tests/recorded2/d2_undel.json)]`

`UNDEL [files]` `[P]`. Prints each name it brings back; a directory as `SUB  (sub-directory)`, empty, and its files with a second UNDEL. Once
another file has been written, there is nothing to bring back: `*** File not found`.

## Open

CHKDSK and `/F` on damaged disks; XCOPY with disks being changed; DISKCOPY on one drive; FIXDISK's boot sector, on DOS 1 disks too; UNDEL after other disk work; KMODE.
