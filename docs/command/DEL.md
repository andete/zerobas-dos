<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DEL` / `ERASE` — delete files

`DEL` deletes files. `ERASE` is the same command.

```
DEL files
```

| example | what it does |
| --- | --- |
| `DEL D1.TMP` | deletes one file |
| `DEL C?.TXT` | deletes every file that matches, **without asking** |
| `DEL *.*` | deletes everything on the disk, after the question `Are you sure (Y/N)?` |
| `DEL B:D1.TMP` | deletes a file on drive B |

Nothing is printed when it works. There is no command to get a deleted file back, so check a name with `*` or `?` first: `DIR C?.TXT` lists what
`DEL C?.TXT` deletes.

- A read-only file is deleted too, without a message.
- Hidden and system files are not deleted, not even by `DEL *.*`.

| message | meaning |
| --- | --- |
| `File not found` | no file matches, or it is a hidden or system file |
| `Invalid drive specification` | there is no such drive |
| `Write protect error writing drive A` | the disk is write-protected. `A` stops; the file is still there |

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `DEL D1.TMP` | deleted, nothing printed | `[M]` |
| `ERASE D2.TMP` | the same command | `[M]` `[P]` |
| `DEL NOSUCH.TMP` | `File not found` | `[M]` |
| `DEL C?.TXT` | deletes every match, no question | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| `DEL *.*` | "Are you sure (Y/N)?"; the key is echoed; `N` deletes nothing; `Y` deletes every file DIR shows (hidden and system files stay); another key: the question again on the next row | `[M]` `[P]` [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| `n` in lower case | taken as `N` (a lower-case `y` not measured) | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| a read-only file (attribute 01h) | deleted, no message | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| a hidden or system file | `File not found` | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; one `A` ends it, and the file is still there afterwards | [M [cmd_open_wp.json](../../tests/recorded/cmd_open_wp.json), [cmd_wpdel.json](../../tests/recorded/cmd_wpdel.json)] |
| a drive that is not there (`DEL C:X`) | `Invalid drive specification` | [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)] |
| `DEL B:...` on a two-drive machine (NMS 8255) | works on drive B's disk | [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)] |

### How the reference does it

- The question's stream: the key is echoed; after `N` nothing more (the prompt's CR LF follows:
  `(Y/N)? N{0D}{0A}A>`), after `Y` a CR LF and the files go, after another key a CR LF and the question again
  `[M]` ([cmd_delren_20261203.out](../../evidence/cmd_delren_20261203.out),
  [cmd_copy2.json](../../tests/recorded/cmd_copy2.json),
 [cmd_open_files.json](../../tests/recorded/cmd_open_files.json); the first run, [cmd_open_files_20261203.out](../../evidence/cmd_open_files_20261203.out)).
- A drive that is not there: `Invalid drive specification` with no disk call
  [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)].

### Open

- Retry and Ignore on a write-protected disk for DEL `[A]`.

### Measured on

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250, the same apart from DIR's
layout and the dates shown (compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)), with
Microsoft's COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../evidence/cmd_delren_20261203.out), script
[cmd_delren.txt](../../probes/dos/runs/cmd_delren.txt)); [cmd_copy2.json](../../tests/recorded/cmd_copy2.json) and
[cmd_drive.json](../../tests/recorded/cmd_drive.json) also on the NMS 8255.

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
