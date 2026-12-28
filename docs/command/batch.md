<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files

A batch file is a text file with commands, one on each line. Its name ends in `.BAT`. Type the name and the lines run one after another, as if
you typed them.

## Making and running one

Make it with an editor, or with [`COPY CON`](COPY.md): type the lines, then Ctrl-Z and Return. Then type its name, without `.BAT`.

Words after the name are passed on: `%1` in a line stands for the first word, `%2` for the second, up to `%9`. `%0` is the name of the batch
file itself, and `%%` gives a single `%`.

With this in P2.BAT:

```
TYPE %1
REM %2 is %2
```

you get:

```
A>P2 T2.TXT P1
A>TYPE T2.TXT
SECOND

A>REM P1 is P1
```

- Every line is shown as it runs.
- A word you leave out is empty.
- **A batch file that starts another one does not come back**: the lines after it are not run.
- [PAUSE](PAUSE_REM.md) waits for a key, [REM](PAUSE_REM.md#rem) is for remarks.
- If a program and a batch file have the same name, the one that comes first on the disk runs.

## A batch file that runs by itself

MSX-DOS runs `AUTOEXEC.BAT` when the machine starts, if it is on the disk. It then does not ask for the date.

## Stopping a batch file

Press Ctrl-C while it waits at a `PAUSE` or runs a program:

```
Terminate batch file (Y/N)?
```

`Y` stops the batch file, `N` goes on with the next line.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| each line | shown after the prompt (`A>REM ...`), then run | `[M]` |
| `%0`-`%9` | `%0` the batch file's name, `%1`... the arguments (`%9` the ninth); `%%` gives `%` | `[M]` |
| `%5` with fewer arguments | empty | `[M]` |
| `%%` / `%` before a non-digit (`[%]`) | `%` / both characters dropped, the rest of the line kept: `[%] [%%]` → `[ [%]` [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] | `[M]` |
| a batch file naming another | the other runs; control does not come back: N1 (`TYPE T1.TXT`, `N2`, `TYPE T2.TXT`) never reaches its last line | `[P]` [M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)] |
| the end of the file | an empty line is shown (`A>`), then the next prompt | `[M]` |
| Ctrl-C at PAUSE | `^C`, "Terminate batch file (Y/N)?" on a new row; `Y` ends the batch. After `Y` or `N` the key is echoed and nothing more -- the prompt's own line end follows; lower-case `y` and `n` work as `Y` and `N` [M [cmd_batch.json](../../tests/recorded/cmd_batch.json), [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)] | `[M]` |
| ... answered `N` | the batch goes on with the line after `PAUSE` (`TYPE T1.TXT` ran, then `A>`) | [M [cmd_batch.json](../../tests/recorded/cmd_batch.json)] (all four) |
| another key at "Terminate batch file (Y/N)?" | echoed, then the question again on the next row [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] | `[M]` |
| Ctrl-C while a program inside the batch runs | the program is stopped: `^C`, "Terminate batch file (Y/N)?"; `n` / `N`: the batch goes on at its next line; `y` / `Y`: the batch ends; another key: the question again. The same on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 [M [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)] ([shell.md](../interface/shell.md)) | `[M]` |
| `%0` in AUTOEXEC.BAT at a cold start | empty, on all four machines (`A>REM auto [] []`). In zerobas-dos 1.1 it is `AUTOEXEC`; fixed in 1.1.1 ([D-AUTOEXEC0](../../todo/done/D-AUTOEXEC0.md)) | [M [cmd_autoexec.json](../../tests/recorded/cmd_autoexec.json), [cmd_autoexec_20261228.out](../../evidence/cmd_autoexec_20261228.out)] |
| AUTOEXEC.BAT | run at a cold start in place of the date prompt: on the CF-3300 (no clock) the banner is followed by `A>` and AUTOEXEC.BAT's first line, with no date prompt [M [absbuf_20261203.out](../../evidence/absbuf_20261203.out)] | `[P]` `[M]` |

### How the reference does it

The state COMMAND.COM keeps for a batch file is in
[phase0-surface.md](../phase0-surface.md) and [shell.md](../interface/shell.md) (`$D619`, `$D61B`-`$D6D4`).

**How a line is read** `[M]` (the calls of [cmd_batch.json](../../tests/recorded/cmd_batch.json) and
[cmd_more_20261213.out](../../evidence/cmd_more_20261213.out); the prompt's calls:
[m2_copycalls_20261215.out](../../evidence/m2_copycalls_20261215.out),
[cmd_type.json](../../tests/recorded/cmd_type.json)). A batch file starts like a program -- the search finds
`NAME.BAT` ([command-line.md](command-line.md)), FOPEN, the cursor on (`ESC y5`) -- and then every line comes at the
prompt in place of BUFIN: the prompt as always (SELDSK FFh, CR LF, CURDRV, `A>`), then **FOPEN of the batch file's
FCB** (`$D62F`, in the batch block; its random record keeps the place), SETDTA, and **one RDBLK of one byte, then its
CONOUT, at a time**, to the line feed: the line shows as it is read, CR LF included. `%n` is shown as the word it
gives, after its two reads. At the file's end the reads give a CR, then a line feed (two RDBLKs, each shown): an empty
line, the batch is over, and the next prompt is the empty line's (CURDRV, `A>`, BUFIN; no SELDSK). No FCLOSE.

**Ctrl-C.** "Terminate batch file (Y/N)?" is MSXDOS.SYS's question, not COMMAND.COM's ([shell.md](../interface/shell.md)):
no COMMAND.COM code runs between the Ctrl-C and the answer. After `Y` or `N` the stream is the key, then the prompt's
own CR LF (`(Y/N)? Y{0D}{0A}A>`); after another key a CR LF, then the question. After `N` the batch goes on with the
next line, at the prompt [M [cmd_batch.json](../../tests/recorded/cmd_batch.json), [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)].

### Open

- A `%` at the line's end `[A]`.
- Whether `%0` is the name as typed or normalised (upper case, a drive prefix): the runs typed it in upper case, without a drive `[A]`.
- What the reader does with a Ctrl-Z after the last line (a file made with `COPY CON` ends with one); AUTOEXEC.BAT
  `ABSBUF` CR LF Ctrl-Z ran its line, but what followed was not looked at `[A]`.

### Measured on

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (compared step by step:
[compare_20261203.out](../../evidence/compare_20261203.out)), with Microsoft's COMMAND.COM 1.08 (the first run,
[cmd_batch_20261203.out](../../evidence/cmd_batch_20261203.out); recorded again since on the four machines, the NMS 8255 too: [cmd_batch.json](../../tests/recorded/cmd_batch.json), script [cmd_batch.txt](../../probes/dos/runs/cmd_batch.txt)).

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
