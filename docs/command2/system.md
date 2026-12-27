<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Disk and system: VOL, FORMAT, RAMDISK, ASSIGN, VERIFY, BUFFERS, VER, MODE, CLS, DATE, TIME, HELP

## `VOL` `[M [system](../../tests/recorded2/d2_system.json), [ramdisk](../../tests/recorded2/d2_ramdisk.json)]`

`VOL [d:]` shows ` Volume in drive A: has no name` or ` Volume in drive A: is MY DISK    ` (11 characters, blanks included; a longer name is cut).
`VOL [d:]name` sets it, blanks allowed. The name is an entry with attribute 28h in the root.

## `FORMAT` `[M [format](../../tests/recorded2/d2_format.json), [twodrives](../../tests/recorded2/d2_twodrives.json)]`

`FORMAT` alone; a parameter is `*** Invalid parameter`, a drive that does not exist `*** Invalid drive` `[M [odd2](../../tests/recorded2/d2_odd2.json)]`. Ours also takes `FORMAT d:`. It asks `Drive name? (A,B) `, then the disk ROM's own question (sides), then
`All data on drive A: will be destroyed` / `Press any key to continue `. There is no message at the end. Two sides: 1440 sectors,
2 per cluster, two FATs of 3, 112 root entries, media byte F9h, 713K free. One side: 354K free.

## `RAMDISK` `[M [ramdisk](../../tests/recorded2/d2_ramdisk.json)]`

Drive H:, made of 16 KB segments. `RAMDISK` shows the size, `RAMDISK=32K`, or `*** RAM disk does not exist`. `RAMDISK 32` makes one of
at most 32 KB (29K free when empty), and prints nothing. If one is there: `Destroy all data on RAM disk (Y/N)? `; one key is enough;
any size is rounded up to 16 KB; `/D` takes away the question. `RAMDISK 0 /D` and `RAMDISK /D` alone remove it `[M [odd2](../../tests/recorded2/d2_odd2.json)]`.

## `ASSIGN` `[M [system](../../tests/recorded2/d2_system.json), [twodrives](../../tests/recorded2/d2_twodrives.json)]`

`ASSIGN A: B:` lets A: mean B: from then on; `ASSIGN` alone undoes all. A drive that is not there: `*** Invalid drive`.

## `VERIFY`, `BUFFERS` `[M [system](../../tests/recorded2/d2_system.json)]`

`VERIFY` shows `VERIFY=ON`; `VERIFY ON` / `OFF` sets it. `BUFFERS` shows `BUFFERS=5`, the start value; `BUFFERS 10` or `BUFFERS=10` sets it.
`BUFFERS 0` is taken without an error and shows 5 afterwards; 300 is `*** Invalid parameter`.

## `VER` `[M [system](../../tests/recorded2/d2_system.json)]`

```
MSX-DOS kernel version 2.31
MSXDOS2.SYS version 2.30
COMMAND2.COM version 2.31
Copyright 1991 ASCII Corporation
```

The second line is MSXDOS2.SYS's own text ([dos2.md](../interface/dos2.md)). Ours has its own last line, `Copyright 2026 zerobas-dos (BSD)`.

## `MODE`, `CLS` `[M [system](../../tests/recorded2/d2_system.json), [dir](../../tests/recorded2/d2_dir.json)]`

`MODE number`; 25, 32, 40 and 80 are measured. 0 and 81: `*** Invalid parameter`. MODE needs a number. CLS sends one 0Ch.

## `DATE` `[M [datetime](../../tests/recorded2/d2_datetime.json)]`

`DATE` shows `Current date is Tue 2026-12-01` and asks `Enter new date (yy-mm-dd): `; Return alone keeps it. A date after the command
is set without a question. Without a DATE item there are no brackets `[M [odd4](../../tests/recorded2/d2_odd4.json)]`. The order and the text between them are the DATE item's, letters as typed there
(`SET DATE=DD/MM/YY`: `(DD/MM/YY)`), **but the date itself is shown with `-`** (`29-02-2000`).

- The numbers may be parted by `-` or `.`, whatever the item says; the manual has more `[P]`. Left out numbers keep their value: ` - -19` changes the day only.
- Two digits: 86 is 1986, 3 is 2003.
- A year of two digits: 80 to 99 are 1980 to 1999, 0 to 79 are 2000 to 2079 `[M [gaps](../../tests/recorded2/d2_gaps.json) for 80, 81 and 82]`.
- A wrong date, also after the command, is `*** Invalid date`, and **the question comes again** until it is answered. `DATE 85` is
  wrong with the order year-month-day.

## `TIME` `[M [datetime](../../tests/recorded2/d2_datetime.json)]`

`TIME` shows `Current time is 10:03:15a` and asks `Enter new time: ` `[M [gaps](../../tests/recorded2/d2_gaps.json)]`. `16:45`, `11p`, `12:30a` and `1:2:3:4` are taken. A wrong one: `*** Invalid time`, and the question again.

## `HELP` `[M [help](../../tests/recorded2/d2_help.json)]`

`HELP` alone shows COMMAND2.COM's own list of the commands, three screens at 80 columns. `HELP ENV` shows the file ENV.HLP in the
directory of the HELP item, with a pause at each full screen. No such file: `*** File for HELP not found`. With a file named HELP.HLP
in place, `HELP` still shows its own list. The sessions use help files of our own.
Ours has a list of its own, by subject and narrow enough for 40 columns; it has no help files yet, so a name gives the `not found` until some are in place.

## Open

FORMAT on a write-protected disk and on a drive that cannot; the largest RAM disk; DATE and TIME shown at other settings.
