<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Settings: the environment

MSX-DOS 2 keeps its settings as *environment items*: names with a value, such as `PROMPT=OFF`. You look at them and change them with `SET`. Programs can
read them too, and you can add your own.

**A setting lasts until you switch off or reset.** To have it every time, put the `SET` command in [AUTOEXEC.BAT](batch.md#files-that-run-by-themselves).

## SET

Shows or changes environment items.

```
SET [name[=value]]
```

| example | what it does |
| --- | --- |
| `SET` | lists all items |
| `SET PROMPT` | shows one value |
| `SET PROMPT=ON` | changes it. `SET PROMPT ON` does the same |
| `SET GAME=` | removes the item GAME |

Capitals or small letters make no difference in the name. The value is kept as you type it.

## The items

These are there from the start, or have a meaning when you set them:

| item | at the start | what it does |
| --- | --- | --- |
| `PROMPT` | `OFF` | `ON` shows the directory in the prompt: `A:\SUB>` |
| `PATH` | `;` | where programs and batch files are looked for: see [PATH](#path) |
| `DATE` | by the machine | the order of the date: `DD/MM/YY`, `MM/DD/YY` or `YY-MM-DD` |
| `TIME` | `12` | `24` shows times in 24 hours |
| `ECHO` | `OFF` | `ON` shows each line of a batch file before it runs |
| `HELP` | `A:\HELP` | the directory where `HELP` looks for help files |
| `TEMP` | `A:\` | where temporary files go, for [pipes](batch.md#pipes). On a RAM disk this is faster: `SET TEMP=H:\` |
| `SHELL` | `A:\COMMAND2.COM` | where COMMAND2.COM is loaded from again after a program: see [below](#shell) |
| `UPPER` | `OFF` | `ON` passes what you type after a program's name to it in capitals. Some older programs need that |
| `REDIR` | `ON` | `OFF` passes `>`, `<` and <code>&#124;</code> on to the program, for programs that handle them themselves |
| `APPEND` | not there | a second directory where CP/M programs find their files |

For the items that are on or off, only `ON` means on; anything else is off. The `A:` is the drive you started from.

## PATH

Sets the directories where programs and batch files are looked for, so that you can start them from anywhere. The current directory is always
searched first.

```
PATH [+|-][directories]
```

| example | what it does |
| --- | --- |
| `PATH` | shows the list |
| `PATH \BIN` | makes a new list, with only `\BIN` |
| `PATH A:\BIN;A:\TOOLS` | a new list with two directories |
| `PATH +A:\OTHER` | adds one at the end |
| `PATH -A:\OTHER` | takes one away |

```
A>PATH \BIN

A>PATH +A:\OTHER

A>PATH

; \BIN; A:\OTHER
```

The `;` in front stands for the current directory. Write the drive too, as in `A:\BIN`: then it also works when you are on another drive. PATH doesn't check
whether a directory exists.

## SHELL

A program may use the memory that COMMAND2.COM is in. When the program ends, COMMAND2.COM is loaded again from the file that SHELL names. If that disk isn't
in the drive, you see:

```
Insert COMMAND2.COM disk in drive A:
Press any key to continue
```

Put the disk back and press a key. To avoid this, keep a copy on a RAM disk:

```
RAMDISK 32
COPY COMMAND2.COM H:\
SET SHELL=H:\COMMAND2.COM
```

zerobas-dos needs the file less often than the original: it keeps a copy in memory, and only reads the file when a program has used that memory.

---

## For implementers

The rest of this page is for people who write or test a DOS. The marks are explained in [the overview](README.md#reading-the-pages). `[P]` are:
what REDIR does to `<` and the pipe, APPEND, and that a RAM disk makes things faster. The rest is measured:

| about | recorded sessions |
| --- | --- |
| SET | `[M [env](../../tests/recorded2/d2_env.json), [odd2](../../tests/recorded2/d2_odd2.json)]` |
| the items at the start | `[M [env](../../tests/recorded2/d2_env.json), [autoexec](../../tests/recorded2/d2_autoexec.json), [autoshell](../../tests/recorded2/d2_autoshell.json), [odd4](../../tests/recorded2/d2_odd4.json)]` |
| PATH | `[M [env](../../tests/recorded2/d2_env.json), [odd2](../../tests/recorded2/d2_odd2.json), [docs](../../tests/recorded2/d2_docs.json)]` |
| SHELL | `[M [shell](../../tests/recorded2/d2_shell.json), [insert](../../tests/recorded2/d2_insert.json), [docs](../../tests/recorded2/d2_docs.json)]` |
| the order of the list | `[M [envorder](../../tests/recorded2/d2_envorder.json)]` |

### SET

- An item that is not there shows an empty line. A name with characters that are not allowed in a filename is refused `[P]`; `SET A:B=1` and `SET /X`
  are `*** Invalid environment string`.
- The newest item comes first. A shell that ends puts back the items it found when it started, from the first to the last, so after an inner
  COMMAND2 and EXIT the list is in the opposite order, and after another one as it was. After `COMMAND2 command` the order stays.

### The items

- DATE is `yy-mm-dd` or `mm-dd-yy` at the start, by the machine. It sets the order in DIR and DATE, from its first letter, D, M or Y. Empty or
  anything else: the machine's own order.
- UPPER: the program finds its command line at `$0080` in capitals.
- **SHELL is missing from the list when no AUTOEXEC.BAT has run**, and there when one has, already while it runs, or after `COMMAND2` with a command:
  the manual lists it always.
- There is also KHELP, `A:\KHELP`, which the manual does not list.

### PATH

- `PATH ;` changed nothing: the list stayed `; \BIN`.
- The list is kept in capitals. Adding a path that is in it moves that to the end; taking away one that is not is `*** Invalid pathname`.
- After `SET PATH=` there is no list, and `PATH` shows nothing.

### SHELL

- With SHELL set to a copy in another directory and the first file renamed away, programs still end at a prompt.
- The question for the disk has no dots, unlike MSXDOS2.SYS's own. Any key tries again, on a new line. The text of a program's end code
  (`*** System error 99`) comes after the file has been found.
- Ours keeps the copy of itself below the program's stack.

### Open

PROGRAM, PARAMETERS and APPEND; a full environment.
