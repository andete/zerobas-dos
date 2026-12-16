<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `VERIFY` — write verification on or off

`VERIFY ON` and `VERIFY OFF` switch DOS's write-verify setting. Nothing is printed; there is no way to show the
current setting.

## Usage

`VERIFY ON` or `VERIFY OFF`

```
A>VERIFY ON
A>VERIFY
Invalid parameter
A>VERIFY XYZ
Invalid parameter
```

`[M]` on the National CF-3300 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out)).

## What happens

| case | what happens | |
| --- | --- | --- |
| `VERIFY ON`, `VERIFY OFF` | accepted, nothing printed; the setting is switched on or off | `[M]` |
| `VERIFY` with no argument, or a wrong one (`VERIFY XYZ`) | `Invalid parameter`; the setting is not shown | `[M]` |

What the setting changes: whether writes then behave differently is not measured here `[A]` (see Open).

## Implementation notes

For implementers: how the reference does it, as measured.

The setting is the BDOS's verify flag: `VERIFY ON` calls function 2Eh with E = 1, `VERIFY OFF` with E = 0, on the
CF-3300 and the VG-8020 + HBD-F1 `[M [m2_slice4_20261216.out](../../scratchpad/m2_slice4_20261216.out)]`.

## Open

- Whether writes behave differently with the flag set: zerobas's measurements on the CF-3300 found them the same
  either way ([phase0-f37d.md](../phase0-f37d.md) background); not measured for MSX-DOS `[A]`.
- Argument parsing: `VERIFY on` (lower case), `VERIFY ONX`, `VERIFY  ON` (two spaces) `[A]`.

---

Measured on: National CF-3300, Philips VG-8020 + HBD-F1, Philips NMS 8250, the same on all three, with Microsoft's
MSX-DOS 1.03 / COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out); the machines
compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)).
