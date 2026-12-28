<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `COPY` — copy and join files

`COPY` copies files, on the same disk or to another one, and can join several files into one.

```
COPY files [target] [/A] [/B]
COPY file+file+... target [/A] [/B]
```

| example | what it does |
| --- | --- |
| `COPY T1.TXT C1.TXT` | makes a copy called C1.TXT |
| `COPY T1.TXT B:` | copies it to drive B, under the same name |
| `COPY T*.TXT *.BAK` | copies T1.TXT to T1.BAK and T2.TXT to T2.BAK |
| `COPY T1.TXT+T2.TXT C2.TXT` | joins two text files into C2.TXT |
| `COPY /B T1.TXT+B1.DAT C3.DAT` | joins files that are not text |
| `COPY T1.TXT CON` | shows the file on the screen |
| `COPY CON C6.TXT` | makes a file of what you type |

```
A>COPY T*.TXT *.BAK
T1       TXT
T2       TXT
       2 files copied
```

To make a small text file, copy from the keyboard, `CON`. End with Ctrl-Z and Return:

```
A>COPY CON C6.TXT
ABC
^Z
       1 file copied
```

- **A file that already has the target's name is replaced**, without a question.
- **Several files copied to one name are joined**: `COPY T?.TXT C9.TXT` puts them all in C9.TXT. To keep them apart, use `*` in the target.
- A copy of one file keeps its date. A joined file gets today's.
- Hidden and system files are not found.

## Text or not: `/A` and `/B`

Text files on MSX often end with a Ctrl-Z. `/A` copies a file as text, only up to the first Ctrl-Z; `/B` copies every byte.

A single file is copied whole, so you don't need either. **Joined files are taken as text**: use `/B` for programs, pictures and other files
that are not text, or part of them will be missing.

## With one disk drive

A machine with one drive still has an A: and a B:, for two disks that take turns. `COPY T1.TXT B:` asks for the other disk when it needs it:

```
Insert diskette for drive B:
and strike a key when ready
```

A file larger than about 48 KB needs more than one swap.

## Devices

These names work in place of a file: `CON` (the keyboard or the screen), `PRN` or `LST` (the printer) and `NUL` (nothing). If the printer
does not answer, CTRL+STOP ends the wait.

## Messages

| message | meaning |
| --- | --- |
| `File cannot be copied onto itself` | the target is the file itself. Nothing is changed |
| `File not found` | there is no such file |
| `Invalid drive specification` | there is no such drive |
| `Write protect error writing drive A` | the disk is write-protected. `A` stops; you may have to press it twice |

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

T1.TXT is `HELLO` CR LF `WORLD` CR LF Ctrl-Z (15 bytes) in the runs of
[cmd_copy_20261203.out](../../evidence/cmd_copy_20261203.out) and [cmd_copy2.json](../../tests/recorded/cmd_copy2.json),
and `HELLO` CR LF Ctrl-Z (8 bytes) in those of [cmd_open_files.json](../../tests/recorded/cmd_open_files.json) (first run: [cmd_open_files_20261203.out](../../evidence/cmd_open_files_20261203.out)):
different test disks. T2.TXT is `SECOND` CR LF Ctrl-Z (9 bytes), B1.DAT `AB` Ctrl-Z `CD` (5 bytes). Rows tagged `[M]`
alone are from cmd_copy. The answers are COMMAND.COM 1.11's since 2026-12-19 (D-CMD111); where 1.08 answered
otherwise, the row says so.

