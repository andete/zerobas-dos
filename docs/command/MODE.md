<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `MODE` — set the screen width

`MODE` sets how many characters fit on a line, and clears the screen.

```
MODE width
```

| example | what it does |
| --- | --- |
| `MODE 40` | 40 columns, the most an MSX1 can show |
| `MODE 80` | 80 columns, on an MSX2 |
| `MODE 32` | 32 columns, with larger spacing (SCREEN 1) |

Any width from 1 up to the maximum works. From 36 columns [DIR](DIR.md) shows the time of a file as well.

`Invalid parameter`: no number, 0, or more than the machine can show.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `MODE 29` to `MODE 40` | accepted, back at the prompt; the line width is the number given (the CF-3300 itself starts at 29); the new width shows in the next output (e.g. `DIR`'s layout, [DIR.md](DIR.md)); DATE's year shows two digits at 29, four from 30 ([DATE.md](DATE.md)) | `[M]` |
| `MODE 1` to `MODE 21` | accepted: the text that follows wraps at that width (at 1, one character per line) [M [cmd_open_misc_20261203.out](../../evidence/cmd_open_misc_20261203.out), [m2_dirnarrow_20261216.out](../../evidence/m2_dirnarrow_20261216.out)] | `[M]` |
| `MODE 41` to `MODE 80` | on the MSX2 (NMS 8250, 8255): accepted, SCREEN 0 at that width (80 columns: the screen read 80 wide); on the MSX1 machines `Invalid parameter`. (1.08: `Invalid parameter` on the MSX2 too) | [M [cmd111_20261219.out](../../evidence/cmd111_20261219.out), cmd_misc, cmd_open_misc] |
| `MODE 0`, `MODE` with no number, above 80 | `Invalid parameter` | `[M]` |

`MODE 22` to `MODE 28` and `MODE 33` to `MODE 39` are taken on all four machines, and DIR's layout follows the width
(count and bytes free on separate lines up to 33, on one line from 34) [M [cmd_mode2.json](../../tests/recorded/cmd_mode2.json)].

At 32 columns and below the screen is SCREEN 1, at 40 SCREEN 0 (traced for `MODE 20`, `MODE 32` and `MODE 40`; 33 to 39
not traced, see Open); either way it is cleared `[M]`.

### How the reference does it

#### What it does [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out)]

No `$0005` call: `MODE n` with n up to 32 writes the width into LINL32 (`$F3AF`) and calls INIT32 (`$006F`, SCREEN 1);
above 32 into LINL40 (`$F3AE`) and INITXT (`$006C`, SCREEN 0) -- both through page 0's CALSLT, so the screen is
cleared and LINLEN follows. The CF-3300 runs DOS in SCREEN 1 at 29 columns (LINL40 39, LINL32 29, LINLEN 29, SCRMOD
1): `MODE 32` keeps SCREEN 1 at 32, `MODE 40` goes to SCREEN 0 at 40; the same calls on the VG-8020 + HBD-F1.
Traced: `MODE 32`, `MODE 20`, `MODE 40`. 41 to 80 on an MSX2 (1.11) go the SCREEN 0 way as well: the screen comes
back that wide. How 1.11 tells an MSX2 is not measured (it is Microsoft's code); ours reads the main ROM's MSX
version byte at `$002D` (0: MSX1; MSX2 Technical Handbook ch.2), with no `$0005` call either way.

### Open

- Whether `MODE 33` to `MODE 39` take the SCREEN 0 path as `MODE 40` does (the threshold is traced only at 32 and 40;
  33 to 39 are taken and DIR follows their width, [cmd_mode2.json](../../tests/recorded/cmd_mode2.json)) `[A]`.
- `MODE 81` and above on an MSX2 under 1.11: ours says `Invalid parameter`; not measured `[A]`.
- `MODE 276`: whether a number above 255 wraps (to 20) or is refused `[A]`.
- `MODE 32X` (trailing characters) and `MODE  32` (two spaces) `[A]`.

### Measured on

Measured on: National CF-3300, Philips VG-8020 + HBD-F1, Philips NMS 8250, with Microsoft's MSX-DOS 1.03 /
COMMAND.COM 1.08, and since 2026-12-19 1.11 (D-CMD111) ([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out),
[cmd_width_20261203.out](../../evidence/cmd_width_20261203.out), [cmd_width2_20261203.out](../../evidence/cmd_width2_20261203.out)).

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).
