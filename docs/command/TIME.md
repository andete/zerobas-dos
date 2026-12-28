<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `TIME` — show or set the time

`TIME` shows the time and lets you change it.

```
TIME [hours[:minutes[:seconds]][a|p]]
```

```
A>TIME
Current time is 10:00:38.00a
Enter new time:
```

Type a new time, or just press Return to keep this one. Times are shown with `a` (before noon) or `p` (after noon).

| example | what it sets |
| --- | --- |
| `TIME 7:30` | 7:30 in the morning |
| `TIME 1:30p` | 1:30 in the afternoon; `TIME 13:30` is the same |
| `TIME 12:00a` | midnight |

**On a machine without a clock the time stands still** at `12:00:00.00a`, whatever you set.

`Invalid time`: there is no such time, or something other than `:` stands between the numbers. You are asked again.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `TIME` | "Current time is 12:00:00.00a" / "Enter new time:"; Enter keeps it | `[M]` |
| `TIME 12:34:56`, `TIME 7` | accepted; with no clock (CF-3300, VG-8020 + HBD-F1) the next `TIME` still shows 12:00:00.00a | `[M]` `[P]` |
| NMS 8250 (clock) | `TIME` shows the clock's time, e.g. ` 2:04:55.00p` (12-hour, hour space-padded, `a`/`p`); after `TIME 7`, a later `TIME` showed ` 7:01:00.00a`: the time was set and the clock runs on | `[M]` |
| `TIME 25:00` | "Invalid time" and "Enter new time:" again | `[M]` |
| an answer longer than 12 characters | the first 12 are taken; each key more rings the bell and is not shown (`1234567890ABCDEFGHIJ` → `1234567890AB`) | [M [date_answer_20261217.out](../../evidence/date_answer_20261217.out)] |

#### Accepted forms [M [cmd_open_misc_20261203.out](../../evidence/cmd_open_misc_20261203.out)]

| input | |
| --- | --- |
| `7:30`, `13`, `12:00a` | accepted; on the NMS 8250 the clock then shows ` 7:30:03.00a`, ` 1:00:03.00p`, `12:00:03.00a` (`13` is 1 p.m.; `a` is read) |
| `23:59:59.99`, `7:30:15.5`, `7.30`, `7:60`, `24` | `Invalid time` (so a hundredths field, or `.` as the separator, is refused) |

The same on the three machines; without a clock the next `TIME` still shows `12:00:00.00a` `[M]`.

The hours, minutes and seconds are two digits each, then an optional `a` or `p`: `12:00a` is midnight (hour 0),
`1:30p` is 13:30, `12p` stays noon. The time is shown in 12-hour form, the hour space-padded, 12 for hour 0 `[M]`.

### How the reference does it

#### How it is set [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out), the calls of cmd_misc and cmd_open_misc]

COMMAND.COM reads the hours, then `:` and the minutes, then `:` and the seconds -- two digits each -- then an
optional `a` or `p` (`12:00a` is hour 0, `1:30p` hour 13, `12p` stays 12), and nothing more: a `.` anywhere
(`7.30`, `23:59:59.99`, `7:30:15.5`) does not parse and never calls the BDOS. Then STIME (2Dh: H the hours, L the
minutes, D the seconds, E = 0) judges the values: `24` and `7:60` reach it and are refused. Either way: CR LF
`Invalid time`, CR LF `Enter new time: `, BUFIN (room for 12 characters, as DATE's). `TIME` alone shows `Current time is` and GTIME's h:mm:ss.cc with
`a` / `p`, the hour space-padded, 12 for 0. The seconds are passed on: `TIME 12:34:56` calls STIME with H = 12,
L = 34, D = 56 (`DE = 3800`, `HL = 0C22`, on the CF-3300 and the VG-8020 + HBD-F1).

### Open

- `TIME 7` then ` 7:01:00.00a` in the first run: here `TIME 7:30` read back ` 7:30:03.00a` 8 s later, so the clock
  runs from the minute set. The seconds reach the BDOS (above); whether the clock keeps them (`TIME 7:30:15` read back
  on the NMS 8250) is not measured `[A]`.
- Whether `TIME` writes the clock chip `[A]`.
- Over-long fields: `TIME 123`, `TIME 7:300` `[A]`.
- `TIME 13p`: whether `p` adds 12 to an hour above 12 `[A]`.

### Measured on

Measured on: National CF-3300 and Philips VG-8020 + HBD-F1 (no clock), Philips NMS 8250 (clock), with Microsoft's
MSX-DOS 1.03 / COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out); the machines
compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)).

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
