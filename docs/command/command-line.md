<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The command line

`A>` is the prompt: MSX-DOS is ready, and drive A is the current drive. Type a command and press Return.

| you type | what happens |
| --- | --- |
| [a command](README.md), such as `DIR` | it runs |
| `ARGS` | the program ARGS.COM or the batch file ARGS.BAT runs |
| `ARGS FOO.TXT BAR.DAT` | the same; the words after the name are for the program |
| `A:ARGS` | runs it from drive A |
| `B:` | drive B becomes the current drive; the prompt is now `B>` |

Capitals or small letters make no difference.

- Type a program's name **without `.COM` or `.BAT`**: `ARGS.COM` gives `Bad command or file name`.
- If ARGS.COM and ARGS.BAT are both on the disk, the one that comes first on the disk runs.
- **On a machine with one drive**, A: and B: are two disks that take turns. MSX-DOS asks for the other one with `Insert diskette for drive B:`.

`Bad command or file name`: it is not a command, and there is no such program or batch file on the disk.
What the other messages mean is on [the messages page](messages.md).

## When the machine starts

MSX-DOS shows its version. If the disk has an [AUTOEXEC.BAT](batch.md#a-batch-file-that-runs-by-itself) it runs that. If not, a machine without a
clock asks for [the date](DATE.md); press Return to skip it.

## Correcting a line, and repeating the last one

MSX-DOS remembers the last line you typed. You can bring it back, whole or in part:

| key | what it does |
| --- | --- |
| cursor down | brings back the rest of the last line |
| cursor right | brings back one character |
| SELECT, then a character | brings back the last line up to that character |
| DEL | skips one character of the last line |
| CLS, then a character | skips the last line up to that character |
| INS | the characters you type next go in between; press it again to stop |
| cursor left, BS | removes the last character you typed |
| cursor up, ESC | drops the line you are typing |
| Return | runs the line |

To run the last command again, press cursor down and Return. If the last line was `DIR T2.TXT` and you want T1.TXT: press cursor right four times,
type `T1`, then cursor down and Return.

Ctrl-C stops most commands and programs.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### Running a program or batch file

A bare name `NAME` runs `NAME.COM` or `NAME.BAT`, whichever comes first in the disk's directory (the table below); what a program receives is in
[program-environment.md](../interface/program-environment.md). A drive prefix (`A:ARGS`) runs the program from that drive. **A name typed with
an extension is refused**, `.COM` and `.BAT` too: `SAME.COM`, `A:SAME.COM`, `SAME.TXT` give `Bad command or file name` with no search; `SAME.`
(an empty extension) runs SAME.COM (COMMAND.COM 1.11 [M [cmd111_ext_20261219.out](../../evidence/cmd111_ext_20261219.out)]; 1.08 searched
`NAME.???` whatever extension was typed).

### Editing a line

The previous command line is kept as the **template**; these keys edit the new line against it (MSX2 Technical Handbook
ch.3 2.1, tables 3.5-3.7) `[P]`. Each case below started from the template `DIR T2.TXT`; the key codes are the ones the
named MSX keys send, and the line executed shows the result. The same on the three machines [M [cmd_edit_20261213.out](../../evidence/cmd_edit_20261213.out)], and on all four (the NMS 8255 too) in the recording [M [cmd_edit.json](../../tests/recorded/cmd_edit.json)]:

| function, keys | measured case | result | |
| --- | --- | --- | --- |
| COPY1: RIGHT, ^\ (1Ch) | 4 x COPY1, then `T1.TXT` | `DIR T1.TXT`: typed characters replace template characters | `[P]` `[M]` |
| COPYALL: DOWN, ^_ (1Fh) | COPYALL | `DIR T2.TXT` | `[P]` `[M]` |
| COPYUP: SELECT, ^X (18h) | COPYUP `.`, COPYALL | `DIR T2.TXT`: copies up to the key given, which is not typed; a key not in the template (`Z`) copies nothing | `[P]` `[M]` |
| SKIP1: DEL (7Fh) | 4 x COPY1, SKIP1, COPYALL | `DIR 2.TXT` | `[P]` `[M]` |
| COPYUP's search start | 4 x COPY1 (at the `T` of `T2`), COPYUP `T`, Enter | `DIR T2.`: the search starts at the character after the current one, so the `T` under the cursor is not the match (2026-12-19, as zerobas measured; the same on all four machines) | [M [cmd_edit.json](../../tests/recorded/cmd_edit.json)] |
| BS after SKIP1 | 5 x COPY1, SKIP1, BS, COPYALL | `DIR 2.TXT`: BS takes the `T` off the line and moves the template back one place, onto the skipped `2` (all four machines) | [M [cmd_edit.json](../../tests/recorded/cmd_edit.json)] |
| SKIPUP: CLS, ^L (0Ch) | SKIPUP `2`, COPYALL | `2.TXT` (Bad command or file name) | `[P]` `[M]` |
| VOID: UP, ESC (1Bh), ^U (15h), ^^, ^[ | `XYZ`, VOID, COPYALL | `DIR T2.TXT`: the line dropped, the template kept | `[P]` `[M]` |
| BS: LEFT, BS (08h), ^H, ^] | COPYALL, 6 x BS, `T1.TXT` | `DIR T1.TXT` | `[P]` `[M]` |
| INSERT: INS, ^R (12h), a toggle | 4 x COPY1, INSERT, `A:`, INSERT, COPYALL | `DIR A:T2.TXT`: inserted text keeps the template position | `[P]` `[M]` |
| NEWLINE: HOME, ^K (0Bh) | `DIR T1.TXT`, NEWLINE, VOID, COPYALL | the line ends with `@` on screen, input goes on on a new line; the line became the template (`DIR T1.TXT`) | `[P]` `[M]` |
| ^J (0Ah) | `DIR`, ^J, ` T1.TXT` | a line feed on screen, input goes on: `DIR T1.TXT` | `[P]` `[M]` |
| Return | | the line runs and becomes the template | `[P]` `[M]` |

### What happens

| case | what happens | |
| --- | --- | --- |
| cold start, no AUTOEXEC.BAT, no clock (CF-3300, VG-8020 + HBD-F1) | the banner, then "Current date is ..." / "Enter new date:" ([DATE.md](DATE.md)), then `A>` | `[M]` |
| cold start, no AUTOEXEC.BAT, clock (NMS 8250) | the banner, then `A>` straight away: no date prompt | `[M]` |
| a line longer than the screen width | wraps (the CF-3300's 29-column lines wrap "Not ready error reading drive A" before the `A`) | `[M]` |
| a .COM and a .BAT of the same name | **the one first in the directory runs**; other files of that name are passed over: with `XT.TXT` before `XT.COM`, `XT` ran XT.COM (VG-8020 + HBD-F1; the CF-3300's run lost a typed key there, so it did not test this); `XB.BAT` before `XB.COM` ran the batch file, `SAME.COM` before `SAME.BAT` the program [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out), [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)]. A name with only other extensions is not measured `[A]` | `[M]` |
| a name that is neither an internal command nor a .COM / .BAT file | `Bad command or file name` | `[M]` |
| `B:` | the prompt becomes `B>`; the first disk access on B: of a one-drive machine asks "Insert diskette for drive B: / and strike a key when ready" | `[M]` |
| `B:` on a two-drive machine (NMS 8255) | `B>`; B: is its own drive: no "insert diskette" swaps; with drive B empty, "Not ready error reading drive B" / "Abort, Retry, Ignore?" [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)] | `[M]` |
| `A:` again | prompt `A>`; the next access asks for A's disk the same way | `[M]` |
| a drive prefix on a program's name (`A:ARGS`), a leading space | accepted | `[M]` |

### How the reference does it

- **Finding the program.** The search is SFIRST of `NAME.???` (its FCB recorded) and takes the first `.COM` or `.BAT`
  it finds, passing others with SNEXT: `XT.TXT` before `XT.COM` gave one SNEXT, then XT.COM ran
  [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out)] (VG-8020 + HBD-F1).
- **Which FCB opens the program found: the DTA entry SFIRST / SNEXT returned.** Microsoft's COMMAND.COM sets the DTA
  (`$D403`), searches with its own FCB (`$D3DE`), then FOPENs at the DTA (`$D403`), so the drive is the one the disk
  ROM wrote into the entry's first byte. On the CF-3300's ROM that is the FCB's drive (`B>A:SF`: 1); with Microsoft's
  pair, `B>A:TINY` asks for no other disk on all four machines. On zerobas's disk ROM (C-BIOS's disk machine) it is
  the default drive (2, so `B>A:TINY` asks for drive B): zerobas's disk ROM differs here; reported to zerobas
  [M [m3_reload_drive_20261216.out](../../evidence/m3_reload_drive_20261216.out)].
- zerobas-dos: our COMMAND.COM FOPENs the FCB it searched with: the same drive on every Microsoft ROM, and no
  question on zerobas's ROM either [M [m3_reload_drive_20261216.out](../../evidence/m3_reload_drive_20261216.out)].

### Open

- The template after a line longer than the screen; the keys during a program's own BUFIN (0Ah) rather than
  COMMAND.COM's prompt `[A]`.

### Measured on

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (compared step by step:
[compare_20261203.out](../../evidence/compare_20261203.out)), with Microsoft's COMMAND.COM 1.08
([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out), [args_20261203.out](../../evidence/args_20261203.out));
the NMS 8255 where named.

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
