<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `TYPE` — show a file's contents

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 the same apart from DIR's layout and the dates shown ([compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_type_20261203.out](../../scratchpad/cmd_type_20261203.out), script
> [cmd_type.txt](../../probes/dos/runs/cmd_type.txt)).

## Summary

`TYPE <file>` prints a text file on the screen, up to its first Ctrl-Z.

## Specification

| case | what happens | |
| --- | --- | --- |
| `TYPE T1.TXT` | the text, line by line | `[M]` |
| a file with Ctrl-Z inside (`AB`, Ctrl-Z, `CD`) | stops at the Ctrl-Z: `AB` | `[M]` |
| `TYPE NOSUCH.TXT`, `TYPE` with no name | `File not found` | `[M]` |
| `TYPE T?.TXT` (a wildcard over T1.TXT and T2.TXT) | the FIRST matching file in directory order: T1.TXT `[M [cmd_type.json](../../tests/recorded/cmd_type.json)]` | `[M]` |
| `TYPE A:T2.TXT` | a drive prefix | `[M]` |
| `TYPE T1` | no default extension: `File not found` | `[M]` |
| Ctrl-C while the file is opened | `^C`, back at the prompt ([phase0-surface.md](../phase0-surface.md) sessions) | `[M]` |

The text shown is file content: exact (ruling 2026-12-02).

### Control characters `[M [cmd_open_misc_20261203.out](../../scratchpad/cmd_open_misc_20261203.out)]`

A tab moves to the next multiple of 8 (`A<tab>B` shows `A       B`; `12345678<tab>9` puts 9 at column 17); BEL and DEL
show nothing; Ctrl-A makes the next character a graphic one (the screen's text shows no `D` after it) -- the console's
own handling, the same on the three machines.

Ctrl-C while a long file is shown stops the output at once (a 400-line file: after its first few lines), `^C`, back
at the prompt; `TYPE NUL` shows nothing `[M [cmd_more_20261213.out](../../scratchpad/cmd_more_20261213.out)]`.

With no name, TYPE still calls FOPEN (with the blank name; it fails: `File not found`), after setting the DMA
(the calls of cmd_type). A drive that is not there: `Invalid drive specification`, no call (cmd_drive).

## Open

- Ctrl-S in the middle of a long output `[A]`.
