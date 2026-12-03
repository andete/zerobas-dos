<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DATE` — show or set the date

> **Spec:** DRAFT 1 (2026-12-03). CF-3300 (no clock), COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out), script
> [cmd_misc.txt](../../probes/dos/runs/cmd_misc.txt)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `DATE` | "Current date is Sun 84-01-01" / "Enter new date:"; Enter alone keeps the date | `[M]` |
| `DATE 85-02-03` | sets it: the next `DATE` shows "Sun 85-02-03" (the weekday computed) | `[M]` |
| `DATE 13-13-13`, `DATE 2-3-85` | "Invalid date" and "Enter new date:" again; Enter keeps the old date | `[M]` |

The input's order follows the machine's date format (`$F30E`): on the CF-3300 YY-MM-DD, so the Handbook's
`<month>-<day>-<year>` example is refused there `[M]` `[P]`. The date stamps files written afterwards
([COPY.md](COPY.md)).

## Open

- The accepted separators and ranges (years 80-99 / 2000+?, two- or four-digit years) on each date format `[A]`.
