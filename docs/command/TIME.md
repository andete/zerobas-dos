<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `TIME` — show or set the time

> **Spec:** DRAFT 2 (2026-12-03). CF-3300 and VG-8020 + HBD-F1 (no clock), NMS 8250 (clock); COMMAND.COM 1.08
> ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out); compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `TIME` | "Current time is 12:00:00.00a" / "Enter new time:"; Enter keeps it | `[M]` |
| `TIME 12:34:56`, `TIME 7` | accepted; with no clock (CF-3300, VG-8020 + HBD-F1) the next `TIME` still shows 12:00:00.00a | `[M]` `[P]` |
| NMS 8250 (clock) | `TIME` shows the clock's time, e.g. ` 2:04:55.00p` (12-hour, hour space-padded, `a`/`p`); after `TIME 7`, a later `TIME` showed ` 7:01:00.00a`: the time was set and the clock runs on | `[M]` |
| `TIME 25:00` | "Invalid time" and "Enter new time:" again | `[M]` |

## Open

- `TIME 7` then ` 7:01:00.00a`: whether a minute of emulated time passed or the input set the minutes; seconds and hundredths after setting `[A]`.
- Whether `TIME` writes the clock chip `[A]`.
