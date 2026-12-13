<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# COMMAND.COM — the commands

One page per internal command, each the user documentation and the specification at once (as zerobas's pages; the
method: [spec-method.md](../spec-method.md)). Everything is measured black-box on Microsoft's COMMAND.COM 1.08 /
MSXDOS.SYS 1.03, or cited from the MSX2 Technical Handbook (ch.3); open points are marked `[A]`.

| page | state |
| --- | --- |
| [The command line](command-line.md): prompt, drives, unknown commands | DRAFT 2 |
| [Batch files](batch.md) | DRAFT 2 |
| [COPY](COPY.md) | DRAFT 2 |
| [DATE](DATE.md) | DRAFT 2 |
| [DEL / ERASE](DEL.md) | DRAFT 2 |
| [DIR](DIR.md) | DRAFT 2 |
| [MODE](MODE.md) | DRAFT 2 |
| [PAUSE and REM](PAUSE_REM.md) | DRAFT 2 |
| [REN / RENAME](REN.md) | DRAFT 2 |
| [TIME](TIME.md) | DRAFT 2 |
| [TYPE](TYPE.md) | DRAFT 2 |
| [VERIFY](VERIFY.md) | DRAFT 2 |
| [BASIC](BASIC.md) | DRAFT 1 |
| [Messages](messages.md): the catalogue of message classes (C12) | DRAFT 1 |
| [FORMAT](FORMAT.md) | DRAFT 1 |

Every script ran on three machines: the National CF-3300 (MSX1, date format 0, 32 columns at start), the Philips
VG-8020 + HBD-F1 (MSX1, date format 1, wider at start) and the Philips NMS 8250 (MSX2, date format 1, clock). The
runs are compared step by step with [session_compare.py](../../probes/dos/session_compare.py)
([compare_20261203.out](../../scratchpad/compare_20261203.out)). Apart from timing, the only differences are: the date's
form and DATE's input order (the date format), DIR's layout (the screen width), the date prompt at a cold start and
the stamps on written files (the clock). Each page says which. Page state: DRAFT until the review of spec-method.md §6.