| case | result on screen | the file(s) afterwards | |
| --- | --- | --- | --- |
| `COPY T1.TXT C1.TXT` | `1 file copied` | C1 = T1's bytes; **T1's date and time kept**; attribute 00h | `[M]` |
| `COPY T2.TXT C1.TXT` (target exists) | `1 file copied` | C1 replaced by T2's bytes | `[M]` |
| `COPY T1.TXT` (no target), `COPY T1.TXT T1.TXT` | `File cannot be copied onto itself`, then `0 files copied` | T1 untouched (its attribute 20h too). 1.08: `1 file copied`, T1 rewritten, its attribute 00h | `[M]` |
| `COPY BIG2.DAT` (64 KB onto itself) | the same | untouched. 1.08: 49,618 bytes left, what one buffer held | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T1.TXT+T2.TXT C2.TXT` | `1 file copied` | 15 + 9 − 1 = 23 bytes: T1's Ctrl-Z dropped (text by default); **today's date** | `[M]` |
| `COPY T1.TXT+T2.TXT *.CAT` (`+` into a wildcard target) | `1 file copied` | **gathered into T1.CAT** (23 bytes, text): the target named by the pattern over the first source | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T?.TXT C9.TXT` (two files, a fixed target) | `1 file copied` | **concatenated** (8 + 9 − 1 = 16 bytes); today's date (the NMS 8250: its clock's) | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| `COPY /B T1.TXT+B1.DAT C3.DAT` | `1 file copied` | 15 + 5 = 20 bytes: nothing dropped | `[M]` |
| `COPY /B MSXBUNSE.ROM+MSXBUNSE.ROM BIG.DAT` | `1 file copied` | 65,536 bytes | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T1.TXT+NOSUCH.TXT C4.TXT` | `File not found` | no C4.TXT | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY B1.DAT/A C4.DAT` | `1 file copied` | `AB` + Ctrl-Z (3 bytes): read up to the Ctrl-Z, one written after it | `[M]` |
| `COPY /A B1.DAT C3.DAT` | `1 file copied` | `AB` + Ctrl-Z (3 bytes); today's date | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY B1.DAT/A C2.DAT/B` | `1 file copied` | `AB` (2 bytes): read up to the Ctrl-Z, none added; today's date | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T1.TXT C1.TXT/A` (a switch on the target only) | `1 file copied` | T1 read binary (all 15 bytes), a Ctrl-Z added: 16 bytes; **today's date** | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY B1.DAT C5.DAT` | `1 file copied` | all 5 bytes, the Ctrl-Z inside kept (one file: binary) | `[M]` |
| `COPY BIG.DAT BIG2.DAT` (64 KB, one file) | `1 file copied` | 65,536 bytes, **BIG's date and time kept** | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T*.TXT *.BAK` | `2 files copied` | T1.BAK, T2.BAK, **each its source's date and time** (1.08: today's date) | `[M]` |
| `COPY T1.* C7.*` (wildcards, one file to one) | the name is listed, `1 file copied` | **T1's date kept** | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| `COPY NOSUCH.TXT X.TXT` | `File not found` | nothing | `[M]` |
| a hidden or system file as the source | `File not found` | nothing | [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json)] |
| `COPY E0.TXT E1.TXT` (E0 empty) | `1 file copied` | **E1.TXT, 0 bytes**, E0's date (1.08: no E1.TXT, a target nothing was read for was not made) | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY T1.TXT NUL` | `1 file copied` | nothing written | `[M]` [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)] |
| `COPY T1.TXT CON` | the text, then `1 file copied` | | `[M]` [M [cmd_open_files.json](../../tests/recorded/cmd_open_files.json), [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)] |
| `COPY T1.TXT CON.TXT`, `COPY T1.TXT NUL.XYZ` | as CON and NUL: the extension is not looked at | | [M [cmd_copy2.json](../../tests/recorded/cmd_copy2.json)] |
| `COPY NUL T9.TXT`, `COPY NUL E2.TXT` | `1 file copied` | **a file of 0 bytes**, today's date (1.08: no file made; the calls: below) | [M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out), [cmd_copy2.json](../../tests/recorded/cmd_copy2.json), [m2_copycalls_20261215.out](../../evidence/m2_copycalls_20261215.out)] |
| `COPY CON C6.TXT`, `ABC`, Return, Ctrl-Z, Return | `1 file copied` | `ABC` CR LF Ctrl-Z (6 bytes), today's date | `[M]` |
| `COPY T1.TXT AUX` | `1 file copied` at once | | [M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)] |
| `COPY T1.TXT PRN`, `COPY T1.TXT LST` (no printer) | waits for the printer; **CTRL+STOP** ends it with `^C` (a typed Ctrl-C does not) | | [M [cmd_more_20261213.out](../../evidence/cmd_more_20261213.out)] |
| onto a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; R asks again, I goes on to the next write (asked again), **A is followed by a second question** (a second A ends it) | nothing written | [M [cmd_open_wp.json](../../tests/recorded/cmd_open_wp.json)] |
| over an existing file on a write-protected disk | the same question once; `A` ends it | nothing written, the old file kept whole | [M [cmd_wpdel.json](../../tests/recorded/cmd_wpdel.json)] |
| a drive that is not there (`COPY C:X Y`, `COPY T1.TXT C:`, `COPY T1.TXT+C:X Z.TXT`, ...) | `Invalid drive specification`, then the count on the next row: `       0 files copied` (1.08 put the count on the same row, and also said `Write error` the first time after COMMAND.COM was loaded: How the reference does it; 1.11 does not) | nothing | [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)] |

