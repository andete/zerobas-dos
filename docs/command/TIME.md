<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `TIME` — show or set the time

> **Spec:** DRAFT 1 (2026-12-03). CF-3300 (no clock), COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `TIME` | "Current time is 12:00:00.00a" / "Enter new time:"; Enter keeps it | `[M]` |
| `TIME 12:34:56`, `TIME 7` | accepted; on the CF-3300 (no clock) the next `TIME` still shows 12:00:00.00a | `[M]` `[P]` |
| `TIME 25:00` | "Invalid time" and "Enter new time:" again | `[M]` |

## Open

- On a machine with a clock (MSX2): what is kept and shown `[A]`.
