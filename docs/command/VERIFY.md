<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `VERIFY` — write verification on or off

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 the same apart from DIR's layout and the dates shown ([compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `VERIFY ON`, `VERIFY OFF` | accepted, nothing printed | `[M]` |
| `VERIFY` alone, `VERIFY XYZ` | `Invalid parameter` (no display of the state) | `[M]` |

The setting is the BDOS's verify flag (function 2Eh, E = 1 for ON, 0 for OFF `[M [m2_slice4_20261216.out](../../scratchpad/m2_slice4_20261216.out)]`); writes behave the same either way on the CF-3300 (zerobas's
measurements, [phase0-f37d.md](../phase0-f37d.md) background) `[A]`.
