<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `PAUSE` and `REM`

Two commands for [batch files](batch.md).

## PAUSE

Waits until you press a key.

```
PAUSE [text]
```

```
A>PAUSE look here
Strike a key when ready
```

In a batch file the line itself is shown as it runs, so the text can tell the user what to do: `PAUSE Put the other disk in`.
Ctrl-C instead of a key asks whether to [stop the batch file](batch.md#stopping-a-batch-file).

## REM

Does nothing: the rest of the line is a remark.

```
REM [text]
```

In a batch file the line is shown as it runs, like every other line.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `PAUSE look here` | "Strike a key when ready" (the comment is not printed again); any key continues, not echoed (1.08: echoed) | `[M]` |
| Ctrl-C at that prompt (in a batch file) | `^C`, then "Terminate batch file (Y/N)?"; `Y` ends the batch, `N` goes on with the next line ([batch.md](batch.md)) | [M [cmd_batch.json](../../tests/recorded/cmd_batch.json)] |
| `REM anything` | nothing | `[M]` |

### Open

- `PAUSE` typed at the prompt (outside a batch file), answered with Ctrl-C `[A]`.

### Measured on

Measured on: the National CF-3300, whose screens this page quotes, with Microsoft's MSX-DOS 1.03 / COMMAND.COM 1.08, and
since 2026-12-19 1.11 (D-CMD111; [cmd111_20261219.out](../../evidence/cmd111_20261219.out))
([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out),
[cmd_batch.json](../../tests/recorded/cmd_batch.json)); the first also covers the Philips VG-8020 + HBD-F1 and NMS
8250, the second all four machines (the NMS 8255 too).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
