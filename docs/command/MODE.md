<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `MODE` — set the screen width

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250; COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out),
> [cmd_width_20261203.out](../../scratchpad/cmd_width_20261203.out), [cmd_width2_20261203.out](../../scratchpad/cmd_width2_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `MODE 29`-`MODE 39`, `MODE 40` | accepted; the line width is the number given (the CF-3300 itself starts at 29); DATE's year shows two digits up to 29, four from 30 ([DATE.md](DATE.md)) `[M]` | `[M]` |
| `MODE 32`, `MODE 40`, `MODE 33`-`MODE 39` | accepted, back at the prompt; the new width shows in the next output (e.g. `DIR`'s layout, [DIR.md](DIR.md)) | `[M]` |
| `MODE 20`, `MODE 1` | accepted: the text that follows wraps at that width (at 1, one character per line) `[M [cmd_open_misc_20261203.out](../../scratchpad/cmd_open_misc_20261203.out)]` | `[M]` |
| `MODE 0`, `MODE 41`, `MODE 80`, `MODE` with no number | `Invalid parameter`, on the MSX2 (NMS 8250) as on the MSX1 machines | `[M]` |

### What it does `[M [m2_slice4_20261216.out](../../scratchpad/m2_slice4_20261216.out)]`

No `$0005` call: `MODE n` with n up to 32 writes the width into LINL32 (`$F3AF`) and calls INIT32 (`$006F`, SCREEN 1);
above 32 into LINL40 (`$F3AE`) and INITXT (`$006C`, SCREEN 0) -- both through page 0's CALSLT, so the screen is
cleared and LINLEN follows. The CF-3300 runs DOS in SCREEN 1 at 29 columns (LINL40 39, LINL32 29, LINLEN 29, SCRMOD
1): `MODE 32` keeps SCREEN 1 at 32, `MODE 40` goes to SCREEN 0 at 40; the same calls on the VG-8020 + HBD-F1.

## Open

- The screen state afterwards (screen mode, width, cleared?), widths below 32; whether COMMAND.COM 1.08 has any way to 80 columns on an MSX2 `[A]`.
