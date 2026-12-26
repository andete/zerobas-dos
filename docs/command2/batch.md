<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files, redirection, shells, BASIC

## Batch files `[M [batch](../../tests/recorded2/d2_batch.json)]`

A `.BAT` file's lines run one by one. `%1` to `%9` are the words after the name, `%0` **the name as it was typed** (`P` or `P.BAT`), `%%` is a `%`.
A word that is not there is empty. Blanks, `,` `;` and `=` part the words; quotes do not keep one together.

- Without ECHO=ON the lines are not shown, only their output. With it, `A>` and the line, blanks and `REM` included.
- An error does not end the batch file: it goes on with the next line. `EXIT 5` ends it, with `*** User error 5`.
- **The name of another batch file passes control for good** (chaining). `COMMAND2 P.BAT x y` comes back.
- A last line without a line end runs. An empty file does nothing.
- `P >OUT.TXT` writes the output of all its commands to the file.

**`PAUSE`** prints `Press any key to continue `; a text after it is shown above that. **`REM`** does nothing. **`ECHO`** prints the rest of the line; alone, an
empty line `[M [env](../../tests/recorded2/d2_env.json)]`.

**Ctrl-C or CTRL+STOP** in a command gives `*** Ctrl-C pressed` or `*** Ctrl-STOP pressed`, then `Terminate batch file (Y/N)? `. N goes on with the
**next** command `[M [batch](../../tests/recorded2/d2_batch.json), [ctrlc](../../tests/recorded2/d2_ctrlc.json)]`.

**AUTOEXEC.BAT** runs at the start; `%1` is the drive (`A:`) and `%0` is `A:\AUTOEXEC.BAT`. **REBOOT.BAT** runs when MSX-DOS is entered again from BASIC
with a plain `CALL SYSTEM`, with the same `%1` `[M [autoexec](../../tests/recorded2/d2_autoexec.json)]`.

## Redirection and pipes `[M [redir](../../tests/recorded2/d2_redir.json)]`

`>` makes the file, `>>` adds to it or makes it, `<` reads the input from it. They may stand without blanks: `ECHO third>R.TXT`. The blank before the
sign stays in ECHO's text. Error messages go to the file too: `TYPE NONE.TXT >E.TXT`.

| case | answer |
| --- | --- |
| no file for `<` | `*** Redirection error: File not found` |
| `>` a read-only file | `*** Redirection error: Read only file` |
| `>` in a directory that is not there | `*** Redirection error: Directory not found` |
| `>` without a name | `*** Redirection error: Invalid filename` |
| the input ends while a command asks | `*** Standard input error: End of file` `[P]` |
| a pipe, TEMP not there | `*** Piping error: Directory not found` |

`DIR | FILT` and longer pipes work with commands and programs. The files for them are gone afterwards. If one side is not a command, there is one
`*** Unrecognized command` and nothing of the other.

## `COMMAND2` and `EXIT` `[M [shell](../../tests/recorded2/d2_shell.json)]`

`COMMAND2` starts a shell in the shell. It sees the items of the one below, and **its own changes are lost at EXIT**. `COMMAND2 ECHO text` runs one
command. `EXIT n` gives code n: 40 prints `*** User error 40`, 200 the system's text of that code, `*** File allocation error`. A program's code is shown the
same way. EXIT in the first shell does not leave, but its items are gone: `SET X` shows nothing afterwards.

## `BASIC` `[M [basic](../../tests/recorded2/d2_basic.json), [autoexec](../../tests/recorded2/d2_autoexec.json)]`

`BASIC` goes to Disk BASIC (2.01 on all three), `BASIC OURS.BAS` runs a program there; one that is not found gives BASIC's `File not found`. `CALL SYSTEM`
comes back, and the items are kept. `CALL SYSTEM("VER")` runs one command, and then stays in MSX-DOS. With a command that does not exist nothing is
printed. `CALL SYSTEM("ECHO from basic")` prints `from basic`.

## Open

A batch file on a disk that was taken out; REDIR's effect on `<`; batch files deeper than two; CALL SYSTEM without COMMAND2.COM on the disk.
