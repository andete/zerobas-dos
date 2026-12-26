<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Files: COPY, CONCAT, TYPE, DEL, REN, MOVE, ATTRIB

## File specs

`[d:][path\]name`. **Several specs joined by `+`** are allowed wherever the manual says "compound" `[P]`: `DIR ONE.TXT + TWO.*`,
`TYPE ONE.TXT + TWO.TXT`, `REN TWO.OLD + THREE.OLD *.TXT`, `RD A + B` `[M [dir](../../tests/recorded2/d2_dir.json), [type](../../tests/recorded2/d2_type.json), [files](../../tests/recorded2/d2_files.json), [dirs](../../tests/recorded2/d2_dirs.json)]`. The name of a directory means
everything in it: `COPY SUB`, `DEL SUB`, `TYPE SUB`. Hidden files are left out unless `/H` is given. No spec at all is
`*** Missing parameter`; one too many is `*** Too many parameters`; an unknown letter after `/` is `*** Invalid option`.

DIR also takes a name without an extension (`DIR ONE` finds ONE.TXT) and an extension alone (`DIR .TXT`); TYPE does not
(`TYPE ONE`: `*** File not found`) `[M [dir](../../tests/recorded2/d2_dir.json), [type](../../tests/recorded2/d2_type.json)]`.

## `COPY` `[M [copy](../../tests/recorded2/d2_copy.json)]`

`COPY [/A] [/B] [/H] [/P] [/T] [/V] source [target]` `[P]`. One file copied prints **nothing**. With a wildcard, a `+` or a
directory as the source, each name is printed, then `      7 files copied`.

