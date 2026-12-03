<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DEL` / `ERASE` — delete files

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 the same apart from DIR's layout and the dates shown ([compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../scratchpad/cmd_delren_20261203.out), script
> [cmd_delren.txt](../../probes/dos/runs/cmd_delren.txt)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `DEL D1.TMP` | deleted, nothing printed | `[M]` |
| `ERASE D2.TMP` | the same command | `[M]` `[P]` |
| `DEL NOSUCH.TMP` | `File not found` | `[M]` |
| `DEL *.*` | "Are you sure (Y/N)?"; `N` deletes nothing | `[M]` `[P]` |

## Open

- `DEL *.*` answered `Y`, and other answers; wildcards other than `*.*`; read-only files `[A]`.
