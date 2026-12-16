<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DIR` — list the files on a disk

> **Spec:** DRAFT 2 (2026-12-03). Measured on the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250
> under Microsoft's COMMAND.COM 1.08 / MSXDOS.SYS 1.03 ([cmd_dir_20261203.out](../../scratchpad/cmd_dir_20261203.out), script
> [cmd_dir.txt](../../probes/dos/runs/cmd_dir.txt); the layout against the screen width:
> [cmd_width_20261203.out](../../scratchpad/cmd_width_20261203.out), [cmd_width2_20261203.out](../../scratchpad/cmd_width2_20261203.out);
> the machines compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)).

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
| `DIR /W` | names only, two per row (at width 32 and at 40); the count and free space after | `[M]` |
| `DIR T*.TXT /W` | a switch after the name | `[M]` |
| `DIR /P` | stops when the screen is full with "Strike a key when ready"; any key continues | `[M]` |
| no match | `File not found` | `[M]` |
| `DIR B:...` on a one-drive machine | "Insert diskette for drive B: / and strike a key when ready"; after a key the listing of the same disk; the next access to A: asks for A's disk the same way | `[M]` |
| `DIR B:` on a two-drive machine (NMS 8255) | the listing of drive B's own disk, no prompt `[M [cmd_twodrive_20261213.out](../../scratchpad/cmd_twodrive_20261213.out)]` | `[M]` |
| Ctrl-C during the listing | `^C`, back at the prompt | `[M]` |
| a row exactly the line width (the CF-3300's 29-column rows with a date) | no empty row after it: the cursor wraps by itself, and a row is ended only when the cursor is not at the start of one (an empty row after each such file scrolls the screen twice as fast: DIR /P then shows half the files above its pause) | `[M [m2_dirp_20261215.out](../../scratchpad/m2_dirp_20261215.out)]` |

The listing's columns and the date's form are presentation (ruling 2026-12-02); the files, their order (directory
order), sizes and dates, the count and the free bytes are the result. The files, order, sizes, dates, count and free
bytes were the same on all three machines `[M]`.

### The layout follows the screen width, not the machine

| screen width (`MODE n`) | file line | count line | |
| --- | --- | --- | --- |
| 32, 33 | name, extension, size, date | `N files` on one line, `<n> bytes free` on the next | `[M]` |
| 34, 35 | name, extension, size, date | `N files   <n> bytes free` on one line | `[M]` |
| 36 and up (36-40 measured) | name, extension, size, date, **time** (`h:mm` + `a`/`p`, e.g. ` 8:57p`) | one line | `[M]` |

The same widths gave the same layout on all three machines. The machines differ only in the width they start at:
the CF-3300 starts at 29 (its 32-cell screen with the BIOS's margin; no time column, split count line -- `MODE 32` sets 32, which lays out the same), the VG-8020 + HBD-F1 and the NMS 8250 at 36 or more `[M]` (corrected 2026-12-13)
(the exact start width is the machine's, not COMMAND.COM's `[P]`).

**The size column at narrow widths** `[M [m2_dirnarrow_20261216.out](../../scratchpad/m2_dirnarrow_20261216.out),
cmd_open_misc]`: after the 12-character name and extension, the size is shown only when the cursor is not at the
start of a row and at least 8 columns are left on its row -- widths 21, 20, 11 and 10 show it, 19 down to 13, 12 (the
name ends a row exactly) and 9 down to 1 do not (CF-3300, the NMS 8250 in cmd_open_misc). The line is then ended by
the row rule above; the count's line (below width 34) is ended by CR LF always, even at a row's start (width 1).
Whether a date is shown after a size at these widths is not measured (the file had none) `[A]`.

The date's form follows `$F30E` (0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY; [phase0-surface.md](../phase0-surface.md)):

| machine | `$F30E` | date shown | |
| --- | --- | --- | --- |
| CF-3300 | 0 | `03-04-14` (YY-MM-DD, zero-padded) | `[M]` |
| VG-8020 + HBD-F1, NMS 8250 | 1 | ` 4-14-03` (month space-padded, MM-DD-YY) | `[M]` |

An entry whose date word is 0 shows no date (and no time) on all three `[M]`. An entry whose time word is 0 shows its
date and no time (`C1       TXT      16  1-01-84`: a file written on the VG-8020 + HBD-F1, no clock; the stream of
cmd_copy2, 2026-12-15) `[M]`.

Hidden (02h) and system (04h) files are not listed, not counted, and not found by TYPE, COPY or DEL; a read-only file
(01h) is listed `[M [cmd_open_files_20261203.out](../../scratchpad/cmd_open_files_20261203.out)]`.

How DIR gets there (its calls): it searches with **bit 7 of the FCB's drive byte set** (`80h`, or `80h` + the drive),
which makes SFIRST / SNEXT return every entry -- the volume label, hidden and system files too -- and passes over
each entry whose attribute has 02h, 04h or 08h, with no output (the label's attribute is 28h). So on a disk with a
label, a bare `DIR` calls SFIRST (the label), then SNEXT for the first file it shows; a hidden file between two
listed ones costs an SNEXT. Measured on disks of ours (a label, a hidden, a system, a read-only file): Microsoft's
DIR and DIR /W, its FCB recorded at the SFIRST call (ruling 2026-12-16) `[M
[m2_volfcb_20261216.out](../../scratchpad/m2_volfcb_20261216.out), [m2_sfattr_20261216.out](../../scratchpad/m2_sfattr_20261216.out)]`.
Attributes 10h (a directory) and combinations of 02h / 04h / 08h were not tried: ours passes over any entry with
one of the three bits `[A]`.

## Open

- `DIR /W` at 80 columns (MSX2 `MODE 80`); widths 22-31, and the date at widths below 32 `[A]`.
- Date format 2 (DD-MM-YY): no machine measured has it `[A]`.
- An entry with attribute 10h, or 02h / 04h / 08h together (see above) `[A]`.
