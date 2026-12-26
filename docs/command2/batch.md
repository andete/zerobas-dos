<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files, redirection, shells, BASIC

## Batch files `[M [batch](../../tests/recorded2/d2_batch.json)]`

A `.BAT` file's lines run one by one. `%1` to `%9` are the words after the name, `%0` **the name as it was typed** (`P` or `P.BAT`), `%%` is a `%`.
A word that is not there is empty. Blanks, `,` `;` and `=` part the words; quotes do not keep one together.
`%NAME%` is an item of the environment, on a typed line too; a `%` that starts neither is left out. Of a word in quotes the closing one is dropped,
and an unclosed quote gives everything behind it to that parameter and all later ones `[M [odd6](../../tests/recorded2/d2_odd6.json)]`.

- Without ECHO=ON the lines are not shown, only their output. With it, `A>` and the line, blanks and `REM` included.
- An error does not end the batch file: it goes on with the next line. `EXIT 5` ends it, with `*** User error 5`.
- **The name of another batch file passes control for good** (chaining). `COMMAND2 P.BAT x y` comes back.
- A last line without a line end runs. An empty file does nothing.
- `P >OUT.TXT`, typed, writes the output of all its commands to the file. From another batch file the file is made, but stays empty `[M [odd5](../../tests/recorded2/d2_odd5.json)]`.
- A line ends at its CR; an LF does nothing, a Ctrl-Z ends the file `[M [odd5](../../tests/recorded2/d2_odd5.json)]`. A line that becomes too long: `*** Command too long`, and the next one runs.

**`PAUSE`** prints `Press any key to continue `; a text after it is shown above that, without the blanks in front. **Keys typed before the question do not
answer it**; that holds for every question of COMMAND2.COM and of the tools, except CHKDSK's `(Y/N)?` `[M [wkpause](../../tests/recorded2/d2_wkpause.json), [wkhelp](../../tests/recorded2/d2_wkhelp.json), [wktype](../../tests/recorded2/d2_wktype.json), [wkdel](../../tests/recorded2/d2_wkdel.json), [wkform](../../tests/recorded2/d2_wkform.json), [wkchk](../../tests/recorded2/d2_wkchk.json)]`. **`REM`** does nothing. **`ECHO`** prints the rest of the line behind **one** separator (`ECHO,,a` gives `,a`); alone, an
empty line `[M [env](../../tests/recorded2/d2_env.json)]`.

**Ctrl-C or CTRL+STOP** in a command gives `*** Ctrl-C pressed` or `*** Ctrl-STOP pressed`, then `Terminate batch file (Y/N)? `. N goes on with the
**next** command `[M [batch](../../tests/recorded2/d2_batch.json), [ctrlc](../../tests/recorded2/d2_ctrlc.json)]`.

**AUTOEXEC.BAT** runs at the start; `%1` is the drive (`A:`) and `%0` is `A:\AUTOEXEC.BAT`. **REBOOT.BAT** runs when MSX-DOS is entered again from BASIC
with a plain `CALL SYSTEM`, with the same `%1` `[M [autoexec](../../tests/recorded2/d2_autoexec.json)]`.

## Redirection and pipes `[M [redir](../../tests/recorded2/d2_redir.json)]`

`>` makes the file, `>>` adds to it or makes it, `<` reads the input from it. They may stand without blanks: `ECHO third>R.TXT`. The blank before the
sign stays in ECHO's text. Error messages go to the file too: `TYPE NONE.TXT >E.TXT`. Of several `>` only the last counts, and in quotes they are text `[M [odd4](../../tests/recorded2/d2_odd4.json), [odd5](../../tests/recorded2/d2_odd5.json)]`.

| case | answer |
| --- | --- |
| no file for `<` | `*** Redirection error: File not found` |
| `>` a read-only file | `*** Redirection error: Read only file` |
| `>` in a directory that is not there | `*** Redirection error: Directory not found` |
| `>` without a name | `*** Redirection error: Invalid filename` |
| the input ends while a command asks | `*** Standard input error: End of file` `[M [odd6](../../tests/recorded2/d2_odd6.json)]` |
| the disk of `>` gets full | `*** Standard output error: Disk full`, on the screen `[M [odd3](../../tests/recorded2/d2_odd3.json)]` |
| a pipe, TEMP not there | `*** Piping error: Directory not found` |

`DIR | FILT` and longer pipes work with commands and programs. The files for them are gone afterwards. A side that is not a command gives `*** Unrecognized command` on the
screen, and the other side runs all the same. A batch file in a pipe runs after the rest of the pipe, and its output is not piped `[M [odd6](../../tests/recorded2/d2_odd6.json)]`.

## `COMMAND2` and `EXIT` `[M [shell](../../tests/recorded2/d2_shell.json)]`

`COMMAND2` starts a shell in the shell. It sees the items of the one below, and **its own changes are lost at EXIT**. `COMMAND2 ECHO text` runs one
command. `EXIT n` gives code n: 40 prints `*** User error 40`, 200 the system's text of that code, `*** File allocation error`. A program's code is shown the
same way; a number above 255 is `*** Invalid parameter`. EXIT in the first shell does not leave, but its items are gone: `SET X` shows nothing afterwards.

## `BASIC` `[M [basic](../../tests/recorded2/d2_basic.json), [autoexec](../../tests/recorded2/d2_autoexec.json)]`

`BASIC` goes to Disk BASIC (2.01 on all three), `BASIC OURS.BAS` runs a program there; one that is not found gives BASIC's `File not found`. `CALL SYSTEM`
comes back, and the items are kept. `CALL SYSTEM("VER")` runs one command, and then stays in MSX-DOS. With a command that does not exist nothing is
printed. `CALL SYSTEM("ECHO from basic")` prints `from basic`.

## Open

A batch file on a disk that was taken out; REDIR's effect on `<`; what shows when more shells are started than fit is measured
([dos2cmd_deep](../../evidence/dos2cmd_deep_20261226.out)): `*** Not enough memory`, and the shell goes on; batch files deeper than two; CALL SYSTEM without COMMAND2.COM on the disk.
