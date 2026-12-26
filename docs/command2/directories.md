<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Directories: DIR, CD, MD, RD, RNDIR, MVDIR, ATDIR

## `DIR` `[M [dir](../../tests/recorded2/d2_dir.json), [dirp](../../tests/recorded2/d2_dirp.json)]`

`DIR [files] [/H] [/W] [/P]` `[P]`

```
 Volume in drive A: has no name
 Directory of A:\SUB

.               <dir>  26-12-01 10:00a
ONE      TXT         5
RO       TXT r      11
 16 bytes in 3 files    322K free
```

- The letters after the name: `h` hidden (only with `/H`), `r` read-only. **A file without a date shows none.**
- The last line gives the bytes in the files shown and the free space, from 1024 bytes on in K, rounded down (`0 bytes free`). `.`, `..` and directories count
  as files there: `1 byte in 2 files`. Nothing found is no error: ` 0 bytes in 0 files`.
- `/W`: names only, `NAME    .EXT` in columns of 16: five at 80 columns, two at 40. Directories are left out.
- **A narrow screen shows less of a file:** the time from 39 columns on, the date from 32, the size from 23, the letters from 14 `[M [odd4](../../tests/recorded2/d2_odd4.json)]`.
- A file with the system attribute is never shown, with `/H` neither, and no other command finds one `[M [odd2](../../tests/recorded2/d2_odd2.json)]`.
- `/P` waits at a full screen with `Press any key to continue `.
- A name without an extension means any extension; `ONE.` means none. `DIR SUB + ONE.TXT` lists both under one heading, SUB's.
- `DIR .` does not list the current directory: it lists files with no extension. `DIR ..` lists the parent.
- The TIME item (12 or 24) and the DATE item set the form of the time and date ([environment](environment.md)).

## `CD`, `CHDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)]`

Without a parameter, or with a drive alone, it shows the directory: `A:\SUB`. With a path it changes that drive's directory, also
if it is not the current drive. A name that is not a directory: `*** Directory not found`.

## `MD`, `MKDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json)]`

`MD SUB\DEEP`. A directory there already: `*** Directory exists`; a file of that name: `*** File exists`; no parent directory:
`*** Directory not found`.

## `RD`, `RMDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json)]`

`RD [/H] [/P] dirs` `[P]`. Empty directories only: `SUB -- Directory not empty`. Several with `+`.

## `RNDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json)]`

`RNDIR [/H] [/P] dirs name` `[P]`: renames. A name in use, by a file too: `NEW -- Duplicate filename`.

## `MVDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json)]`

`MVDIR [/H] [/P] dirs [path]` `[P]`: moves a directory with all in it. Into itself: `NEW -- Invalid directory move`.

## `ATDIR` `[M [dirs](../../tests/recorded2/d2_dirs.json)]`

`ATDIR +H|-H [/H] [/P] dirs`: hidden on and off. **`-H` needs `/H` too**, as the directory is not found otherwise. `+R` is
`*** Invalid attributes`: directories have no read-only.

## Open

`/P` of RD, RNDIR, MVDIR and ATDIR; a full root directory.
