<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 (compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_batch_20261203.out](../../scratchpad/cmd_batch_20261203.out), script
> [cmd_batch.txt](../../probes/dos/runs/cmd_batch.txt)); the state COMMAND.COM keeps is in
> [phase0-surface.md](../phase0-surface.md) and [shell.md](../interface/shell.md) (`$D619`, `$D61B`-`$D6D4`).

## Specification

| case | what happens | |
| --- | --- | --- |
| each line | shown after the prompt (`A>REM ...`), then run | `[M]` |
| `%0`-`%9` | `%0` the batch file's name, `%1`... the arguments (`%9` the ninth); `%%` gives `%` | `[M]` |
| a batch file naming another | the other runs; control does not come back: N1 (`TYPE T1.TXT`, `N2`, `TYPE T2.TXT`) never reaches its last line | `[P]` `[M [cmd_more_20261213.out](../../scratchpad/cmd_more_20261213.out)]` |
| Ctrl-C at PAUSE | `^C`, "Terminate batch file (Y/N)?" on a new row; `Y` ends it. After `Y` or `N` the key is echoed and nothing more -- the prompt's own CR LF follows (`(Y/N)? Y{0D}{0A}A>`); after another key a CR LF, then the question (the stream of cmd_batch and cmd_open_files). The question is MSXDOS.SYS's, not COMMAND.COM's ([shell.md](../interface/shell.md)); lower-case `y` and `n` work as `Y` and `N` | `[M]` `[M [m1_brkreg_20261215.out](../../scratchpad/m1_brkreg_20261215.out)]` |
| ... answered `N` | the batch goes on with the line after `PAUSE` (`TYPE T1.TXT` ran, then `A>`) | `[M]` (VG-8020 + HBD-F1, NMS 8250; the CF-3300 run's Ctrl-C came too early to land) |
| another key at "Terminate batch file (Y/N)?" | echoed, the question again `[M [cmd_open_files_20261203.out](../../scratchpad/cmd_open_files_20261203.out)]` | `[M]` |
| `%5` with fewer arguments | empty | `[M]` |
| `%%` / `%` before a non-digit (`[%]`) | `%` / both characters dropped (`[%]` → `[`) | `[M]` |
| AUTOEXEC.BAT | run at a cold start in place of the date prompt | `[P]` `[M]` (the probes start that way) |

## Open

- Ctrl-C during a command inside a batch; a `%` at the line's end `[A]`.
