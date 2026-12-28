<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `REN` / `RENAME` — rename files

`REN` gives files another name. `RENAME` is the same command.

```
REN files newname
```

| example | what it does |
| --- | --- |
| `REN T2.TXT R2.TXT` | T2.TXT is now called R2.TXT |
| `REN *.TMP *.OLD` | every file that ends in `.TMP` now ends in `.OLD` |
| `REN B:T2.TXT R2.TXT` | renames a file on drive B |

Nothing is printed when it works.

| message | meaning |
| --- | --- |
| `Rename error` | there is no such file, or there is already a file with the new name. Nothing is renamed |
| `Invalid drive specification` | there is no such drive |
| `Write protect error writing drive A` | the disk is write-protected |

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `REN T2.TXT R2.TXT` | renamed, nothing printed | `[M]` |
| `RENAME D3.OLD D3.NEW` | the same command | `[M]` `[P]` |
| the new name exists (`REN R2.TXT T1.TXT`) | `Rename error`, nothing renamed | `[M]` |
| no such file | `Rename error` | `[M]` |
| `REN *.TMP *.OLD` | every match renamed | `[M]` `[P]` |
| a drive that is not there on the first name (`REN C:X Y`) | `Invalid drive specification` | [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)] |
| a drive on the new name (`REN X C:Y`, X not on the disk) | `Rename error` | [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)] |
| on a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; `I` answers it once and it is back at `A>`, no `Rename error` (Abort and Retry not tried) | [M [cmd_open_wp.json](../../tests/recorded/cmd_open_wp.json)] |
| `REN B:...` on a two-drive machine (NMS 8255) | works on drive B's disk | [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)] |

### How the reference does it

- `REN C:X Y`: no disk call before `Invalid drive specification`; `REN X C:Y`: the rename call (17h) is made and
  fails, `Rename error` [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)].

### Open

- A wildcard rename where one of the new names already exists partway through: whether the files before it stay
  renamed `[A]`.
- A drive on the new name that differs from the first name's, when the file exists `[A]`.

### Measured on

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250, the same apart from DIR's
layout and the dates shown (compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)), with
Microsoft's COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../evidence/cmd_delren_20261203.out));
[cmd_drive.json](../../tests/recorded/cmd_drive.json) also on the NMS 8255.

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).
