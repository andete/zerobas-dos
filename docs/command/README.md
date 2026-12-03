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
| [The command line](command-line.md): prompt, drives, unknown commands | DRAFT 1 |
| [Batch files](batch.md) | DRAFT 1 |
| [COPY](COPY.md) | DRAFT 1 |
| [DATE](DATE.md) | DRAFT 1 |
| [DEL / ERASE](DEL.md) | DRAFT 1 |
| [DIR](DIR.md) | DRAFT 1 |
| [MODE](MODE.md) | DRAFT 1 |
| [PAUSE and REM](PAUSE_REM.md) | DRAFT 1 |
| [REN / RENAME](REN.md) | DRAFT 1 |
| [TIME](TIME.md) | DRAFT 1 |
| [TYPE](TYPE.md) | DRAFT 1 |
| [VERIFY](VERIFY.md) | DRAFT 1 |
| BASIC | not measured yet |
| FORMAT | not measured yet (zerobas measured its dialogue on the CF-3300 for `CALL FORMAT`) |

The drafts are read from the CF-3300's runs; the VG-8020 + HBD-F1 and the NMS 8250 ran the same scripts
(`scratchpad/cmd_*_20261203.out`) and are compared next. Page state: DRAFT until the review of spec-method.md §6.