| typed | what happens |
| --- | --- |
| `COPY ONE.TXT NEW.TXT` | copied, also over an existing NEW.TXT, without a question; the source's date is kept |
| `COPY ONE.TXT` | `ONE.TXT -- File cannot be copied onto itself` |
| `COPY *.TXT SUB`, `COPY ONE.TXT SUB\` | into the directory |
| `COPY SUB` | everything in SUB, to the current directory |
| `COPY SUB\*.TXT *.CPY` | each under its new name |
| `COPY ONE.TXT + TWO.TXT SUM.TXT` | **does not join**: ONE.TXT is copied, then `SUM.TXT -- Cannot overwrite previous destination file` for each later one, `1 file copied`. Joining is CONCAT's |
| `COPY ONE.TXT RO.TXT` (RO.TXT read-only) | `RO.TXT -- Read only file` |
| a read-only source | copied; the copy is **not** read-only |
| `COPY HID.TXT H2.TXT` (hidden) | `*** File not found`; with `/H` it is copied, and the copy is not hidden |
| `COPY NONE.TXT X` | `*** File not found` |
| `COPY ONE.TXT NOWHERE\X.TXT` | `ONE.TXT -- Directory not found` |
| `COPY ONE.TXT Z:` | `ONE.TXT -- Invalid drive` |
| `COPY ONE.TXT TWO.TXT THREE.TXT` | `*** Invalid pathname` |
| `COPY EMPTY.TXT EE.TXT`, `COPY NUL N.TXT` | a file of 0 bytes |
| `COPY ONE.TXT CON` | shown |
| `COPY + ONE.TXT X`, `COPY ONE.TXT +` | nothing before the `+`: all files; nothing behind it: `*** Missing parameter` `[M [odd3](../../tests/recorded2/d2_odd3.json)]` |
| the disk gets full | `*** Disk full`, and the unfinished copy is deleted `[M [odd3](../../tests/recorded2/d2_odd3.json)]` |
| `COPY CON TYPED.TXT`, a line, Ctrl-Z, Return | the line with CR LF, no Ctrl-Z (12 bytes for `typed line`) |

`/T` gives the copy today's date. `/V` turns verify on for this copy `[P]`; nothing is seen of it.

**`/A`, on `before` Ctrl-Z `after` (12 bytes) and `one` CR LF (5 bytes):**

| typed | the copy |
| --- | --- |
| `COPY EOF.TXT EB.TXT` | 12 bytes, all |
| `COPY /A EOF.TXT EA.TXT` | 7: up to the Ctrl-Z, one written after it |
| `COPY EOF.TXT /A EC.TXT` | 6: up to the Ctrl-Z, none added |
| `COPY ONE.TXT ED.TXT/A` | 6: all, and a Ctrl-Z added |

So before the names `/A` counts for both sides; after a name, for that one.

## `CONCAT` `[M [concat](../../tests/recorded2/d2_concat.json)]`

`CONCAT [/H] [/P] [/B] [/V] source target` `[P]`: joins the files that the source names into one. Text is the default:
each file is read up to its Ctrl-Z, and one Ctrl-Z ends the target. The names are printed, without a count.

A1.DOC is `aaa` CR LF Ctrl-Z `hidden` (12 bytes), A2.DOC and A3.DOC are 5 bytes each:

| typed | the target |
| --- | --- |
| `CONCAT *.DOC ALL.TXT` | 5 + 5 + 5 + 1 = 16 bytes |
| `CONCAT *.DOC ALL.DOC` | the same, and `ALL.DOC -- Cannot concatenate destination file`: the target matches the source, and is skipped |
| `CONCAT A3.DOC + A2.DOC + A1.DOC ORD.TXT` | in the order typed |
| `CONCAT /B A1.DOC + A2.DOC BIN.TXT` | 12 + 5 = 17 bytes |
| `CONCAT A1.DOC/B + A2.DOC MIX.TXT` | 12 + 5 + 1 = 18: A1 whole |
| `CONCAT A1.DOC + A2.DOC MIXD.TXT/B` | 5 + 5 = 10: no Ctrl-Z at the end |
| `CONCAT A1.DOC + NONE.X ALL3.TXT` | `*** File not found`, and no ALL3.TXT |
| `CONCAT A1.DOC CON` | shown |
| `CONCAT *.DOC *.OUT` | one file, named **ALL3.OUT**: the `*` is not filled from the source. It looks like the name of the target before it `[A]`. **Ours names it A1.OUT, after the first source**; the manual asks for a target without wildcards |
| no target | `*** Missing parameter` |

## `TYPE` `[M [type](../../tests/recorded2/d2_type.json), [dirp](../../tests/recorded2/d2_dirp.json)]`

`TYPE [/H] [/P] [/B] file` `[P]`. The text up to the Ctrl-Z, then an empty line if the file ends with a line end. Several files
(a wildcard, a `+`, a directory) each get their name and `-------` above them.

- **A control character is shown as `^` and a letter** (`x^Ay^Gz`), a tab goes to the next multiple of 8. `/B` sends every byte
  as it is, and does not stop at the Ctrl-Z.
- `/P` waits at a full screen (23 lines of 24) with `Press any key to continue `; it may stand before or after the name.
  Ctrl-C there ends the command.

## `DEL`, `ERA`, `ERASE` `[M [files](../../tests/recorded2/d2_files.json)]`

`DEL [/H] [/P] files` `[P]`.

- `DEL SUB` and `DEL SUB\*.*` ask `Erase all files (Y/N)? `; one key is enough, any key but Y and N asks again. `DEL *.TXT` does
  not ask, nor does `DEL *` (the files without an extension) or a list with `+` `[M [odd3](../../tests/recorded2/d2_odd3.json), [odd6](../../tests/recorded2/d2_odd6.json)]`.
- `DEL SUB` empties the directory and leaves it.
- A read-only file: `TWO.TXT -- Read only file`. A hidden one: `*** File not found`.

## `REN`, `RENAME` `[M [files](../../tests/recorded2/d2_files.json)]`

`REN [/H] [/P] files name` `[P]`. Wildcards work on both sides (`RENAME *.TXT *.OLD`), read-only files are renamed too. A name in
use: `FIRST.TXT -- Duplicate filename`. A path in the new name: `TWO.TXT -- Invalid filename`. `/H` after the new name is
`*** Too many parameters`.

## `MOVE` `[M [files](../../tests/recorded2/d2_files.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)]`

`MOVE [/H] [/P] files [path]` `[P]`: to another directory **of the same drive**; without a path, to the current one. To another
drive: `ONE.TXT -- Invalid drive`. `FIRST.OLD -- Directory not found`, `THREE.TXT -- Duplicate filename` as expected. Nothing is
printed when it works.

## `ATTRIB` `[M [files](../../tests/recorded2/d2_files.json)]`

`ATTRIB +R|-R|+H|-H [/H] [/P] files`: read-only and hidden, on and off; several at once (`ATTRIB -R -H TWO.TXT/H`). It does **not**
show attributes: `ATTRIB TWO.TXT` is `*** Missing parameter`; DIR shows them. `+X` and
`+R -R`: `*** Invalid attributes`; `+RH` is not taken for two `[M [odd3](../../tests/recorded2/d2_odd3.json)]`.

## Open

`/P` of COPY, CONCAT, DEL, REN, MOVE and ATTRIB; Ctrl-C in the middle of a copy; copying more than fits in
memory; where CONCAT's `*` comes from.
