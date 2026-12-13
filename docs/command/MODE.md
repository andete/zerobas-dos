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

## Open

- The screen state afterwards (screen mode, width, cleared?), widths below 32; whether COMMAND.COM 1.08 has any way to 80 columns on an MSX2 `[A]`.
