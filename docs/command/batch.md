<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files

> **Spec:** DRAFT 1 (2026-12-03). CF-3300, COMMAND.COM 1.08 ([cmd_batch_20261203.out](../../scratchpad/cmd_batch_20261203.out), script
> [cmd_batch.txt](../../probes/dos/runs/cmd_batch.txt)); the state COMMAND.COM keeps is in
> [phase0-surface.md](../phase0-surface.md) (`$D619`, `$D61B`-`$D658`).

## Specification

| case | what happens | |
| --- | --- | --- |
| each line | shown after the prompt (`A>REM ...`), then run | `[M]` |
| `%0`-`%9` | `%0` the batch file's name, `%1`... the arguments (`%9` the ninth); `%%` gives `%` | `[M]` |
| a batch file naming another | the other runs; control does not come back (published) | `[P]` / `[A]` (measured run ambiguous) |
| Ctrl-C at PAUSE | `^C`, "Terminate batch file (Y/N)?"; `Y` ends it | `[M]` |
| AUTOEXEC.BAT | run at a cold start in place of the date prompt | `[P]` `[M]` (the probes start that way) |

## Open

- `N` at "Terminate batch file (Y/N)?" (the run's Ctrl-C did not land), a lone `%`, a missing argument `[A]`.
