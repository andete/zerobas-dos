<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The separate programs

These seven tools are `.COM` files on the MSX-DOS 2 disk, not commands inside `COMMAND2.COM`. The file has to be on the current
disk or in a directory of your `PATH`.

| program | what it is for |
| --- | --- |
| [XCOPY](#xcopy) | copy files together with their directories |
| [XDIR](#xdir) | list a directory and everything below it |
| [CHKDSK](#chkdsk) | check a disk for errors and repair them |
| [DISKCOPY](#diskcopy) | copy a whole disk |
| [FIXDISK](#fixdisk) | make an MSX-DOS 1 disk fit for MSX-DOS 2 |
| [UNDEL](#undel) | bring back deleted files |
| [KMODE](#kmode) | switch the Japanese (kanji) text screen |

This page describes zerobas-dos's tools. ASCII's originals do the same, apart from the few points under
[Differences from the originals](#differences-from-the-originals).

In the lines that show how to type a command, `[ ]` is a part you can leave out and `d:` is a drive letter such as `A:`. Without
a drive, the current one is used.

## XCOPY

Copies files like `COPY`, and can take whole directories along.

```
XCOPY [files [target]] [options]
```

| example | what it does |
| --- | --- |
| `XCOPY *.TXT B:` | copies all `.TXT` files to drive B |
| `XCOPY A:\ B:\ /S /E` | copies everything on A, directories too, to B |
| `XCOPY *.* B: /S /M` | a backup: copies only what changed since the last time you did this |

Each file is named as it is copied:

```
A>XCOPY *.TXT H:

ONE.TXT
TWO.TXT
ARC.TXT
RO.TXT (read only)
 4 files copied
```

| option | meaning |
| --- | --- |
| `/S` | also copy the directories below |
| `/E` | with `/S`: also make directories that are empty |
| `/H` | also copy hidden files |
| `/A` | only files that have the archive attribute, which a file gets when it is written |
| `/M` | as `/A`, and clear the attribute, so that the next `/M` skips the file |
| `/P` | ask for each file: `TWO.TXT - Copy (Y/N)?` |
| `/W` | wait for a key before starting, so that you can change disks |
| `/T` | give the copies today's date and time |
| `/V` | verify what is written, which is slower |

Good to know:

- **Make the target directory first.** If it doesn't exist, XCOPY takes its name for a file name: `XCOPY SUB H:\S1` makes a *file* S1.
- A read-only file stays read-only in the copy, unlike with `COPY`. An existing read-only file is not overwritten:
  `Cannot copy onto read only file`.
- `Duplicate destination filename` means that a file would be copied onto itself, or that two files would get the same name.
- If nothing matches, you see ` 0 files copied`.

## XDIR

Lists the files of a directory and of all directories below it, with their sizes.

```
XDIR [files] [/H]
```

`/H` shows hidden files and directories too.

```
A>XDIR *.TXT
Volume in drive A: has no name
X-Directory of A:\

ONE.TXT                5
RO.TXT         r      11
\SUB
   ONE.TXT                5
   \SUB\DEEP
      TWO.TXT                5
\EMPTY
26 bytes in 4 files   318K free
```

`r` marks a read-only file, `h` a hidden one. With a pattern, as here, only the files that match are listed, but still
every directory. `XDIR` alone lists all files. The count at the end is of files only.

## CHKDSK

Checks whether the files and directories of a disk are in order, and repairs them if you ask.

```
CHKDSK [d:] [/F]
```

**Without `/F` nothing is written to the disk**: you see what would be done. With `/F` the repairs are made. `/F` comes after the drive.

A disk without errors:

```
A>CHKDSK

     354K total disk space
      31K in 5 user files
       1K in 1 directory
     322K available disk space
```

### If it finds errors

1. Try `UNDEL` first if you still want a deleted file back: `CHKDSK /F` makes that impossible, even on a good disk.
2. Run `CHKDSK` without `/F` and read what it would do. It then starts with `Errors found but /F option not given.` and
   `Disk will not be corrected.`
3. Copy what you can still read to another disk.
4. Run `CHKDSK /F`.

A disk is divided into *clusters*, the pieces that files are made of. **Lost clusters** are marked as in use but belong to no file,
often because a program was stopped while writing:

```
A>CHKDSK /F

20 lost clusters found in 1 chain.
Convert lost chain to a file (Y/N)? Y

\FILE0001.CHK recovered, size 20K
```

- `Y` puts them in files `FILE0001.CHK` and so on in the root directory, where you can look whether they hold something you need.
- `N` makes the space free again.
- `Root directory full, cannot recover remaining file.`: move some files out of the root directory and run it again.

The other messages come below the name of the file or directory they are about:

| message | what is wrong | what `/F` does |
| --- | --- | --- |
| `Allocation error, file size adjusted.` | the size does not fit the space the file takes | sets the size to all of that space |
| `Contains invalid cluster, entry truncated.` | part of the file can't be found | cuts the file off there |
| `First cluster number is invalid, entry truncated.` | nothing of the file can be found | leaves an empty file |
| `Invalid sub-directory converted to file.` | a directory is damaged beyond use | makes it a file |
| `Invalid sub-directory corrected.` | a directory's links to itself or its parent are wrong | corrects them |
| `Is cross linked at cluster 28.` | two files share the same piece of disk | **nothing**: copy both to another disk and see which one is good |

`Disk is not formatted by MSX-DOS2` as the first line is no error: the disk was formatted by MSX-DOS 1. See [FIXDISK](#fixdisk).

**Hard disks:** works on FAT12 partitions only. On FAT16, which the Nextor kernel can use for larger partitions, it stops with
`*** Not a DOS disk`. ASCII's CHKDSK does not work there either.

## DISKCOPY

Copies a whole disk onto another one of the same kind. **Everything on the target disk is overwritten.**

```
DISKCOPY [d: [d:]] [/X]
```

The first drive is the source, the second the target. With one drive given, the target is the current
drive; with none, DISKCOPY asks for both. The target disk has to be
formatted already.

```
A>DISKCOPY A: B:

Insert source disk in drive A:
Insert target disk in drive B:
Press any key to continue...

Diskcopy finished ok
Copy more disks (Y/N)? N
```

`/X` copies at once, without any question.

- `*** The two disks are incompatible with each other`: the disks are of different kinds, for example single and double sided.
  Format the target like the source.
- The target keeps its own boot sector, the first sector of the disk. All the rest is copied.

## FIXDISK

Makes a disk that was formatted by MSX-DOS 1 fit for MSX-DOS 2. Your files stay as they are.

```
FIXDISK [d:] [/S]
```

- `FIXDISK B:` corrects the description of the disk's format that is stored on it. MSX-DOS 1 never looks at it, so it can be wrong.
- `FIXDISK B: /S` makes it a full MSX-DOS 2 disk. **This is the one you need for UNDEL.** What you delete from then on can be brought back.

```
A>FIXDISK /S
Disk in drive A: will only be able to boot MSX-DOS
Press any key to continue...
```

Press a key to go on, or Ctrl-C to stop. **Don't use `/S` on a game or another disk that starts by itself**: it replaces the part of the disk that does the starting.

## UNDEL

Brings back files and directories that you deleted.

```
UNDEL [files]
```

**Use it right away.** As soon as something new is written to the disk, what was deleted before is gone for good.

```
A>DEL *.TXT
A>UNDEL
ONE.TXT
TWO.TXT
```

Without a name it brings back all it can in the current directory. A deleted directory comes back empty; a second `UNDEL` brings back
its files:

```
A>UNDEL SUB
SUB           (sub-directory)

A>UNDEL SUB\*.*
ONE.TXT
```

| you see | meaning |
| --- | --- |
| `renamed as FILE0001.UDL` | the old name is in use by now, so the file got this one |
| `file size adjusted` | only part of the file could be brought back |
| `*** File not found` | there is nothing to bring back, or something new has been written since |
| `*** Can't undelete on this disk` | the disk was formatted by MSX-DOS 1. `FIXDISK /S` makes UNDEL work for what you delete after it |

- Renaming or deleting other files in between does no harm.
- A hidden file comes back visible.
- `CHKDSK /F` takes away what UNDEL needs: run UNDEL first.

**Hard disks:** works on FAT12 partitions only; on FAT16 it stops with `*** Not a DOS disk`. ASCII's UNDEL does not work there either.

## KMODE

Switches the text screen between normal text and the kanji modes, for Japanese text.

```
KMODE 0|1|2|3|OFF
KMODE [0|1|2|3|OFF] /S [d:]
```

| example | what it does |
| --- | --- |
| `KMODE 1` | goes to kanji mode 1 |
| `KMODE OFF` | goes back to normal text |
| `KMODE 1 /S A:` | changes the disk in A, so that a machine started from it comes up in kanji mode 1 |

The machine needs a kanji driver, and it has to be started. The Panasonic FS-A1ST and FS-A1GT have one, and so does the MSX-DOS 2.20
cartridge. If it isn't started, you see:

```
*** Kanji driver is not installed
*** use "CALL KANJI" under BASIC.
```

Either type `CALL KANJI` in BASIC and go back to DOS, or start from a disk that you prepared with `/S`.

- `/S` changes only the disk, not the screen you have now. With `OFF`, or without a mode, the disk starts the driver but leaves the screen normal.
- `/S` replaces the part of the disk that starts it, as FIXDISK `/S` does: don't use it on a game disk.
- In kanji mode the system's error messages are in Japanese.
- On the FS-A1ST and FS-A1GT the driver takes 768 bytes of the memory for programs.

## Messages they share

| message | meaning |
| --- | --- |
| `*** Invalid option` or `*** Invalid parameter` | a wrong `/` option, or something the program doesn't expect |
| `*** Too many parameters` | there is something extra at the end of the line |
| `*** Invalid drive` | there is no such drive |
| `*** Cannot format this drive` | FIXDISK and KMODE `/S` don't work on the RAM disk |

After any of these, nothing has been done.

## Differences from the originals

- **XCOPY** on a machine with one drive reads as many files as fit in memory before it asks for the other disk, so you change disks less often.
- **XDIR** `\SUB\.` is headed `A:\SUB`; the original writes `A:\` there.
- **CHKDSK**
  - A damaged file whose size is given as 64 MB or more gets the size of its clusters. The original gives it one that is too small, and finds the
    same file wrong again the next time.
  - On a write-protected disk ours stops at the first repair; the original, after the question about lost clusters. When you answer a write
    error with Ignore, the original says `Error writing FAT 1.`; ours says nothing more.
- **CHKDSK and UNDEL** on a FAT16 partition: ours say `*** Not a DOS disk`. The original CHKDSK asks Abort or Retry, and the original UNDEL says
  `*** Not enough memory`.
- **KMODE** `/S` asks for a key in English in kanji mode too; the original does so in Japanese.

---

## For implementers

The rest of this page is for people who write or test a DOS: how the above was measured, details that a user doesn't need, and what is still open.
How our tools are built and compared is in [tools2-build.md](../tools2-build.md). The originals are ASCII's `.COM` files of the 2.31 set. The
marks are explained in [the overview](README.md#reading-the-pages).

### Sources

The forms of the commands and the meaning of the options are `[P]`. What the programs do and print is measured:

| program | recorded sessions |
| --- | --- |
| XCOPY | [M [xcopy](../../tests/recorded2/d2_xcopy.json), [xcopyodd](../../tests/recorded2/d2_xcopyodd.json), [xcopyfull](../../tests/recorded2/d2_xcopyfull.json), [xcopydup](../../tests/recorded2/d2_xcopydup.json), [twodrives](../../tests/recorded2/d2_twodrives.json)] |
| XDIR | [M [xdir](../../tests/recorded2/d2_xdir.json), [xdirodd](../../tests/recorded2/d2_xdirodd.json), [xdirhid](../../tests/recorded2/d2_xdirhid.json)] |
| CHKDSK | [M [chkdsk](../../tests/recorded2/d2_chkdsk.json), [chklost](../../tests/recorded2/d2_chklost.json), [chkcross](../../tests/recorded2/d2_chkcross.json), [chkdir](../../tests/recorded2/d2_chkdir.json), [chkfull](../../tests/recorded2/d2_chkfull.json), [chknoid](../../tests/recorded2/d2_chknoid.json), [chkstop](../../tests/recorded2/d2_chkstop.json), [chkund](../../tests/recorded2/d2_chkund.json)] and 20 more, `d2_chk*` |
| DISKCOPY | [M [diskcopy](../../tests/recorded2/d2_diskcopy.json), [twodrives](../../tests/recorded2/d2_twodrives.json), [dcopyb](../../tests/recorded2/d2_dcopyb.json), [dcopyx](../../tests/recorded2/d2_dcopyx.json), [dcopyask](../../tests/recorded2/d2_dcopyask.json), [dcopybad](../../tests/recorded2/d2_dcopybad.json), [dcopydel](../../tests/recorded2/d2_dcopydel.json), [dcopy1](../../tests/recorded2/d2_dcopy1.json)] |
| FIXDISK | [M [fixdisk](../../tests/recorded2/d2_fixdisk.json), [fixodd](../../tests/recorded2/d2_fixodd.json), [fixold](../../tests/recorded2/d2_fixold.json), [fixolds](../../tests/recorded2/d2_fixolds.json)] |
| UNDEL | [M [undel](../../tests/recorded2/d2_undel.json), [undelold](../../tests/recorded2/d2_undelold.json), [undelbig](../../tests/recorded2/d2_undelbig.json), [undelodd](../../tests/recorded2/d2_undelodd.json), [undelmix](../../tests/recorded2/d2_undelmix.json), [undelre](../../tests/recorded2/d2_undelre.json), [undelfat2](../../tests/recorded2/d2_undelfat2.json), [undelx](../../tests/recorded2/d2_undelx.json)] |
| KMODE | [M [kmode](../../tests/recorded2/d2_kmode.json), [kmodeon](../../tests/recorded2/d2_kmodeon.json), [kmodes](../../tests/recorded2/d2_kmodes.json)], and starting from a disk made with `/S` [M [kmodeboot](../../evidence/kmodeboot_orig_20261227.out)] |
| hard disk partitions | [M [harddisk](../../evidence/harddisk_20261227.out), [harddisk_orig](../../evidence/harddisk_orig_20261227.out)] |
| write-protected disks | [M [dos2tools_prot](../../evidence/dos2tools_prot_20261226.out)] |

That FIXDISK `/S` stops a disk with a start-up program of its own from starting is `[P]`; for KMODE `/S` it is `[A]`, as it writes the same sector.

The shell puts an empty line after each program. One before it, as with XCOPY, CHKDSK and DISKCOPY, is the program's own.

### XCOPY and XDIR

- With `/S` an empty directory is named, but made only with `/E`.
- XDIR goes three blanks deeper for each level.

### CHKDSK

- It goes through the directories in order and into each one at once.
- Without `/F` the messages have "would be" in them: `Allocation error, file size would be adjusted.`
- In the summary a line whose number would be 0 is left out, but for the first and the last.
- `First cluster number is invalid`: the file starts at cluster 1 or behind the disk's last. `Contains invalid cluster`: the chain runs into a
  free, bad or impossible cluster. `Invalid sub-directory converted to file`: a directory without clusters, or without `.` and `..`.
- The recovered files are numbered from the last chain of the disk to the first; numbers in use are left out. With the root full the rest stays
  lost. At the question, a key other than `Y` or `N` asks again.
- Stopped at that question, the repairs made before it are on the disk [M [chkstop](../../tests/recorded2/d2_chkstop.json)].
- `/F` writes both FATs even when nothing is wrong, and so takes away what UNDEL needs [M [chkund](../../tests/recorded2/d2_chkund.json)].

### DISKCOPY and FIXDISK

- As the target of DISKCOPY keeps its boot sector, it keeps its own volume id: the copy is another disk to the kernel.
- A file deleted on the source can be brought back on the copy.
- FIXDISK without `/S` writes only the disk's parameters in the boot sector; where they were right nothing changes. The disk still has no volume id.
  With `/S` it gets a whole MSX-DOS 2 boot sector with a volume id.

### UNDEL: what the kernel leaves on the disk

Measured on kernels 2.20, 2.30 and 2.31, which do the same ([dos2del](../../evidence/dos2del_20261226.out)). When MSX-DOS 2 deletes a file or a directory, it

- puts E5h in the first byte of the directory entry, as MSX-DOS 1 does, and the character that stood there in byte 12;
- frees the clusters **in the first FAT only**: the second still has the whole chain;
- puts 1 in byte 26h of the boot sector, in front of the volume id. The next time a cluster is given out, the second FAT becomes like the first
  and the byte 0.

UNDEL restores the first FAT and the entry. A file comes back when its first cluster is free and no other deleted file's chain goes on into it; it
ends where its chain stops being its own.

### KMODE

- `KMODE` alone: `*** Missing parameter`. Another mode: `*** Invalid parameter`.
- `/S` writes the boot sector only; the disk's parameters and the volume id stay, and a disk without a volume id gets none. The key it waits for
  is not shown.
- What follows `/S` has to be a drive, else `*** Invalid drive`; more after that is `*** Too many parameters`.
- The driver takes the 768 bytes when the disk starts it; on the cartridge it takes none (the kmodeboot runs above).

### Open

- XCOPY and DISKCOPY on one drive are compared by eye only: how often the disks change depends on the memory.
- Hard disks: the original CHKDSK and UNDEL were run on one partition of 15 MB (FAT12) and one of 100 MB (FAT16) only. DISKCOPY, FIXDISK and
  KMODE `/S` have not been tried on a hard disk, ours nor the original.
- UNDEL on a write-protected disk.
- The tools in kanji mode.
