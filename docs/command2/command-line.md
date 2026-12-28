<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The command line and errors

- [Typing commands](#typing-commands)
- [Editing keys](#editing-keys)
- [Stopping a command](#stopping-a-command)
- [Disk errors](#disk-errors)
- [One drive as two](#one-drive-as-two)
- [Common messages](#common-messages)

## Typing commands

At the prompt, `A>`, type a command and press Return. Capitals and small letters are the same.

| you type | what happens |
| --- | --- |
| `DIR` | runs a command |
| `XCOPY` | starts the program XCOPY.COM, or the batch file XCOPY.BAT |
| `BIN\HELLO` | starts a program in another directory |
| `B:` | goes to drive B |

A program is looked for in the current directory and then in the directories of your [PATH](environment.md#path).

[HELP](system.md#help) lists all commands.

## Editing keys

| key | what it does |
| --- | --- |
| up, down | brings back earlier lines, which you can change and run again |
| left, right | moves in the line. **What you type replaces what is there** |
| INS | inserts what you type instead, until you press Return |
| DEL | removes the character under the cursor |
| BS | removes the one before it |
| HOME | goes to the start of the line |
| ESC, SELECT | clears the line |

A line can have 127 characters; after that you hear a bell.

## Stopping a command

Press **Ctrl-C** or **CTRL+STOP**. You see `*** Ctrl-C pressed` or `*** Ctrl-STOP pressed`, and the prompt comes back. In a batch file you are asked whether to stop
all of it.

## Disk errors

If a disk can't be read or written, MSX-DOS says why and asks what to do:

```
A>DIR

Not ready reading drive A:
Abort or Retry (A/R)?
```

- **R**, retry: put the problem right first, for example put the disk in the drive. The command then goes on.
- **A**, abort: stops the command, with `*** Disk operation aborted`.

| message | what to do |
| --- | --- |
| `Not ready` | there is no disk in the drive: put one in and press R |
| `Write protected disk` | open the write protection of the disk and press R, or press A |
| `Not a DOS disk` | the disk is not formatted, or not for MSX-DOS. [FORMAT](system.md#format) makes it usable, but wipes it |

## One drive as two

With one disk drive you can still use `A:` and `B:`, for example to copy from one disk to another. MSX-DOS then tells you when to change disks:

```
Insert disk for drive B:
and strike a key when ready
```

## Common messages

| message | meaning |
| --- | --- |
| `*** Unrecognized command` | there is no command, program or batch file of that name, here or in your PATH |
| `*** File not found` | no such file. It could be hidden: many commands find it with `/H` |
| `*** Missing parameter` | the command needs more, such as a file name |
| `*** Too many parameters` | there is something extra on the line |
| `*** Invalid option` | the command doesn't know that `/` option |
| `*** Invalid parameter`, `*** Invalid number` | the command can't use what you typed after it |
| `*** Invalid drive` | there is no such drive |
| `*** Not enough memory` | the program is too large. Fewer [BUFFERS](system.md#buffers) or a smaller RAM disk may help |

A message about one of several files has the name in front, `TWO.TXT -- Read only file`; the command then goes on with the next.

---

## For implementers

The rest of this page is for people who write or test a DOS. The marks are explained in [the overview](README.md#reading-the-pages). That a smaller RAM
disk helps is `[A]`.

| about | recorded sessions |
| --- | --- |
| commands and programs | [M [system](../../tests/recorded2/d2_system.json), [env](../../tests/recorded2/d2_env.json), [odd1](../../tests/recorded2/d2_odd1.json)] |
| editing | [M [edit](../../tests/recorded2/d2_edit.json)] |
| stopping | [M [ctrlc](../../tests/recorded2/d2_ctrlc.json)] |
| disk errors | [M [errors](../../tests/recorded2/d2_errors.json)] |
| one drive as two | [M [system](../../tests/recorded2/d2_system.json)] |

### Commands and programs

- A name that is not a command is looked for as `.COM`, then as `.BAT` `[P]`. A name with another extension is `*** Unrecognized command`.
- A `;` after a command is allowed (`VER;`). A program's command line is passed as typed, blank in front included.
- An empty `.COM`: `*** End of file`; one too large: `*** Not enough memory`; `"VER"` in quotes does nothing at all.

### Editing

- Ctrl-U and Ctrl-X empty the line, as ESC does; SELECT is Ctrl-X.
- TAB gives blanks to the next multiple of 8 on the screen, one tab in the line. Other control characters are shown as `^A`, one character in the line.
- INS changes the shape of the cursor until Return.
- **The history keeps its place at the line last run.** After an old line is run again, up gives that line, and down the one that came after it.
- Each character past 127 rings the bell and is dropped. Return on an empty line gives a new prompt.
- Every change of the line is drawn with BS, the rest of the line and `ESC K`; the cursor is changed with `ESC x4` and `ESC y4`. The recordings hold each character.

### Stopping

CTRL+STOP also works in PAUSE, DATE and `COPY CON`; the file is not made.

### Disk errors

- **The commands measured never offer Ignore:** no disk, a write-protected disk (`Write protected disk writing drive A:`), an unformatted one
  (`Not a DOS disk reading drive A:`). CHKDSK `/F` on a write-protected disk does: `Abort, Retry or Ignore (A/R/I)?`
  ([dos2tools_prot](../../evidence/dos2tools_prot_20261226.out)).
- At `Abort or Retry (A/R)?` `I` is taken all the same: the operation is tried again, and the question comes back. Another key (X) repeats only the question.
- A program that cannot be loaded gives the same question.

### One drive as two

The text is the disk ROM's.

### Open

Which other errors offer Ignore; a disk changed in the middle of a command; Ctrl-C at the A/R question; errors in a batch file.
