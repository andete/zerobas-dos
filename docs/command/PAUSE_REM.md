<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `PAUSE` and `REM`

`PAUSE` waits for a key, so a batch file can stop until the user is ready. `REM` does nothing: it is a comment line
in a batch file. Both take any text after the command name, which is not printed (a batch file still shows the line itself as it
runs it).

## Usage

`PAUSE [<comment>]`, `REM [<comment>]`

```
A>PAUSE look here
Strike a key when ready
A>REM anything at all
A>
```

(the key pressed is not echoed: COMMAND.COM 1.11 reads it with function 08h; 1.08 read it with 01h and echoed it,
`Strike a key when ready x`) `[M]`

## What happens

| case | what happens | |
| --- | --- | --- |
| `PAUSE look here` | "Strike a key when ready" (the comment is not printed again); any key continues, not echoed (1.08: echoed) | `[M]` |
| Ctrl-C at that prompt (in a batch file) | `^C`, then "Terminate batch file (Y/N)?"; `Y` ends the batch, `N` goes on with the next line ([batch.md](batch.md)) | `[M [cmd_batch.json](../../tests/recorded/cmd_batch.json)]` |
| `REM anything` | nothing | `[M]` |

## Open

- `PAUSE` typed at the prompt (outside a batch file), answered with Ctrl-C `[A]`.

---

Measured on: the National CF-3300, whose screens this page quotes, with Microsoft's MSX-DOS 1.03 / COMMAND.COM 1.08, and
since 2026-12-19 1.11 (D-CMD111; [cmd111_20261219.out](../../evidence/cmd111_20261219.out))
([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out),
[cmd_batch.json](../../tests/recorded/cmd_batch.json)); the first also covers the Philips VG-8020 + HBD-F1 and NMS
8250, the second all four machines (the NMS 8255 too).
