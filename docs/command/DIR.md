<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DIR` — list the files on a disk

> **Spec:** DRAFT 1 (2026-12-03). Measured on the National CF-3300 under Microsoft's COMMAND.COM 1.08 / MSXDOS.SYS 1.03
> ([cmd_dir_20261203.out](../../scratchpad/cmd_dir_20261203.out), script [cmd_dir.txt](../../probes/dos/runs/cmd_dir.txt)); the VG-8020 + HBD-F1 and
> the NMS 8250 ran the same script, not yet compared step by step.

## Summary

`DIR` lists the files that match a name, one per line with size and date, then the number of files and the free
space. `DIR /W` lists names only, several per line; `/P` stops after each screenful. Short forms fill in the rest of
the name: `DIR T1` means `T1.*`, `DIR .TXT` means `*.TXT`, `DIR` alone `*.*`.

## Specification

Form `[P]`: `DIR [<file spec>] [/W] [/P]` (MSX2 Technical Handbook ch.3 2.2).

| case | what happens | |
| --- | --- | --- |
| `DIR T1.TXT` | one line: name, extension, size, date (`T1 TXT 15` -- no date shown when the entry's date is 0); then `1 file` and `<n> bytes free` | `[M]` |
| `DIR *.TXT`, `DIR .TXT` | the same files; `N files` | `[M]` |
| `DIR T1` | as `DIR T1.*` | `[M]` `[P]` |
| `DIR A:T?.TXT` | a drive prefix and `?` wildcards | `[M]` |
| `DIR /W` | names only, two per row on the 32-column screen; the count and free space after | `[M]` |
| `DIR T*.TXT /W` | a switch after the name | `[M]` |
| `DIR /P` | stops when the screen is full with "Strike a key when ready"; any key continues | `[M]` |
| no match | `File not found` | `[M]` |
| `DIR B:...` on a one-drive machine | "Insert diskette for drive B: / and strike a key when ready"; after a key the listing of the same disk; the next access to A: asks for A's disk the same way | `[M]` |
| Ctrl-C during the listing | `^C`, back at the prompt | `[M]` |

The listing's columns and the date's form are presentation (ruling 2026-12-02); the files, their order (directory
order), sizes and dates, the count and the free bytes are the result. The date's form follows `$F30E` (0 YY-MM-DD, 1
M-DD-YY, 2 DD-MM-YY; [phase0-surface.md](../phase0-surface.md)); MSX2 machines also show a time column `[A]`.

## Open

- The time column on MSX2 machines, and what decides it `[A]`.
- Hidden or system attributes in the listing `[A]`.
