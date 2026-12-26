<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Environment items: SET, PATH and the items

## `SET` `[M [env](../../tests/recorded2/d2_env.json)]`

`SET` lists all items, `SET NAME` shows one value, `SET NAME=value` or `SET NAME value` sets it, `SET NAME=` removes it. The case of the value
is kept; the name's does not matter. An item that is not there shows an empty line. A name with characters that are not allowed in a
filename is refused `[P]`; `SET A:B=1` and `SET /X` are `*** Invalid environment string` `[M [odd2](../../tests/recorded2/d2_odd2.json)]`.

The newest item comes first. A shell that ends puts back the items it found when it started, from the first to the last, so
after an inner COMMAND2 and EXIT the list is in the opposite order, and after another one as it was. After
`COMMAND2 command` the order stays `[M [envorder](../../tests/recorded2/d2_envorder.json)]`.

At the start `[M [env](../../tests/recorded2/d2_env.json), [autoexec](../../tests/recorded2/d2_autoexec.json)]`:

| item | value | what it does |
| --- | --- | --- |
| REDIR | `ON` | OFF: `>` is not special, and goes to the program as typed; `<` and <code>&#124;</code> too `[P]` |
| UPPER | `OFF` | ON: a program finds its command line at `$0080` in capitals |
| ECHO | `OFF` | ON: each line of a batch file is shown before it runs, after the prompt |
| PROMPT | `OFF` | ON: the prompt shows the directory, `A:\SUB>` |
| PATH | `;` | where commands are looked for |
| TIME | `12` | 24: times as 24 hours |
| DATE | `yy-mm-dd` or `mm-dd-yy` | by the machine; the order in DIR and DATE, from its first letter, D, M or Y. Empty or anything else: the machine's own order `[M [odd4](../../tests/recorded2/d2_odd4.json)]` |
| TEMP | `A:\` | where the files for pipes are made |
| KHELP, HELP | `A:\KHELP`, `A:\HELP` | where HELP looks |
| SHELL | `A:\COMMAND2.COM` | what is loaded again after a program |

- **SHELL is missing from the list when no AUTOEXEC.BAT has run**, and there when one has, already while it runs, or after
  `COMMAND2` with a command: the manual lists it always `[M [autoshell](../../tests/recorded2/d2_autoshell.json)]`.
- Only `ON` turns an item on; anything else is off (`SET PROMPT=x`).
- The manual does not list KHELP.

## `PATH` `[M [env](../../tests/recorded2/d2_env.json)]`

`PATH` shows the list, `;` alone or `; \BIN; A:\OTHER`; the `;` in front stands for the current directory. `PATH \BIN` sets a new list, `PATH
+A:\OTHER` adds, `PATH -A:\OTHER` takes away. A path that does not exist is taken without an error. `PATH ;` changed nothing: the list
stayed `; \BIN`. The list is kept in capitals; adding a path that is in it moves that to the end; taking away one that is not is `*** Invalid
pathname`. After `SET PATH=` there is no list, and `PATH` shows nothing `[M [odd2](../../tests/recorded2/d2_odd2.json)]`.

## SHELL and loading again `[M [shell](../../tests/recorded2/d2_shell.json)]`

After a program that has used the memory, COMMAND2.COM loads the rest of itself from the file SHELL names. With SHELL set to a copy in
another directory and the first file renamed away, programs still end at a prompt.

If the file is not there: an empty line, `Insert COMMAND2.COM disk in drive A:`, `Press any key to continue ` and no dots, unlike
MSXDOS2.SYS's own question. Any key tries again, on a new line. The text of a program's end code (`*** System error 99`)
comes after the file has been found `[M [insert](../../tests/recorded2/d2_insert.json)]`.

Ours keeps a copy of itself in memory below the program's stack, and reads the file only when a program has used that.

## Open

PROGRAM, PARAMETERS and APPEND; a full environment.
