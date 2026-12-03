<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `MODE` — set the screen width

> **Spec:** DRAFT 1 (2026-12-03). CF-3300, COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `MODE 32`, `MODE 40` | accepted, back at the prompt | `[M]` |
| `MODE 80` (an MSX1), `MODE` with no number | `Invalid parameter` | `[M]` |

## Open

- The screen state afterwards (screen mode, width, cleared?), widths between 1 and 40, MSX2's 80 columns `[A]`.
