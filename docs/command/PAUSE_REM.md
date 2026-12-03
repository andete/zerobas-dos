<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `PAUSE` and `REM`

> **Spec:** DRAFT 1 (2026-12-03). CF-3300, COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out),
> [cmd_batch_20261203.out](../../scratchpad/cmd_batch_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `PAUSE look here` | "Strike a key when ready" (the comment is not printed again); any key continues | `[M]` |
| Ctrl-C at that prompt (in a batch file) | `^C`, then "Terminate batch file (Y/N)?"; `Y` ends the batch, `N` goes on with the next line ([batch.md](batch.md)) | `[M]` |
| `REM anything` | nothing | `[M]` |
