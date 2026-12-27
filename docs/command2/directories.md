<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Directories

| command | what it is for |
| --- | --- |
| [DIR](#dir) | list the files in a directory |
| [CD](#cd), also `CHDIR` | go to another directory, or show where you are |
| [MD](#md), also `MKDIR` | make a directory |
| [RD](#rd), also `RMDIR` | remove an empty directory |
| [RNDIR](#rndir) | give a directory another name |
| [MVDIR](#mvdir) | move a directory with everything in it |
| [ATDIR](#atdir) | hide a directory |

A disk can have directories in directories, written with a `\` between them: `\GAMES\MAPS`. A path that starts with `\` begins at the top
of the disk, the *root directory*; any other path begins where you are now. `..` is the directory above. In the lines that show how to type a
command, `[ ]` is a part you can leave out.

To list or copy a whole tree of directories, see [XDIR and XCOPY](utilities.md).

Two options work with most of these commands: `/H` includes hidden files or directories, `/P` waits for a key when the screen is full.
CD and MD don't have them.

## DIR

Lists the files in a directory.

```
DIR [files] [/W] [/P] [/H]
```

| example | what it lists |
| --- | --- |
| `DIR` | everything in the current directory |
| `DIR SUB` | everything in the directory SUB |
| `DIR *.BAK` | all files that end in `.BAK` |
| `DIR ONE` | files called ONE, whatever their extension |
| `DIR /W` | names only, in columns |
| `DIR /P` | waits for a key at each full screen |
| `DIR /H` | hidden files too |

```
A>DIR NEW /H

 Volume in drive A: has no name
 Directory of A:\NEW

.               <dir>  26-12-01 10:00a
..              <dir>  26-12-01 10:00a
DEEP            <dir>  26-12-01 10:00a
ONE      TXT         5
SECOND       h  <dir>  26-12-01 10:01a
 5 bytes in 5 files     328K free
```

- After the name: `r` is a read-only file, `h` a hidden file or directory. Then the size, the date and the time.
- A file that was saved without a date shows none.
- The last line counts `.`, `..` and directories as files too.
- `DIR /W` leaves directories out.
- On a narrow screen the time, the date and the size are left out as needed. [MODE 80](system.md#mode) shows everything.
- Nothing found is not an error: ` 0 bytes in 0 files`.

How the date and time look is set with [DATE and TIME](environment.md#the-items) in the environment.

## CD

Goes to another directory, or shows where you are. `CHDIR` is the same command.

```
CD [d:][path]
```

| example | what it does |
| --- | --- |
| `CD` | shows the current directory: `A:\SUB` |
| `CD SUB` | goes to SUB |
| `CD ..` | goes up one directory |
| `CD \` | goes to the root directory |
| `CD B:\GAMES` | changes the directory of drive B. You stay on the drive you are on; type `B:` to go there |

`*** Directory not found`: there is no such directory.

To see the directory in the prompt all the time, type `SET PROMPT ON`.

## MD

Makes a directory. `MKDIR` is the same command.

```
MD [d:]path
```

`MD GAMES` makes GAMES in the current directory, `MD GAMES\MAPS` makes MAPS inside it.

| message | meaning |
| --- | --- |
| `*** Directory exists` | it is there already |
| `*** File exists` | a file has that name |
| `*** Directory not found` | the directory it should go in does not exist: make that one first |

## RD

Removes directories that are empty. `RMDIR` is the same command.

```
RD directories [/H] [/P]
```

`RD OLD` removes one directory, `RD OLD + OLDER` two.

`SUB -- Directory not empty`: delete or move what is in it first. [DIR /H](#dir) shows whether there are hidden files in it.

A directory you removed by mistake can be brought back with [UNDEL](utilities.md#undel).

## RNDIR

Gives a directory another name.

```
RNDIR directories name [/P]
```

`RNDIR SUB NEW` renames SUB to NEW. `Duplicate filename` means that the name is in use, by a directory or a file. For a hidden directory, put `/H`
before the new name.

## MVDIR

Moves a directory, with everything in it, into another directory.

```
MVDIR directories [path] [/H] [/P]
```

`MVDIR MAPS GAMES` puts MAPS into GAMES. Without a path it moves to the current directory.

`Invalid directory move`: a directory can't be moved into itself.

## ATDIR

Hides a directory, or makes it visible again.

```
ATDIR +H|-H directories [/H] [/P]
```

| example | what it does |
| --- | --- |
| `ATDIR +H SECRET` | hides it from `DIR` |
| `ATDIR -H SECRET /H` | makes it visible again. The `/H` is needed, or the hidden directory isn't found |

Directories can't be made read-only: `*** Invalid attributes`.

---

## For implementers

The rest of this page is for people who write or test a DOS. The marks are explained in [the overview](README.md#reading-the-pages). The forms of
the commands and the options are `[P]`; what is printed and done is measured:

| command | recorded sessions |
| --- | --- |
| DIR | `[M [dir](../../tests/recorded2/d2_dir.json), [dirp](../../tests/recorded2/d2_dirp.json), [odd2](../../tests/recorded2/d2_odd2.json), [odd4](../../tests/recorded2/d2_odd4.json)]` |
| CD | `[M [dirs](../../tests/recorded2/d2_dirs.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)]` |
| MD, RD, RNDIR, MVDIR, ATDIR | `[M [dirs](../../tests/recorded2/d2_dirs.json), [docs](../../tests/recorded2/d2_docs.json)]` |

### DIR

- The free space, and the bytes from 1024 on, are in K, rounded down.
- `/W`: `NAME    .EXT` in columns of 16: five at 80 columns, two at 40.
- **A narrow screen shows less of a file:** the time from 39 columns on, the date from 32, the size from 23, the letters from 14.
- A file with the system attribute is never shown, with `/H` neither, and no other command finds one.
- A name without an extension means any extension; `ONE.` means none. `DIR SUB + ONE.TXT` lists both under one heading, SUB's.
- `DIR .` does not list the current directory: it lists files with no extension. `DIR ..` lists the parent.
- `/P` waits with `Press any key to continue `.

### The others

- `CD A:` shows that drive's directory. A name that is a file gives `*** Directory not found`.
- RNDIR into a name in use: `NEW -- Duplicate filename`. MVDIR into itself: `NEW -- Invalid directory move`.

### Open

`/P` of RD, RNDIR, MVDIR and ATDIR; a full root directory.
