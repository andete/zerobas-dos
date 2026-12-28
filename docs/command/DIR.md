<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DIR` — list the files on a disk

`DIR` shows which files are on a disk, how large they are, and how much room is left.

```
DIR [files] [/W] [/P]
```

`[ ]` is a part you can leave out.

| example | what it lists |
| --- | --- |
| `DIR` | all files on the disk |
| `DIR B:` | all files on the disk in drive B |
| `DIR *.TXT` | all files that end in `.TXT`; `DIR .TXT` does the same |
| `DIR T1` | all files called T1, whatever their extension |
| `DIR A:T?.TXT` | `?` stands for any one character: T1.TXT, T2.TXT |
| `DIR *.` | the files without an extension |
| `DIR /W` | names only, in columns |
| `DIR /P` | waits for a key each time the screen is full |

```
A>DIR *.TXT
SDR      TXT    3000  4-14-03  8:57p
T1       TXT      15
T2       TXT       9
README   TXT     687  8-16-99  2:01p
       4 files   371712 bytes free
```

After the name come the size in bytes, the date and the time.

- A file that was saved without a date shows none.
- On a screen narrower than 36 columns the time is left out. [MODE](MODE.md) sets the width.
- The order of the date (month or year first) is the machine's own.
- Hidden and system files are not listed.
- Ctrl-C stops a long listing.

`File not found`: no file matches.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `DIR T1.TXT` | one line: name, extension, size, date (`T1 TXT 15` -- no date shown when the entry's date is 0); then `1 file` and `<n> bytes free` | `[M]` |
| `DIR *.TXT`, `DIR .TXT` | the same files; `N files` | `[M]` |
| `DIR T1` | as `DIR T1.*` | `[M]` `[P]` |
| `DIR NOEXT.`, `DIR T1.`, `DIR .`, `DIR *.` | a dot with nothing after it is an empty extension: `NOEXT.` lists the file `NOEXT`, `T1.` finds nothing (there is only `T1.TXT`), `.` and `*.` list the files without an extension, on all four machines ([cmd_dir.json](../../tests/recorded/cmd_dir.json), [dir_noext_20261219.out](../../evidence/dir_noext_20261219.out)). zerobas-dos: the same; until 2026-12-19 our DIR took `T1.` as `T1` ([zb_f349b9a91_20261219.out](../../evidence/zb_f349b9a91_20261219.out)) | `[M]` |
| `DIR A:T?.TXT` | a drive prefix and `?` wildcards | `[M]` |
| `DIR /W` | names only, two per row (at width 32 and at 40); the count and free space after | `[M]` |
| `DIR T*.TXT /W` | a switch after the name | `[M]` |
| `DIR /P` | stops when the screen is full with "Strike a key when ready"; any key continues | `[M]` |
| no match | `File not found` | `[M]` |
| `DIR B:...` on a one-drive machine | "Insert diskette for drive B: / and strike a key when ready"; after a key the listing of the same disk; the next access to A: asks for A's disk the same way | `[M]` |
| `DIR B:` on a two-drive machine (NMS 8255) | the listing of drive B's own disk, no prompt [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)] | `[M]` |
| Ctrl-C during the listing | `^C`, back at the prompt | `[M]` |
| a row exactly the line width (the CF-3300's 29-column rows with a date) | no empty row after it: the cursor wraps by itself; COMMAND.COM 1.11 then moves it up again (`ESC A`) and ends the row with CR LF, back where it was (1.08 wrote nothing there; an empty row after each such file would scroll the screen twice as fast: DIR /P then shows half the files above its pause) | [M [m2_dirp_20261215.out](../../evidence/m2_dirp_20261215.out), [cmd111_20261219.out](../../evidence/cmd111_20261219.out)] |

The files, their order (directory order), sizes and dates, the count and the free bytes were the same on all four
machines ([cmd_dir.json](../../tests/recorded/cmd_dir.json)); the listing's columns and the date's form differ with the screen width and the machine, as below `[M]`.

#### The layout follows the screen width, not the machine

| screen width (`MODE n`) | file line | count line | |
| --- | --- | --- | --- |
| 29 (the CF-3300's start), 32, 33 | name, extension, size, date | `N files` on one line, `<n> bytes free` on the next | `[M]` |
| 34, 35 | name, extension, size, date | `N files   <n> bytes free` on one line | `[M]` |
| 36 and up (36-40 measured) | name, extension, size, date, **time** (`h:mm` + `a`/`p`, e.g. ` 8:57p`) | one line | `[M]` |
| 1-21 | name and extension; the size only at widths 20, 21, 10 and 11 (see How the reference does it) | `N files` and `<n> bytes free` on separate lines | `[M]` |

The same widths gave the same layout on the three machines measured (CF-3300, VG-8020 + HBD-F1, NMS 8250). The machines differ only in the width they start at:
the CF-3300 starts at 29 (its 32-cell screen with the BIOS's margin; no time column, split count line -- `MODE 32`
sets 32, which lays out the same), the VG-8020 + HBD-F1 and the NMS 8250 at 36 or more `[M]` (the exact start width
is the machine's, not COMMAND.COM's: COMMAND.COM reads it at start, [MODE.md](MODE.md#how-the-reference-does-it) `[M]`).

The date's form follows the machine's date format (0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY; [DATE.md](DATE.md)):

| machine | date format | date shown | |
| --- | --- | --- | --- |
| CF-3300 | 0 | `03-04-14` (YY-MM-DD, zero-padded) | `[M]` |
| VG-8020 + HBD-F1, NMS 8250 | 1 | ` 4-14-03` (month space-padded, MM-DD-YY) | `[M]` |

A file whose date is 0 shows no date (and no time) on all three `[M]`. A file whose time is 0 shows its date and no
time (`C1       TXT      16  1-01-84`: a file written on the VG-8020 + HBD-F1, no clock; the stream of cmd_copy2)
`[M]`.

Hidden and system files are not listed, not counted, and not found by TYPE, COPY or DEL; a read-only file is listed
[M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)]. The volume label is not listed
either (How the reference does it) `[M]`.

### How the reference does it

The date's form follows the system cell `$F30E`. The attributes above: hidden 02h, system 04h, read-only 01h, volume
label 08h.

**The size column at narrow widths** [M [m2_dirnarrow_20261216.out](../../evidence/m2_dirnarrow_20261216.out),
cmd_open_misc]: after the 12-character name and extension, the size is shown only when the cursor is not at the
start of a row and at least 8 columns are left on its row -- widths 21, 20, 11 and 10 show it, 19 down to 13, 12 (the
name ends a row exactly) and 9 down to 1 do not (CF-3300, the NMS 8250 in cmd_open_misc). The line is then ended by
the row rule above; the count's line (below width 34) is ended by CR LF always, even at a row's start (width 1).

**The hidden entries: bit 7 of the drive byte.** DIR searches with **bit 7 of the FCB's drive byte set** (`80h`, or
`80h` + the drive), which makes SFIRST / SNEXT return every entry -- the volume label, hidden and system files too --
and passes over each entry whose attribute has 02h, 04h or 08h, with no output (the label's attribute is 28h). So on
a disk with a label, a bare `DIR` calls SFIRST (the label), then SNEXT for the first file it shows; a hidden file
between two listed ones costs an SNEXT. Measured on disks of ours (a label, a hidden, a system, a read-only file):
Microsoft's DIR and DIR /W, its FCB recorded at the SFIRST call [M
[m2_volfcb_20261216.out](../../evidence/m2_volfcb_20261216.out), [m2_sfattr_20261216.out](../../evidence/m2_sfattr_20261216.out)].
Attributes 10h (a directory) and combinations of 02h / 04h / 08h were not tried.
zerobas-dos: ours passes over any entry with one of the three bits.

### Open

- `DIR /W` at 80 columns (MSX2 `MODE 80`) `[A]`.
- The layout at widths 22-28, 30 and 31 (29, 32-40 and 1-21 are measured) `[A]`.
- Whether a date is shown after the size at widths 1-21 (the file measured there had none) `[A]`.
- Date format 2 (DD-MM-YY): no machine measured has it `[A]`.
- An entry with attribute 10h, or 02h / 04h / 08h together (see How the reference does it) `[A]`.

### Measured on

Measured on: National CF-3300, Philips VG-8020 + HBD-F1 and Philips NMS 8250, with Microsoft's MSX-DOS 1.03 /
COMMAND.COM 1.08 ([cmd_dir_20261203.out](../../evidence/cmd_dir_20261203.out), script
[cmd_dir.txt](../../probes/dos/runs/cmd_dir.txt); the layout against the screen width:
[cmd_width_20261203.out](../../evidence/cmd_width_20261203.out), [cmd_width2_20261203.out](../../evidence/cmd_width2_20261203.out);
the machines compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)); the NMS 8255 for
drive B.

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
