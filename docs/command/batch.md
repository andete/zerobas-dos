<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files

A batch file is a text file with the extension `.BAT` holding commands, one per line. Typing its name runs the
lines one after another, as if you typed them at the prompt; `%1` to `%9` in a line stand for the words typed after
the name. A batch file called AUTOEXEC.BAT runs by itself at a cold start.

## Usage

Make one with `COPY CON` (type the lines, then Ctrl-Z and Return; [COPY.md](COPY.md): `COPY CON C6.TXT`, `ABC`,
Ctrl-Z made the file `ABC` CR LF Ctrl-Z) or with any editor, and run it by typing its name and the arguments:

```
A><name> [<argument 1> ... <argument 9>]
```

With P1.BAT holding

```
REM first
TYPE %1
P2 %2 %0
TYPE T2.TXT
```

and P2.BAT holding

```
TYPE %1
REM %2 is %2
```

typing `P1 T1.TXT T2.TXT` shows `[M [cmd_batch.json](../../tests/recorded/cmd_batch.json)]`:

```
A>REM first
A>TYPE T1.TXT
HELLO
WORLD
A>P2 T2.TXT P1
A>TYPE T2.TXT
SECOND
A>REM P1 is P1
A>
A>
```

Each line is shown after the prompt, with `%1`, `%2`, `%0` replaced; P2 runs, and P1's last line (`TYPE T2.TXT`) is
never reached: a batch file that names another does not come back.

## What happens

| case | what happens | |
| --- | --- | --- |
| each line | shown after the prompt (`A>REM ...`), then run | `[M]` |
| `%0`-`%9` | `%0` the batch file's name, `%1`... the arguments (`%9` the ninth); `%%` gives `%` | `[M]` |
| `%5` with fewer arguments | empty | `[M]` |
| `%%` / `%` before a non-digit (`[%]`) | `%` / both characters dropped, the rest of the line kept: `[%] [%%]` → `[ [%]` `[M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)]` | `[M]` |
| a batch file naming another | the other runs; control does not come back: N1 (`TYPE T1.TXT`, `N2`, `TYPE T2.TXT`) never reaches its last line | `[P]` `[M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)]` |
| the end of the file | an empty line is shown (`A>`), then the next prompt | `[M]` |
| Ctrl-C at PAUSE | `^C`, "Terminate batch file (Y/N)?" on a new row; `Y` ends the batch. After `Y` or `N` the key is echoed and nothing more -- the prompt's own line end follows; lower-case `y` and `n` work as `Y` and `N` `[M [cmd_batch.json](../../tests/recorded/cmd_batch.json), [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)]` | `[M]` |
| ... answered `N` | the batch goes on with the line after `PAUSE` (`TYPE T1.TXT` ran, then `A>`) | `[M [cmd_batch.json](../../tests/recorded/cmd_batch.json)]` (all four) |
| another key at "Terminate batch file (Y/N)?" | echoed, then the question again on the next row `[M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)]` | `[M]` |
| Ctrl-C while a program inside the batch runs | the program is stopped: `^C`, "Terminate batch file (Y/N)?"; `n` / `N`: the batch goes on at its next line; `y` / `Y`: the batch ends; another key: the question again. The same on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 `[M [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)]` ([shell.md](../interface/shell.md)) | `[M]` |
| AUTOEXEC.BAT | run at a cold start in place of the date prompt: on the CF-3300 (no clock) the banner is followed by `A>` and AUTOEXEC.BAT's first line, with no date prompt `[M [absbuf_20261203.out](../../evidence/absbuf_20261203.out)]` | `[P]` `[M]` |

## Implementation notes

For implementers: how the reference does it, as measured. The state COMMAND.COM keeps for a batch file is in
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
next line, at the prompt `[M [cmd_batch.json](../../tests/recorded/cmd_batch.json), [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out)]`.

## Open

- A `%` at the line's end `[A]`.
- Whether `%0` is the name as typed or normalised (upper case, a drive prefix): the runs typed it in upper case, without a drive `[A]`.
- What the reader does with a Ctrl-Z after the last line (a file made with `COPY CON` ends with one); AUTOEXEC.BAT
  `ABSBUF` CR LF Ctrl-Z ran its line, but what followed was not looked at `[A]`.

---

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (compared step by step:
[compare_20261203.out](../../evidence/compare_20261203.out)), with Microsoft's COMMAND.COM 1.08 (the first run,
[cmd_batch_20261203.out](../../evidence/cmd_batch_20261203.out); recorded again since on the four machines, the NMS 8255 too: [cmd_batch.json](../../tests/recorded/cmd_batch.json), script [cmd_batch.txt](../../probes/dos/runs/cmd_batch.txt)).
