<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DEL` / `ERASE` — delete files

> **Spec:** DRAFT 2 (2026-12-03). CF-3300, VG-8020 + HBD-F1, NMS 8250 the same apart from DIR's layout and the dates shown ([compare_20261203.out](../../scratchpad/compare_20261203.out)); COMMAND.COM 1.08 ([cmd_delren_20261203.out](../../scratchpad/cmd_delren_20261203.out), script
> [cmd_delren.txt](../../probes/dos/runs/cmd_delren.txt)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `DEL D1.TMP` | deleted, nothing printed | `[M]` |
| `ERASE D2.TMP` | the same command | `[M]` `[P]` |
| `DEL NOSUCH.TMP` | `File not found` | `[M]` |
| `DEL *.*` | "Are you sure (Y/N)?"; `N` deletes nothing | `[M]` `[P]` |

### More cases `[M [cmd_open_files_20261203.out](../../scratchpad/cmd_open_files_20261203.out)]`

| case | |
| --- | --- |
| `DEL C?.TXT` | deletes every match, no question (VG-8020 + HBD-F1; the CF-3300's run typed it too early) |
| `DEL *.*` | "Are you sure (Y/N)?"; another key is echoed and the question asked again; `N` deletes nothing; `Y` deletes every file DIR shows (hidden and system files stay) |
| a read-only file (attribute 01h) | deleted, no message |
| a hidden or system file | `File not found` |
| `n` in lower case | taken as `N` (a lower-case `y` not measured) `[M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)]` |
| a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; one `A` ends it `[M [cmd_open_wp_20261203.out](../../scratchpad/cmd_open_wp_20261203.out)]` |

The question's key is echoed; after `N` nothing more (the prompt's CR LF follows: `(Y/N)? N{0D}{0A}A>`), after `Y`
a CR LF and the files go, after another key a CR LF and the question again (the stream of cmd_delren, cmd_copy2,
cmd_open_files). A drive that is not there: `Invalid drive specification`, no call (cmd_drive).

## Open

- Retry and Ignore on a write-protected disk for DEL `[A]`.

