<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `COPY` — copy and concatenate files

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250; COMMAND.COM 1.08
> ([cmd_copy_20261203.out](../../scratchpad/cmd_copy_20261203.out), script [cmd_copy.txt](../../probes/dos/runs/cmd_copy.txt); compared step by step:
> [compare_20261203.out](../../scratchpad/compare_20261203.out)); the files afterwards are read from the disk image.

## Summary

`COPY a b` copies a file; `COPY a+b c` joins files; `/A` treats a file as text (it ends at the first Ctrl-Z), `/B`
as binary. Wildcards copy several files at once. `CON` and `NUL` work as file names.

## Specification

Forms `[P]`: `COPY <file spec> [<destination>]`, `+` to concatenate, `/A` and `/B` per file or for the whole command
(MSX2 Technical Handbook ch.3 2.2).

| case | result on screen | the file(s) afterwards | |
| --- | --- | --- | --- |
| `COPY T1.TXT C1.TXT` | `1 file copied` | C1 = T1's bytes; **T1's date and time kept**; attribute 00h | `[M]` |
| `COPY T2.TXT C1.TXT` (target exists) | `1 file copied` | C1 replaced by T2's bytes | `[M]` |
| `COPY T1.TXT` (no target), `COPY T1.TXT T1.TXT` | `1 file copied` | T1 rewritten onto itself, same bytes; its attribute becomes 00h | `[M]` |
| `COPY T1.TXT+T2.TXT C2.TXT` | `1 file copied` | 15 + 9 − 1 = 23 bytes: T1's Ctrl-Z dropped (text by default); **today's date** | `[M]` |
| `COPY /B T1.TXT+B1.DAT C3.DAT` | `1 file copied` | 15 + 5 = 20 bytes: nothing dropped | `[M]` |
| `COPY B1.DAT/A C4.DAT` | `1 file copied` | `AB` + Ctrl-Z (3 bytes): read up to the Ctrl-Z, one written after it | `[M]` |
| `COPY B1.DAT C5.DAT` | `1 file copied` | all 5 bytes, the Ctrl-Z inside kept (one file: binary) | `[M]` |
| `COPY T*.TXT *.BAK` | `2 files copied` | T1.BAK, T2.BAK, **today's date** | `[M]` |
| `COPY NOSUCH.TXT X.TXT` | `File not found` | nothing | `[M]` |
| `COPY T1.TXT NUL` | `1 file copied` | nothing written | `[M]` |
| `COPY T1.TXT CON` | the text, then `1 file copied` | | `[M]` |
| `COPY CON C6.TXT`, `ABC`, Ctrl-Z | `1 file copied` | `ABC` CR LF Ctrl-Z (6 bytes), today's date | `[M]` |

"Today's date" is the DOS date with time 0 on the two machines with no clock (`0821h` = 1984-01-01, the cold-start
date), and the clock's date **and time** on the NMS 8250 (`5D83h` = 2026-12-03, times `7058h`... rising in step) `[M]`.
Every file's bytes were identical on the three machines `[M]`.

### More cases `[M [cmd_open_files_20261203.out](../../scratchpad/cmd_open_files_20261203.out)]`

| command | result |
| --- | --- |
| `COPY T1.* C7.*` (wildcards, one file to one) | the name is listed, `1 file copied`; **T1's date kept** |
| `COPY T?.TXT C9.TXT` (two files, a fixed target) | **concatenated** (8 + 9 − 1 = 16 bytes), `1 file copied`, today's date (the NMS 8250: its clock's) |
| `COPY T1.TXT NUL` / `CON` | `1 file copied`; CON shows the text |
| a hidden or system file as the source | `File not found` |
| onto a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; R asks again, I goes on to the next write (asked again), **A is followed by a second question** (a second A ends it); nothing is written `[M [cmd_open_wp_20261203.out](../../scratchpad/cmd_open_wp_20261203.out)]` |

So "date kept" is one source file to one target file; several source files into one fixed name concatenate and take
today's date `[M]`.

### Two drives `[M [cmd_twodrive_20261213.out](../../scratchpad/cmd_twodrive_20261213.out)]`

On the NMS 8255 (two drives) `COPY T1.TXT B:` and `COPY B1.TXT A:` copy between the two disks, `1 file copied`, no
prompt; REN and DEL with `B:` work on drive B's disk.

### Devices `[M [cmd_more_20261213.out](../../scratchpad/cmd_more_20261213.out)]`

| command | result |
| --- | --- |
| `COPY T1.TXT PRN`, `COPY T1.TXT LST` (no printer) | waits for the printer; **CTRL+STOP** ends it with `^C` (a typed Ctrl-C does not) |
| `COPY T1.TXT AUX` | `1 file copied` at once |
| `COPY NUL T9.TXT` | `1 file copied`, but **no T9.TXT exists afterwards** |
| `COPY T1.TXT NUL` / `CON` | `1 file copied`; CON shows the text (above) |

## Open

- Copying to `B:` on a one-drive machine (the swap prompts), a full disk; why `COPY NUL T9.TXT` leaves no file `[A]`.
