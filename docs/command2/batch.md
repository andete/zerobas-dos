<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Batch files, redirection and more

- [Batch files](#batch-files): a list of commands that runs by typing one name
- [Files that run by themselves](#files-that-run-by-themselves): `AUTOEXEC.BAT` and `REBOOT.BAT`
- [ECHO, PAUSE and REM](#echo-pause-and-rem): commands for batch files
- [Redirection](#redirection) and [pipes](#pipes): send what a command prints to a file or another program
- [BASIC](#basic): go to BASIC and back
- [COMMAND2 and EXIT](#command2-and-exit): a second command line inside the first

## Batch files

A batch file is a text file with commands, one on each line. Its name ends in `.BAT`. Type its name to run the commands one after another.

You can make a short one without an editor. End with Ctrl-Z and Return:

```
A>COPY CON BACKUP.BAT
XCOPY *.%1 B: /S /M
ECHO Done
^Z
```

`BACKUP TXT` now copies the changed `.TXT` files to drive B.

| in a batch file | means |
| --- | --- |
| `%1` to `%9` | the words you type after its name. A word you leave out is empty |
| `%0` | the name of the batch file as you typed it |
| `%PATH%` | the value of an [environment item](environment.md), here PATH |
| `%%` | a `%` itself |

- The lines are not shown while they run, only what they print. `SET ECHO ON` shows them.
- **An error does not stop it**: the next line runs all the same.
- To stop it, press Ctrl-C or CTRL+STOP. You are asked `Terminate batch file (Y/N)?`; with `N` it goes on with the next command.
- **To run another batch file and come back**, write `COMMAND2 OTHER.BAT`. With just `OTHER`, the rest of the first file is not run.

## Files that run by themselves

| file | when it runs |
| --- | --- |
| `AUTOEXEC.BAT` | when MSX-DOS 2 starts |
| `REBOOT.BAT` | when you come back from BASIC with `CALL SYSTEM` |

Put them in the root directory of the disk you start from. In both, `%1` is that drive, for example `A:`.

An example of an `AUTOEXEC.BAT`:

```
SET PROMPT ON
SET DATE=DD/MM/YY
PATH %1\BIN
RAMDISK 32 /D
```

## ECHO, PAUSE and REM

| command | what it does |
| --- | --- |
| `ECHO text` | prints the text. `ECHO` alone prints an empty line |
| `PAUSE [text]` | prints the text, then `Press any key to continue`, and waits |
| `REM text` | does nothing: a note to yourself |

## Redirection

What a command prints can go to a file instead of the screen, and what it asks can be answered from a file.

| example | what it does |
| --- | --- |
| `DIR >LIST.TXT` | writes the list to LIST.TXT. An existing file is overwritten |
| `DIR B: >>LIST.TXT` | adds it to the end of LIST.TXT |
| `DATE <ANSWER.TXT` | takes the answers from ANSWER.TXT |

Error messages go to the file too. If something is wrong with the file itself you see, for example, `*** Redirection error: File not found`.

## Pipes

A `|` sends what one program prints to the next one as its input. Here `FILTER` stands for any program that works that way:

```
DIR | FILTER >LIST.TXT
```

MSX-DOS uses temporary files for this and deletes them afterwards. They go where [TEMP](environment.md#the-items) says, so that disk needs some room and
can't be write-protected.

## BASIC

Goes to Disk BASIC, or runs a BASIC program.

```
BASIC [program]
```

`BASIC GAME.BAS` starts GAME.BAS. To go back to MSX-DOS, type this in BASIC:

```
CALL SYSTEM
```

Your settings are kept, and `REBOOT.BAT` runs if there is one. `CALL SYSTEM("DIR")` goes back and runs one command.

## COMMAND2 and EXIT

`COMMAND2` starts a second command line inside the first; `EXIT` leaves it. What you change with `SET` in the second one is forgotten at `EXIT`.

| example | what it does |
| --- | --- |
| `COMMAND2` | starts a second command line |
| `COMMAND2 OTHER.BAT` | runs one command or batch file and comes back |
| `EXIT` | leaves the second command line, or ends a batch file |
| `EXIT 40` | the same, with an error number: `*** User error 40` |

`EXIT` on the first command line does not leave MSX-DOS, but puts all settings back as they were at the start.

---

## For implementers

The rest of this page is for people who write or test a DOS. The marks are explained in [the overview](README.md#reading-the-pages).

| about | recorded sessions |
| --- | --- |
| batch files | `[M [batch](../../tests/recorded2/d2_batch.json), [odd5](../../tests/recorded2/d2_odd5.json), [odd6](../../tests/recorded2/d2_odd6.json), [ctrlc](../../tests/recorded2/d2_ctrlc.json), [docs](../../tests/recorded2/d2_docs.json)]` |
| AUTOEXEC.BAT, REBOOT.BAT | `[M [autoexec](../../tests/recorded2/d2_autoexec.json)]` |
| ECHO, PAUSE, REM | `[M [batch](../../tests/recorded2/d2_batch.json), [env](../../tests/recorded2/d2_env.json)]` |
| redirection and pipes | `[M [redir](../../tests/recorded2/d2_redir.json), [odd3](../../tests/recorded2/d2_odd3.json), [odd4](../../tests/recorded2/d2_odd4.json), [odd5](../../tests/recorded2/d2_odd5.json), [odd6](../../tests/recorded2/d2_odd6.json)]` |
| COMMAND2, EXIT | `[M [shell](../../tests/recorded2/d2_shell.json)]` |
| BASIC | `[M [basic](../../tests/recorded2/d2_basic.json), [autoexec](../../tests/recorded2/d2_autoexec.json)]` |

### Batch files

- Blanks, `,` `;` and `=` part the words; quotes do not keep one together. Of a word in quotes the closing one is dropped, and an unclosed quote gives
  everything behind it to that parameter and all later ones.
- `%NAME%` works on a typed line too; a `%` that starts neither is left out.
- With ECHO=ON, `A>` and the line are shown, blanks and `REM` included.
- `EXIT 5` ends the file with `*** User error 5`.
- A line ends at its CR; an LF does nothing, a Ctrl-Z ends the file. A last line without a line end runs. An empty file does nothing. A line that becomes
  too long: `*** Command too long`, and the next one runs.
- `P >OUT.TXT`, typed, writes the output of all its commands to the file. From another batch file the file is made, but stays empty.
- AUTOEXEC.BAT's `%0` is `A:\AUTOEXEC.BAT`. REBOOT.BAT runs only after a plain `CALL SYSTEM`.
- Ctrl-C gives `*** Ctrl-C pressed`, CTRL+STOP `*** Ctrl-STOP pressed`, before the question.

### PAUSE and ECHO

- PAUSE prints `Press any key to continue `; its text is shown above that, without the blanks in front.
- **Keys typed before the question do not answer it**; that holds for every question of COMMAND2.COM and of the tools, except CHKDSK's `(Y/N)?`
  `[M [wkpause](../../tests/recorded2/d2_wkpause.json), [wkhelp](../../tests/recorded2/d2_wkhelp.json), [wktype](../../tests/recorded2/d2_wktype.json), [wkdel](../../tests/recorded2/d2_wkdel.json), [wkform](../../tests/recorded2/d2_wkform.json), [wkchk](../../tests/recorded2/d2_wkchk.json)]`.
- ECHO prints the rest of the line behind **one** separator (`ECHO,,a` gives `,a`).

### Redirection and pipes

The signs may stand without blanks: `ECHO third>R.TXT`. The blank before the sign stays in ECHO's text. Of several `>` only the last counts, and in
quotes they are text.

| case | answer |
| --- | --- |
| no file for `<` | `*** Redirection error: File not found` |
| `>` a read-only file | `*** Redirection error: Read only file` |
| `>` in a directory that is not there | `*** Redirection error: Directory not found` |
| `>` without a name | `*** Redirection error: Invalid filename` |
| the input ends while a command asks | `*** Standard input error: End of file` |
| the disk of `>` gets full | `*** Standard output error: Disk full`, on the screen |
| a pipe, TEMP not there | `*** Piping error: Directory not found` |

A side of a pipe that is not a command gives `*** Unrecognized command` on the screen, and the other side runs all the same. A batch file in a pipe
runs after the rest of the pipe, and its output is not piped.

### COMMAND2 and EXIT

- An inner shell sees the items of the one below.
- `EXIT n` gives code n: 40 prints `*** User error 40`, 200 the system's text of that code, `*** File allocation error`. A program's code is shown the
  same way; a number above 255 is `*** Invalid parameter`.
- After EXIT in the first shell, `SET X` shows nothing.
- More shells than fit: `*** Not enough memory`, and the shell goes on ([dos2cmd_deep](../../evidence/dos2cmd_deep_20261226.out)): 23 fit inside the first
  with the original, 17 with ours.

### BASIC

- Disk BASIC is 2.01 on all three machines. A program that is not found gives BASIC's `File not found`.
- `CALL SYSTEM("VER")` runs one command, and then stays in MSX-DOS. With a command that does not exist nothing is printed.

### Open

A batch file on a disk that was taken out; REDIR's effect on `<`; batch files deeper than two; CALL SYSTEM without COMMAND2.COM on the disk.
