<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The command line — prompt, drives, unknown commands

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 (compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out),
> [args_20261203.out](../../scratchpad/args_20261203.out)); what programs receive is in [phase0-surface.md](../phase0-surface.md) (contract C).

## Specification

| case | what happens | |
| --- | --- | --- |
| cold start, no AUTOEXEC.BAT, no clock (CF-3300, VG-8020 + HBD-F1) | the banner, then "Current date is ..." / "Enter new date:" ([DATE.md](DATE.md)), then `A>` | `[M]` |
| cold start, no AUTOEXEC.BAT, clock (NMS 8250) | the banner, then `A>` straight away: no date prompt | `[M]` |
| a line longer than the screen width | wraps (the CF-3300's 32 columns wrap "Not ready error reading drive A" before the `A`) | `[M]` |
| a name that is neither an internal command nor a .COM / .BAT file | `Bad command or file name` | `[M]` |
| `B:` | the prompt becomes `B>`; the first disk access on B: of a one-drive machine asks "Insert diskette for drive B: / and strike a key when ready" | `[M]` |
| `A:` again | prompt `A>`; the next access asks for A's disk the same way | `[M]` |
| a drive prefix on a program's name (`A:ARGS`), a leading space | accepted | `[M]` |
