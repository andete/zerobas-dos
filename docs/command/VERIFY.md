<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `VERIFY` — check what is written to disk

`VERIFY ON` asks MSX-DOS to check what it writes to a disk; `VERIFY OFF` stops that.

```
VERIFY ON
VERIFY OFF
```

Nothing is printed, and there is no way to show the current setting. We have not measured whether writing to disk really changes with it.

`Invalid parameter`: only `ON` and `OFF` can follow, and one of them has to.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `VERIFY ON`, `VERIFY OFF` | accepted, nothing printed; the setting is switched on or off | `[M]` |
| `VERIFY` with no argument, or a wrong one (`VERIFY XYZ`) | `Invalid parameter`; the setting is not shown | `[M]` |

What the setting changes: whether writes then behave differently is not measured here `[A]` (see Open).

### How the reference does it

The setting is the BDOS's verify flag: `VERIFY ON` calls function 2Eh with E = 1, `VERIFY OFF` with E = 0, on the
CF-3300 and the VG-8020 + HBD-F1 [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out)].

### Open

- Whether writes behave differently with the flag set: zerobas's measurements on the CF-3300 found them the same
  either way ([phase0-f37d.md](../phase0-f37d.md) background); not measured for MSX-DOS `[A]`.
- Argument parsing: `VERIFY on` (lower case), `VERIFY ONX`, `VERIFY  ON` (two spaces) `[A]`.

### Measured on

Measured on: National CF-3300, Philips VG-8020 + HBD-F1, Philips NMS 8250, the same on all three, with Microsoft's
MSX-DOS 1.03 / COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out); the machines
compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)).

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
