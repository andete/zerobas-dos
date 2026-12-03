<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `REN` / `RENAME` — rename files

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 the same apart from DIR's layout and the dates shown ([compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../scratchpad/cmd_delren_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `REN T2.TXT R2.TXT` | renamed, nothing printed | `[M]` |
| `RENAME D3.OLD D3.NEW` | the same command | `[M]` `[P]` |
| the new name exists (`REN R2.TXT T1.TXT`) | `Rename error`, nothing renamed | `[M]` |
| no such file | `Rename error` | `[M]` |
| `REN *.TMP *.OLD` | every match renamed | `[M]` `[P]` |
