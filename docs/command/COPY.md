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

### The cases our first COPY had guessed `[M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)]`

The same on the four references (2026-12-15):

| command | result |
| --- | --- |
| `COPY E0.TXT E1.TXT` (E0 empty) | `1 file copied`; **no E1.TXT**: a target nothing was read for is not made (as `COPY NUL E2.TXT`) |
| `COPY T1.TXT CON.TXT`, `COPY T1.TXT NUL.XYZ` | the devices CON and NUL: the extension is not looked at |
| `COPY T1.TXT C1.TXT/A` (a switch on the target only) | T1 read binary (all 15 bytes), a Ctrl-Z added: 16 bytes; **today's date** |
| `COPY B1.DAT/A C2.DAT/B` | `AB` (2 bytes): read up to the Ctrl-Z, none added; today's date |
| `COPY /A B1.DAT C3.DAT` | `AB` + Ctrl-Z (3 bytes); today's date |
| `COPY T1.TXT+T2.TXT *.CAT` (`+` into a wildcard target) | **gathered into T1.CAT** (23 bytes, text), `1 file copied`: the target named by the pattern over the first source |
| `COPY T1.TXT+NOSUCH.TXT C4.TXT` | `File not found`; no C4.TXT |
| `COPY /B MSXBUNSE.ROM+MSXBUNSE.ROM BIG.DAT` | 65,536 bytes |
| `COPY BIG.DAT BIG2.DAT` (64 KB, one file) | 65,536 bytes, **BIG's date and time kept** |
| `COPY BIG2.DAT` (64 KB onto itself) | `1 file copied`, **49,618 bytes left**: what one buffer held (below) |
| `DEL *.*` answered `n` | taken as `N` (DEL.md) |

So the date and time are kept when one file is read **and written** binary to one target.

### How it runs: the calls `[M [m2_copycalls_20261215.out](../../scratchpad/m2_copycalls_20261215.out)]`

The BDOS calls of each form (the function and DE at `$0005`, the interface crossing only; NMS 8250). Each disk call
takes a disk access, so their number is the command's timing: a clock stamp, and which typed-ahead keys survive
([m2_typeahead_20261215.out](../../scratchpad/m2_typeahead_20261215.out): keys typed during a copy are partly lost,
the same under either COMMAND.COM, which ones being timing).

1. **Read first, all of it.** For each source: SETDTA, SFIRST (`$005C` holds the source, parsed again for each
   `+` source); then for each match: (the name shown, when one to one from wildcards) FOPEN on the entry the search
   returned, SETDTA to the buffer, one random block read (27h) of as much as fits; then, only if the name has
   wildcards, SETDTA and SNEXT. A name without wildcards gets one SFIRST and no SNEXT. A device (CON, NUL) goes the
   same way: SFIRST finds it.
2. **The buffer** runs from `$0100` to `$C2FE`. Each target takes a 45-byte header there (its FCB; at `$0100` first),
   its bytes after it: gathered, one header and every source's bytes (BIG: the second source at `$812D` = `$012D` +
   32,768); one to one, a header and the bytes per file (T1.TXT's 15 bytes at `$012D`, T2.BAK's header at `$013C`,
   its bytes at `$0169`). One file can so hold 49,618 bytes.
3. **Then the targets**, in order: FMAKE, SETDTA, one random block write (26h), FCLOSE. Nothing read: no FMAKE;
   nothing more to write for one already made: no call at all. A kept date and time are set at **every** close, not
   only the last: BIG2.DAT copied onto itself, closed after its first buffer only, keeps BIG's.
4. **A full buffer**: the targets so far written as in 3, each closed; then the source is opened again (FOPEN) and
   read on into the buffer from its start, and the target opened again (FOPEN, not FMAKE), written, closed -- for
   every buffer. A file copied onto itself is cut there: reopened after the first write, the source has the new,
   shorter size, and the next read gives nothing.
5. After the count, at the prompt, SELDSK with E = FFh (open: what it is for `[A]`), then CURDRV.

### A drive that is not there `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]`

Every name's drive -- each source's and the target's -- is checked first, against the number of drives the prompt's
SELDSK FFh answered: one not there and nothing is searched or opened; `Invalid drive specification` and the count
on the same row: `Invalid drive specification       0 files copied`. The first such COPY in cmd_drive (`COPY C:X Y`,
the first COPY after programs ran) also makes an FOPEN of the buffer's FCB at `$0100` and says `Write error` before
the count; the same command later does not. Read as Microsoft's COPY acting on what the buffer at `$0100` held from
before `[A]`: not reproduced by ours, and reported by the comparator as a difference.

## Open

- Copying to `B:` on a one-drive machine (the swap prompts), a full disk `[A]`. (Why `COPY NUL T9.TXT` leaves no
  file: nothing is read, so the target is never made -- cmd_copy2, m2_copycalls.)
- Text-mode details at the buffer's edge: a Ctrl-Z added when the buffer is exactly full; `/A` with an empty file `[A]`.
