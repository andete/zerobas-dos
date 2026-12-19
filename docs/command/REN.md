<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `REN` / `RENAME` — rename files

`REN old new` gives a file a new name; `RENAME` is the same command. With wildcards it renames every file that
matches.

## Usage

```
A>REN <file spec> <new name>
A>RENAME <file spec> <new name>
```

| typed at `A>` | what you see | |
| --- | --- | --- |
| `REN T2.TXT R2.TXT` | nothing: T2.TXT is now R2.TXT | `[M]` |
| `REN *.TMP *.OLD` | nothing: every `.TMP` file now ends in `.OLD` | `[M]` |
| `REN R2.TXT T1.TXT` (T1.TXT exists) | `Rename error` | `[M]` |

## What happens

| case | what happens | |
| --- | --- | --- |
| `REN T2.TXT R2.TXT` | renamed, nothing printed | `[M]` |
| `RENAME D3.OLD D3.NEW` | the same command | `[M]` `[P]` |
| the new name exists (`REN R2.TXT T1.TXT`) | `Rename error`, nothing renamed | `[M]` |
| no such file | `Rename error` | `[M]` |
| `REN *.TMP *.OLD` | every match renamed | `[M]` `[P]` |
| a drive that is not there on the first name (`REN C:X Y`) | `Invalid drive specification` | `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]` |
| a drive on the new name (`REN X C:Y`, X not on the disk) | `Rename error` | `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]` |
| on a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; `I` answers it once and it is back at `A>`, no `Rename error` (Abort and Retry not tried) | `[M [cmd_open_wp.json](../../tests/recorded/cmd_open_wp.json)]` |
| `REN B:...` on a two-drive machine (NMS 8255) | works on drive B's disk | `[M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)]` |

## Implementation notes

For implementers: how the reference does it, as measured.

- `REN C:X Y`: no disk call before `Invalid drive specification`; `REN X C:Y`: the rename call (17h) is made and
  fails, `Rename error` `[M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]`.

## Open

- A wildcard rename where one of the new names already exists partway through: whether the files before it stay
  renamed `[A]`.
- A drive on the new name that differs from the first name's, when the file exists `[A]`.

---

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250, the same apart from DIR's
layout and the dates shown (compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)), with
Microsoft's COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../evidence/cmd_delren_20261203.out));
[cmd_drive.json](../../tests/recorded/cmd_drive.json) also on the NMS 8255.