Every file's bytes were identical on the three machines `[M]`.

**The date and time.** The source's date and time are kept in every measured case where each target gets exactly
one file with no `/A` (`T1.TXT C1.TXT`, `T2.TXT C1.TXT`, `B1.DAT C5.DAT`, `T1.* C7.*`, `BIG.DAT BIG2.DAT`, an empty
`E0.TXT E1.TXT`), several files one to one too (`T*.TXT *.BAK`: each its own; 1.08 gave those today's date); every
other measured case takes today's date: `/A` on the source or the target, several files into one, a device as the
source `[M]`. "Today's date" is the DOS date with time 0 on the two machines with
no clock (`0821h` = 1984-01-01, the cold-start date), and the clock's date **and time** on the NMS 8250
(`5D83h` = 2026-12-03, times `7058h`... rising in step) `[M]`.

**Two drives** [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)]. On the NMS 8255 (two
drives) `COPY T1.TXT B:` and `COPY B1.TXT A:` copy between the two disks, `1 file copied`, no prompt; REN and DEL
with `B:` work on drive B's disk.

### How the reference does it

**The calls** [M [m2_copycalls_20261215.out](../../evidence/m2_copycalls_20261215.out)]. The BDOS calls of each
form (the function and DE at `$0005`, the interface crossing only; NMS 8250). Each disk call takes a disk access, so
their number is the command's timing: a clock stamp, and which typed-ahead keys survive
([m2_typeahead_20261215.out](../../evidence/m2_typeahead_20261215.out): keys typed during a copy are partly lost,
the same under either COMMAND.COM, which ones being timing).

0. **Onto itself** (1.11): after SFIRST, a source that would land on its own name -- the same drive byte and name,
   one to one or a single source with no wildcard -- is refused: `File cannot be copied onto itself` by STROUT, CR
   LF, `0 files copied`; no FOPEN (calls `1A 11 09 ...`).
1. **Read first, all of it.** For each source: SETDTA, SFIRST (`$005C` holds the source, parsed again for each
   `+` source); then for each match: (the name shown, when one to one from wildcards) FOPEN on the entry the search
   returned, SETDTA to the buffer, one random block read (27h) of as much as fits; then, only if the name has
   wildcards, SETDTA and SNEXT. A name without wildcards gets one SFIRST and no SNEXT. A device (CON, NUL) goes the
   same way: SFIRST finds it.
2. **The buffer** runs from `$0100` to `$C2FE`. Each target takes a 45-byte header there (its FCB; at `$0100` first),
   its bytes after it: gathered, one header and every source's bytes (BIG: the second source at `$812D` = `$012D` +
   32,768); one to one, a header and the bytes per file (T1.TXT's 15 bytes at `$012D`, T2.BAK's header at `$013C`,
   its bytes at `$0169`). One file can so hold 49,618 bytes.
