<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The command line and errors

## Commands and programs `[M [system](../../tests/recorded2/d2_system.json), [env](../../tests/recorded2/d2_env.json)]`

A name that is not a command is looked for as `.COM`, then as `.BAT` `[P]`, in the current directory and along the PATH. A name with another extension, or
one not found: `*** Unrecognized command`. `BIN\HELLO` works. `A:` changes the drive; one that is not there gives `*** Invalid drive`. A `;` after a command is allowed
(`VER;`). A program's command line is passed as typed, blank in front included.
An empty `.COM`: `*** End of file`; one too large: `*** Not enough memory`; `"VER"` in quotes does nothing at all `[M [odd1](../../tests/recorded2/d2_odd1.json)]`.

## Editing `[M [edit](../../tests/recorded2/d2_edit.json)]`

| key | what it does |
| --- | --- |
| left, right | move; typing **overwrites** |
| INS | insert; the cursor changes shape until Return |
| DEL, BS | the character under the cursor, the one before it |
| HOME | to the start of the line |
| ESC, Ctrl-U, Ctrl-X (SELECT) | empty the line |
| up, down | an earlier line, a later one; it can be changed first |
| TAB | blanks to the next multiple of 8 on the screen; one tab in the line |
| other control characters | shown as `^A`, one character in the line |

- **The history keeps its place at the line last run.** After an old line is run again, up gives that line, and down the one that came
  after it.
- A line holds 127 characters. Each one more rings the bell and is dropped.
- Return on an empty line gives a new prompt.
- Ctrl-C: `*** Ctrl-C pressed`, and a new prompt. CTRL+STOP: `*** Ctrl-STOP pressed`, also in PAUSE, DATE and `COPY CON`; the file is not made
  `[M [ctrlc](../../tests/recorded2/d2_ctrlc.json)]`.

Every change of the line is drawn with BS, the rest of the line and `ESC K`; the cursor is changed with `ESC x4` and `ESC y4`. The recordings hold each character.

## Disk errors `[M [errors](../../tests/recorded2/d2_errors.json)]`

```
Not ready reading drive A:
Abort or Retry (A/R)?
```

- **There is no Ignore in any of the cases measured:** no disk, a write-protected disk (`Write protected disk writing drive A:`), an unformatted
  one (`Not a DOS disk reading drive A:`). The manual shows `Abort, Retry or Ignore (A/R/I)?`.
- `I` is taken there all the same: the operation is tried again, and the question comes back. Another key (X) repeats only the question.
- A: `*** Disk operation aborted`. R with the disk back: the command goes on.
- A program that cannot be loaded gives the same question.

**One drive as two** `[M [system](../../tests/recorded2/d2_system.json)]`: `Insert disk for drive B:` / `and strike a key when ready ` when the other letter is used. That is the disk ROM's text.

## Open

The Ignore question, and which errors give it; a disk changed in the middle of a command; Ctrl-C at the A/R question; errors in a batch file.
