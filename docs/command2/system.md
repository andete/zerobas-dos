<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Disk and system

| command | what it is for |
| --- | --- |
| [FORMAT](#format) | make a disk ready for use |
| [VOL](#vol) | show or change the name of a disk |
| [RAMDISK](#ramdisk) | make a fast disk in memory |
| [DATE](#date), [TIME](#time) | show or set the clock |
| [MODE](#mode), [CLS](#cls) | set the width of the screen; clear it |
| [VERIFY](#verify), [BUFFERS](#buffers) | safer or faster disk access |
| [ASSIGN](#assign) | let one drive letter stand for another |
| [VER](#ver) | show the versions |
| [HELP](#help) | list the commands, or explain one |

In the lines that show how to type a command, `[ ]` is a part you can leave out and `d:` is a drive letter such as `A:`.

## FORMAT

Makes a disk ready for use. **Everything on the disk is lost**, and UNDEL can't bring it back.

```
FORMAT
```

It asks for the drive and the kind of disk. The choices come from the machine's own disk ROM, so they can look different on yours.

```
A>FORMAT
Drive name? (A,B) A

1 - 1 side, double track
2 - 2 sides,double track

? 2

All data on drive A: will be destroyed
Press any key to continue
```

Press Ctrl-C to stop before it begins. When the prompt is back, it is done: 713K free on a two-sided disk, 354K on a one-sided one.

The new disk has no system files. To make it start MSX-DOS 2, copy `MSXDOS2.SYS` and `COMMAND2.COM` onto it.

## VOL

Shows or changes the name of a disk.

```
VOL [d:][name]
```

| example | what it does |
| --- | --- |
| `VOL` | shows ` Volume in drive A: has no name` |
| `VOL B:MY DISK` | names the disk in drive B |

A name has at most 11 characters, blanks included; the rest is cut off. `DIR` shows it at the top.

## RAMDISK

Makes a disk in the computer's memory, drive `H:`. It is very fast, but **what is on it is gone when you switch the machine off**.

```
RAMDISK [size] [/D]
```

| example | what it does |
| --- | --- |
| `RAMDISK 32` | makes a RAM disk of at most 32 KB |
| `RAMDISK` | shows the size: `RAMDISK=32K` |
| `RAMDISK 0` | removes it, after a question |

- The size is rounded up to a multiple of 16. If there is less memory free, the disk is smaller.
- If there is a RAM disk already you are asked `Destroy all data on RAM disk (Y/N)?`. `/D` does it without asking.
- To have one every time, put the command in [AUTOEXEC.BAT](batch.md#files-that-run-by-themselves).

## DATE

Shows the date, and lets you set it.

```
DATE [date]
```

```
A>DATE
Current date is Tue 2026-12-01
Enter new date (yy-mm-dd):
```

Type a new date or just press Return to keep it. `DATE 2026-12-01` sets it at once.

- The order is shown between the brackets. It depends on the machine; change it with [SET DATE](environment.md#the-items).
- You can put a `-` or a `.` between the numbers.
- A year of two digits: 80 to 99 is 1980 to 1999, 0 to 79 is 2000 to 2079.
- After `*** Invalid date` it asks again. Return keeps the date as it was.

## TIME

Shows the time, and lets you set it.

```
TIME [time]
```

```
A>TIME
Current time is 10:03:15a
Enter new time:
```

Type a new time or press Return to keep it. You can write `16:45`, `4:45p`, `11p` or `12:30a`: `a` is before noon, `p` after. `SET TIME=24` shows
times in 24 hours.

## MODE

Sets how many characters fit on a line, and clears the screen.

```
MODE number
```

`MODE 80` gives 80 columns, `MODE 40` gives 40. The number can be 1 to 80.

## CLS

Clears the screen.

## VERIFY

Lets the machine check everything it writes to disk. That is safer, but slower.

```
VERIFY [ON|OFF]
```

`VERIFY` alone shows how it is now. A turbo R starts with `ON`, the MSX-DOS 2.20 cartridge with `OFF`. It only helps if the disk drive's own software
supports it.

## BUFFERS

Sets how many disk buffers MSX-DOS uses. More buffers can make some programs faster, but take memory.

```
BUFFERS [number]
```

`BUFFERS` alone shows the number, 5 at the start. More than 10 rarely helps. If a command says `Not enough memory`, a lower number may solve
it; below 3 the disk gets slow.

## ASSIGN

Lets one drive letter stand for another, for example for a program that insists on drive A.

```
ASSIGN [d: [d:]]
```

| example | what it does |
| --- | --- |
| `ASSIGN A: B:` | everything for drive A goes to drive B from now on |
| `ASSIGN A:` | shows what A stands for: `A:=B:`, or `A:=A:` when it is normal |
| `ASSIGN` | makes all drives normal again |

## VER

Shows the versions of the kernel in ROM, `MSXDOS2.SYS` and `COMMAND2.COM`.

## HELP

Shows a list of all commands, or a short text about one of them.

```
HELP [name]
```

```
A>HELP CLS
CLS - clear the screen

CLS
```

There is a text for each command and each [separate program](utilities.md), and for some subjects: `HELP FILES`, `HELP KEYS`, `HELP ERRORS`, `HELP BATCH`,
`HELP IO` (redirection and pipes) and `HELP ENV` (settings).

The texts are files, such as COPY.HLP, in the directory `A:\HELP`, where A is the drive you started from. If they are not there you see `*** File for HELP not found`:
copy the directory HELP to your disk, or say where it is with [SET HELP](environment.md#the-items). You can add texts of your own.

**Release 1.1 does not have the help files.** They come with the next release.

## Differences from the original

- **HELP** shows a list of our own, by subject, that also fits on 40 columns.
- **VER** ends with `Copyright 2026 zerobas-dos (BSD)`.
- **FORMAT** also takes a drive: `FORMAT B:`.

---

## For implementers

The rest of this page is for people who write or test a DOS. The marks are explained in [the overview](README.md#reading-the-pages). The forms of
the commands are `[P]`, and so are the advice on buffers and verify, the range of MODE and that a RAM disk is made smaller when memory is short. The rest is measured:

| command | recorded sessions |
| --- | --- |
| FORMAT | [M [format](../../tests/recorded2/d2_format.json), [twodrives](../../tests/recorded2/d2_twodrives.json), [odd2](../../tests/recorded2/d2_odd2.json)] |
| VOL | [M [system](../../tests/recorded2/d2_system.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)] |
| RAMDISK | [M [ramdisk](../../tests/recorded2/d2_ramdisk.json), [odd2](../../tests/recorded2/d2_odd2.json), [docs](../../tests/recorded2/d2_docs.json)] |
| DATE, TIME | [M [datetime](../../tests/recorded2/d2_datetime.json), [odd4](../../tests/recorded2/d2_odd4.json), [gaps](../../tests/recorded2/d2_gaps.json), [docs](../../tests/recorded2/d2_docs.json)] |
| MODE, CLS | [M [system](../../tests/recorded2/d2_system.json), [dir](../../tests/recorded2/d2_dir.json)] |
| VERIFY, BUFFERS, VER | [M [system](../../tests/recorded2/d2_system.json)] |
| ASSIGN | [M [system](../../tests/recorded2/d2_system.json), [twodrives](../../tests/recorded2/d2_twodrives.json), [docs](../../tests/recorded2/d2_docs.json)] |
| HELP | [M [help](../../tests/recorded2/d2_help.json)] |

- **FORMAT:** a parameter is `*** Invalid parameter`, a drive that does not exist `*** Invalid drive`. The disk ROM asks about the sides. There is no
  message at the end. Two sides: 1440 sectors, 2 per cluster, two FATs of 3, 112 root entries, media byte F9h.
- **VOL:** ` Volume in drive A: is MY DISK    ` has 11 characters, blanks included. The name is an entry with attribute 28h in the root.
- **RAMDISK:** without one, `RAMDISK` says `*** RAM disk does not exist`. 32 KB has 29K free when empty. At the question one key is enough.
  `RAMDISK /D` alone removes it too.
- **BUFFERS:** `BUFFERS=10` is the same as `BUFFERS 10`. 0 and 1 are taken without an error and show 5 afterwards; 300 is `*** Invalid parameter`.
- **ASSIGN:** a drive that is not there: `*** Invalid drive`.
- **MODE:** 25, 32, 40 and 80 are measured. 0 and 81: `*** Invalid parameter`; no number: `*** Missing parameter`. CLS sends one 0Ch.
- **VER** of the original, on a kernel 2.31. The second line is MSXDOS2.SYS's own text ([dos2.md](../interface/dos2.md)):

  ```
  MSX-DOS kernel version 2.31
  MSXDOS2.SYS version 2.30
  COMMAND2.COM version 2.31
  Copyright 1991 ASCII Corporation
  ```

- **HELP** of the original is three screens at 80 columns. `HELP ENV` shows the file ENV.HLP in the directory of the HELP item, with a pause at each
  full screen. With a file named HELP.HLP in place, `HELP` still shows its own list. The sessions use help files of our own.
- The help files in [src/help](../../src/help/README.md) are ours. Each fits on one screen of 40 columns, checked on all three kernels
  ([M [dos2help](../../evidence/dos2help_20261228.out)]).

### DATE and TIME

- The order and the text between the brackets are the DATE item's, letters as typed there (`SET DATE=DD/MM/YY`: `(DD/MM/YY)`), **but the date itself
  is shown with `-`** (`29-02-2000`). Without a DATE item there are no brackets.
- The numbers may be parted by `-` or `.`, whatever the item says; the manual has more `[P]`. Left out numbers keep their value: ` - -19` changes the
  day only.
- A wrong date after the command also asks again, until it is answered. `DATE 85` is wrong with the order year-month-day.
- After `DATE 81-3-4`, DATE shows `Sun 1981-01-04` on all three kernels; the same date in 1980 and 1982 comes out right
  ([d2_gaps](../../tests/recorded2/d2_gaps.json)). The cause is not known.
- `1:2:3:4` is taken as a time. A wrong one: `*** Invalid time`, and the question again.

### Open

FORMAT on a write-protected disk and on a drive that cannot; the largest RAM disk; DATE and TIME shown at other settings.
