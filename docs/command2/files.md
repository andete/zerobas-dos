<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Files

| command | what it is for |
| --- | --- |
| [COPY](#copy) | copy files |
| [CONCAT](#concat) | join files into one |
| [TYPE](#type) | show a text file |
| [DEL](#del), also `ERA` and `ERASE` | delete files |
| [REN](#ren), also `RENAME` | give files another name |
| [MOVE](#move) | move files to another directory |
| [ATTRIB](#attrib) | make files read-only or hidden |

In the lines that show how to type a command, `[ ]` is a part you can leave out. To list files, see
[DIR](directories.md#dir); to copy whole directories, see [XCOPY](utilities.md#xcopy).

## Naming files

A file is named as `[d:][path\]name`: a drive, a directory and the name, for example `B:\LETTERS\JUNE.TXT`. Without a drive or a
directory, the current one is used.

| you type | meaning |
| --- | --- |
| `*.TXT` | all files that end in `.TXT` |
| `?WO.TXT` | `?` stands for any one character |
| `SUB` | if SUB is a directory: everything in it |
| `ONE.TXT + TWO.TXT` | both. The `+` works wherever a command takes several files |

Two options work with all the commands on this page:

- `/H` includes hidden files. Without it they are not found.
- `/P` waits for a key each time the screen is full.

## COPY

Copies files.

```
COPY files [target] [options]
```

| example | what it does |
| --- | --- |
| `COPY ONE.TXT NEW.TXT` | makes a copy called NEW.TXT |
| `COPY *.TXT SUB` | copies all `.TXT` files into the directory SUB |
| `COPY SUB` | copies everything in SUB to the current directory |
| `COPY SUB\*.TXT *.CPY` | copies them under new names: ONE.TXT becomes ONE.CPY |
| `COPY ONE.TXT CON` | shows the file on the screen |
| `COPY CON NEW.TXT` | makes a file of what you type; end with Ctrl-Z and Return |

```
A>COPY ONE.TXT + TWO.TXT SUB

ONE.TXT
TWO.TXT
      2 files copied
```

If you copy just one file by its name, nothing is printed when it works.

| option | meaning |
| --- | --- |
| `/T` | give the copy today's date and time; normally it keeps the date of the original |
| `/V` | verify what is written, which is slower |
| `/A` | treat it as text: stop at the end-of-file mark (Ctrl-Z) and put one at the end of the copy |
| `/B` | copy everything, whatever is in the file. This is the normal way |

**An existing file is overwritten without a question**, unless it is read-only.

| message | meaning |
| --- | --- |
| `*** File not found` | there is no such file, or it is hidden |
| `File cannot be copied onto itself` | give another name or directory |
| `Read only file` | the target exists and is read-only: see [ATTRIB](#attrib) |
| `Cannot overwrite previous destination file` | you gave several files and one target name. COPY does not join files; use [CONCAT](#concat) |
| `Directory not found` | the target directory does not exist |
| `*** Disk full` | there is no room; the unfinished copy is deleted |

A copy of a read-only or hidden file is an ordinary file. XCOPY does keep a file read-only.

## CONCAT

Joins files into one new file.

```
CONCAT files target [/B] [/V] [/H] [/P]
```

| example | what it does |
| --- | --- |
| `CONCAT *.DOC ALL.TXT` | joins all `.DOC` files into ALL.TXT |
| `CONCAT A3.DOC + A1.DOC NEW.TXT` | joins them in the order you type |
| `CONCAT /B PART1.BIN + PART2.BIN ALL.BIN` | for files that are not text |

```
A>CONCAT *.DOC ALL.TXT

A1.DOC
A2.DOC
A3.DOC
```

**Use `/B` for anything that is not text.** Without it, each file is read only up to its end-of-file mark (Ctrl-Z). `/V` verifies what is
written.

- An existing target is overwritten. Write its name in full, without `*` or `?`.
- `ALL.DOC -- Cannot concatenate destination file`: the target itself matches the files you gave. It is skipped and the rest is joined.
- If one of the files is not found, no target is made.

## TYPE

Shows a text file on the screen.

```
TYPE files [/P] [/B] [/H]
```

```
A>TYPE ONE.TXT + TWO.TXT

ONE.TXT
-------
one

TWO.TXT
-------
two two
```

With one file, only the text is shown. `/P` waits for a key at each full screen; press Ctrl-C there to stop.

TYPE stops at the end-of-file mark and shows control characters as `^A`, `^G` and so on. With `/B` it sends the file to the screen exactly as
it is, which can give a strange screen if it isn't text.

Unlike with `DIR`, you have to give the extension: `TYPE ONE` does not find ONE.TXT.

## DEL

Deletes files. `ERA` and `ERASE` are the same command.

```
DEL files [/H] [/P]
```

| example | what it does |
| --- | --- |
| `DEL ONE.TXT` | deletes one file |
| `DEL *.BAK` | deletes all `.BAK` files, **without asking** |
| `DEL SUB` | asks `Erase all files (Y/N)?`, then empties the directory SUB. The directory itself stays |

- DEL only asks when you delete everything in a directory (`DEL SUB` or `DEL *.*`).
- Nothing is printed when it works.
- `TWO.TXT -- Read only file`: the file is protected and stays. See [ATTRIB](#attrib).
- **Deleted something by mistake?** Run [UNDEL](utilities.md#undel) at once, before anything new is written to the disk.

To remove a directory, use [RD](directories.md#rd).

## REN

Gives files another name. `RENAME` is the same command.

```
REN files name [/P]
```

| example | what it does |
| --- | --- |
| `REN ONE.TXT FIRST.TXT` | ONE.TXT is now FIRST.TXT |
| `REN *.TXT *.OLD` | all `.TXT` files now end in `.OLD` |
| `REN /H HID.TXT NEW.TXT` | for a hidden file: put `/H` before the new name |

- The new name can't have a directory in it: `Invalid filename`. Use [MOVE](#move) for that.
- `FIRST.TXT -- Duplicate filename`: that name is in use, and the file keeps its old one.
- Read-only files can be renamed too.

## MOVE

Moves files to another directory on the same disk.

```
MOVE files [directory] [/H] [/P]
```

| example | what it does |
| --- | --- |
| `MOVE *.TXT \LETTERS` | moves all `.TXT` files to the directory LETTERS |
| `MOVE SUB\THREE.TXT` | moves the file to the current directory |

- **Only within one drive.** To another drive you get `Invalid drive`: copy the file and delete the old one.
- The directory has to exist: `Directory not found`.
- `THREE.TXT -- Duplicate filename`: there is a file of that name already, and nothing is moved or overwritten.

## ATTRIB

Makes files read-only or hidden, or ordinary again.

```
ATTRIB +R|-R|+H|-H files [/H] [/P]
```

| example | what it does |
| --- | --- |
| `ATTRIB +R TWO.TXT` | protects the file: it can't be deleted or overwritten |
| `ATTRIB -R TWO.TXT` | takes the protection away |
| `ATTRIB +H TWO.TXT` | hides the file from `DIR` and most other commands |
| `ATTRIB -H TWO.TXT /H` | makes it visible again. The `/H` is needed, or the hidden file isn't found |

- `ATTRIB` does not show the attributes; [DIR /H](directories.md#dir) does.
- Set several at once with a blank between them: `-R -H`, not `-RH`.
- For directories, use [ATDIR](directories.md#atdir).

## Differences from the original

`CONCAT *.DOC *.OUT`, a target with a wildcard: ours names the target after the first file it joins, A1.OUT. The original
uses another name. The manual asks for a target without wildcards.

---

## For implementers

The rest of this page is for people who write or test a DOS: how the above was measured, and details a user doesn't need. The marks are
explained in [the overview](README.md#reading-the-pages). The forms of the commands and the options, `/P` and `/V` among them, are `[P]`; what is
printed and done is measured:

| command | recorded sessions |
| --- | --- |
| file specs | `[M [dir](../../tests/recorded2/d2_dir.json), [type](../../tests/recorded2/d2_type.json), [files](../../tests/recorded2/d2_files.json), [dirs](../../tests/recorded2/d2_dirs.json)]` |
| COPY | `[M [copy](../../tests/recorded2/d2_copy.json), [odd3](../../tests/recorded2/d2_odd3.json)]` |
| CONCAT | `[M [concat](../../tests/recorded2/d2_concat.json)]` |
| TYPE | `[M [type](../../tests/recorded2/d2_type.json), [dirp](../../tests/recorded2/d2_dirp.json)]` |
| DEL, REN, ATTRIB | `[M [files](../../tests/recorded2/d2_files.json), [odd3](../../tests/recorded2/d2_odd3.json), [odd6](../../tests/recorded2/d2_odd6.json), [docs](../../tests/recorded2/d2_docs.json)]` |
| MOVE | `[M [files](../../tests/recorded2/d2_files.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)]` |

### File specs

- The manual calls several specs with `+` a "compound" filespec. No spec at all is `*** Missing parameter`; one too many is `*** Too many
  parameters`; an unknown letter after `/` is `*** Invalid option`.
- DIR also takes a name without an extension (`DIR ONE` finds ONE.TXT) and an extension alone (`DIR .TXT`); TYPE does not.

### COPY

- With a wildcard, a `+` or a directory as the source, each name is printed, then the count.
- `COPY ONE.TXT + TWO.TXT SUM.TXT`: ONE.TXT is copied, then the message for each later file, `1 file copied`.
- `COPY ONE.TXT Z:`: `ONE.TXT -- Invalid drive`. `COPY ONE.TXT TWO.TXT THREE.TXT`: `*** Invalid pathname`.
- `COPY EMPTY.TXT EE.TXT` and `COPY NUL N.TXT` make a file of 0 bytes.
- `COPY + ONE.TXT X`: nothing before the `+` means all files. `COPY ONE.TXT +`: `*** Missing parameter`.
- `COPY CON TYPED.TXT`, a line, Ctrl-Z, Return: the line with CR LF, no Ctrl-Z (12 bytes for `typed line`).

`/A`, on `before` Ctrl-Z `after` (12 bytes) and `one` CR LF (5 bytes):

| typed | the copy |
| --- | --- |
| `COPY EOF.TXT EB.TXT` | 12 bytes, all |
| `COPY /A EOF.TXT EA.TXT` | 7: up to the Ctrl-Z, one written after it |
| `COPY EOF.TXT /A EC.TXT` | 6: up to the Ctrl-Z, none added |
| `COPY ONE.TXT ED.TXT/A` | 6: all, and a Ctrl-Z added |

So before the names `/A` counts for both sides; after a name, for that one.

### CONCAT

Text is the default: each file is read up to its Ctrl-Z, and one Ctrl-Z ends the target. The names are printed, without a count.
A1.DOC is `aaa` CR LF Ctrl-Z `hidden` (12 bytes), A2.DOC and A3.DOC are 5 bytes each:

| typed | the target |
| --- | --- |
| `CONCAT *.DOC ALL.TXT` | 5 + 5 + 5 + 1 = 16 bytes |
| `CONCAT *.DOC ALL.DOC` | the same, and the message about the target |
| `CONCAT /B A1.DOC + A2.DOC BIN.TXT` | 12 + 5 = 17 bytes |
| `CONCAT A1.DOC/B + A2.DOC MIX.TXT` | 12 + 5 + 1 = 18: A1 whole |
| `CONCAT A1.DOC + A2.DOC MIXD.TXT/B` | 5 + 5 = 10: no Ctrl-Z at the end |
| `CONCAT A1.DOC + NONE.X ALL3.TXT` | `*** File not found`, and no ALL3.TXT |
| `CONCAT A1.DOC CON` | shown |
| `CONCAT *.DOC *.OUT` | one file, named **ALL3.OUT**: the `*` is not filled from the source. It looks like the name of the target before it `[A]` |
| no target | `*** Missing parameter` |

### TYPE

- After the text comes an empty line if the file ends with a line end.
- A tab goes to the next multiple of 8.
- `/P` waits at 23 lines of 24, with `Press any key to continue `; it may stand before or after the name.

### DEL, REN, ATTRIB

- At `Erase all files (Y/N)? ` one key is enough; any key but Y and N asks again. `DEL *` (the files without an extension) and a list with `+`
  do not ask.
- `/H` after REN's new name is `*** Too many parameters`.
- `ATTRIB TWO.TXT`: `*** Missing parameter`. `+X` and `+R -R`: `*** Invalid attributes`; `+RH` is not taken for two.

### Open

`/P` of COPY, CONCAT, DEL, REN, MOVE and ATTRIB; Ctrl-C in the middle of a copy; copying more than fits in memory; where CONCAT's `*` comes from.
