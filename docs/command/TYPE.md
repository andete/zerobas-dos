<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `TYPE` — show a file's contents

`TYPE <file>` prints a text file on the screen, up to its first Ctrl-Z.

## Usage

```
A>TYPE <file>
```

| typed at `A>` | what you see | |
| --- | --- | --- |
| `TYPE T1.TXT` (`HELLO`, `WORLD`) | `HELLO` / `WORLD`, then `A>` | `[M]` |
| `TYPE B1.DAT` (`AB`, Ctrl-Z, `CD`) | `AB` | `[M]` |
| `TYPE NOSUCH.TXT` | `File not found` | `[M]` |

## What happens

| case | what happens | |
| --- | --- | --- |
| `TYPE T1.TXT` | the text, line by line | `[M]` |
| a file with Ctrl-Z inside (`AB`, Ctrl-Z, `CD`) | stops at the Ctrl-Z: `AB` | `[M]` |
| `TYPE NOSUCH.TXT`, `TYPE` with no name | `File not found` | `[M]` |
| `TYPE T?.TXT` (a wildcard over T1.TXT and T2.TXT) | the FIRST matching file in directory order: T1.TXT `[M [cmd_type.json](../../tests/recorded/cmd_type.json)]` | `[M]` |
| `TYPE A:T2.TXT` | a drive prefix | `[M]` |
| `TYPE T1` | no default extension: `File not found` | `[M]` |
| a drive that is not there (`TYPE C:X`) | `Invalid drive specification` | `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]` |
| `TYPE NUL` | shows nothing (an empty row before the next prompt: below) | `[M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)]` |
| Ctrl-C while the file is opened | `^C`, back at the prompt ([phase0-surface.md](../phase0-surface.md) sessions) | `[M]` |
| Ctrl-C while a long file is shown | the output stops at once (a 400-line file: after its first few lines), `^C`, back at the prompt | `[M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)]` |

The text shown is the file's own content: it is checked exactly against Microsoft's, not as presentation. After it
COMMAND.COM 1.11 always ends the row (CR LF), even when the file ended with one or showed nothing: a file whose last
line ends with CR LF leaves an empty row before the next prompt ([shell.md](../interface/shell.md) item 4).

**Control characters** `[M [cmd_open_misc_20261203.out](../../evidence/cmd_open_misc_20261203.out)]`. A tab moves
to the next multiple of 8 (`A<tab>B` shows `A       B`; `12345678<tab>9` puts 9 at column 17); BEL and DEL show
nothing; Ctrl-A makes the next character a graphic one (the screen's text shows no `D` after it) -- the console's own
handling, the same on the three machines.

## Implementation notes

For implementers: how the reference does it, as measured.

- With no name, TYPE still calls FOPEN (with the blank name; it fails: `File not found`), after setting the DMA
  `[M [cmd_type.json](../../tests/recorded/cmd_type.json)]`.
- A drive that is not there: `Invalid drive specification` with no disk call
  `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]`.
- How it reads `[M [type_read_20261217.out](../../evidence/type_read_20261217.out)]`: SETDTA `$0100`, FOPEN of the
  FCB at `$005C`, then one random block read (27h) of `C200h` bytes -- `$0100` up to `$C2FF`, the area of COPY's buffer and one byte more (COPY's ends at `$C2FE`) --
  and every character of it printed (CONOUT, until a Ctrl-Z), then the next read. A 60,001-byte file takes two reads
  (49,664 and 10,337 bytes). No disk read comes between the characters of one buffer, so a Ctrl-C typed while a
  file is shown is taken; one typed while the disk ROM reads can be lost
  ([m1_ctrlc_w_20261215.out](../../evidence/m1_ctrlc_w_20261215.out)).
  zerobas-dos: the same; before 2026-12-17 ours read 128 bytes at a time.

## Open

- Ctrl-S in the middle of a long output `[A]`.
- `TYPE T?.TXT`: T1.TXT is both first in the directory and first alphabetically in the run, so "the first in directory
  order" is not yet told apart from "the alphabetically first"; a disk with T2.TXT before T1.TXT would separate them `[A]`.

---

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250, the same apart from DIR's
layout and the dates shown (compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)), with
Microsoft's COMMAND.COM 1.08 ([cmd_type_20261203.out](../../evidence/cmd_type_20261203.out), script
[cmd_type.txt](../../probes/dos/runs/cmd_type.txt)); [cmd_type.json](../../tests/recorded/cmd_type.json) and
[cmd_drive.json](../../tests/recorded/cmd_drive.json) also on the NMS 8255.