3. **Then the targets**, in order: FMAKE, SETDTA, one random block write (26h), FCLOSE -- with nothing read too
   (1.11: the write of 0 bytes makes a file of 0 bytes; 1.08 made no file). A kept date and time (each target's own
   source's) are set at its close.
4. **A full buffer**: the targets so far written as in 3, each closed; then the source is opened again (FOPEN) and
   read on into the buffer from its start, and the target opened again (FOPEN, not FMAKE), written, closed -- for
   every buffer. (Under 1.08 a file copied onto itself was cut there: reopened after the first write, the source had
   the new, shorter size, and the next read gave nothing.)
5. After the count, at the prompt, CR LF and CURDRV (1.08: SELDSK with E = FFh first)
   [M [m2_copycalls_20261215.out](../../evidence/m2_copycalls_20261215.out)].

**A drive that is not there** [M [cmd_drive.json](../../tests/recorded/cmd_drive.json)]. Every name's drive --
each source's and the target's -- is checked first, against the number of drives the SELDSK FFh at the last
(re)start answered: one not there and nothing is searched or opened. Under 1.08, the first such COPY in cmd_drive (`COPY C:X Y`) also made an
FOPEN of the buffer's FCB at `$0100` and said `Write error` before the count (`Invalid drive specificationWrite error`
/ `0 files copied`); the same command later does not
[M [copy_stale_20261217.out](../../evidence/copy_stale_20261217.out)]:
- only the first COPY after COMMAND.COM was loaded (the start, or again after BASIC and `CALL SYSTEM`); any COPY
  before it ends that, a good one too; DIR and TYPE do not;
- it depends on what the TPA holds past the end of the last program: after cmd_drive's 31-byte SD.COM it happens;
  after six programs of ours that overwrite `$0100`-`$0184` (zeros, or an FCB with drive 0, 1, 2 or 1Eh) it does
  not, and there is no FOPEN.

So Microsoft's COPY acts on bytes its own load left at `$0100` and beyond: a stale-memory effect, not something a
program can rely on. Measuring further would mean inferring Microsoft's bytes, so it stops there.
zerobas-dos: our COPY does not reproduce that `Write error`; 1.11 does not say it either. Against 1.08's answers the
comparator accepted it as a known difference, counted by its reason
([copy_accept_20261217.out](../../evidence/copy_accept_20261217.out)).

### Across A: and B: on one drive

On a one-drive machine A: and B: are two diskettes in the same drive. Each time COPY touches the drive other than
the diskette in it, the disk ROM asks `Insert diskette for drive X:` / `and strike a key when ready`. The questions
follow from the buffer passes above: each pass reads the source, then writes the target, and a second pass opens
both again. Measured on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250, alike
[M [cmd_copyab.json](../../tests/recorded/cmd_copyab.json)]:

| Copy (diskette in the drive before it) | Questions, in order | |
|---|---|---|
| `COPY SMALL.TXT B:`, 25 bytes (A's) | B | one pass: read A, write B |
| `COPY BIG.TXT B:`, 27 KB (B's) | A, B | one pass |
| `COPY HUGE.TXT B:HUGEB.TXT`, 67 KB (B's) | A, B, A, B | two passes: the buffer holds 49,618 bytes |
| `COPY B:HUGEB.TXT A:HUGE2.TXT`, 67 KB (B's) | A, B, A | the first read needs no question |

Every copy's bytes equal its source's, on both diskettes. zerobas's disk ROM before 9757c52bc read a source on the
other diskette from the one in the drive: C-BIOS 0.34 asks A once for the last copy and never B
([cross_copy_20261218.out](../../evidence/cross_copy_20261218.out)).

### Open

- A full disk `[A]`.
- A source on its own name through another drive byte (`COPY A:T1.TXT T1.TXT` with A the current drive), and a
  wildcard source whose files each land on themselves (`COPY T*.TXT *.*`): 1.11's answers not measured; ours copies
  the first and refuses each file of the second `[A]`.
- Text-mode details at the buffer's edge: a Ctrl-Z added when the buffer is exactly full; `/A` with an empty file `[A]`.
- Whether `/A` or `/B` after a name covers only that file or the names after it too: the runs put a switch after the
  last source or on the target only `[A]`.
- A second source in text mode with no Ctrl-Z in it `[A]`.

### Measured on

Measured on: the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (compared step by step:
[compare_20261203.out](../../evidence/compare_20261203.out)), with Microsoft's COMMAND.COM 1.08
([cmd_copy_20261203.out](../../evidence/cmd_copy_20261203.out), script [cmd_copy.txt](../../probes/dos/runs/cmd_copy.txt)),
and since 2026-12-19 with COMMAND.COM 1.11 (the recorded answers again;
[cmd111_20261219.out](../../evidence/cmd111_20261219.out));
[cmd_copy2.json](../../tests/recorded/cmd_copy2.json) and [cmd_drive.json](../../tests/recorded/cmd_drive.json) also on
the NMS 8255; the files afterwards are read from the disk image.

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
