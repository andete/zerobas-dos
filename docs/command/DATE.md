<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DATE` — show or set the date

> **Spec:** DRAFT 2 (2026-12-03). CF-3300 (no clock, date format 0), VG-8020 + HBD-F1 (no clock, date format 1), NMS 8250
> (clock, date format 1); COMMAND.COM 1.08 ([cmd_misc_20261203.out](../../scratchpad/cmd_misc_20261203.out), script
> [cmd_misc.txt](../../probes/dos/runs/cmd_misc.txt); compared step by step: [compare_20261203.out](../../scratchpad/compare_20261203.out)).

## Specification

| case | what happens | |
| --- | --- | --- |
| `DATE` | "Current date is" + weekday + date, then "Enter new date:"; Enter alone keeps the date | `[M]` |
| the date shown, format 0 (CF-3300) | `Sun 84-01-01` at the power-on width (29), `Sun 1984-01-01` from width 30 up (YY-MM-DD, zero-padded) | `[M]` |
| the date shown, format 1 (VG-8020 + HBD-F1, NMS 8250) | `Sun  1-01-1984`, `Thu 12-03-2026` (MM-DD-YY, month space-padded; four-digit year at their widths) | `[M]` |
| `DATE 85-02-03`, format 0 | sets it: the next `DATE` shows "Sun 85-02-03" (the weekday computed) | `[M]` |
| `DATE 2-3-85`, format 1 | sets it (back at the prompt) | `[M]` |
| `DATE 2-3-85` on format 0, `DATE 85-02-03` on format 1, `DATE 13-13-13` | "Invalid date" and "Enter new date:" again; Enter keeps the old date | `[M]` |
| NMS 8250 (clock) | `DATE` shows the clock's date (the host's date under openMSX) | `[M]` |

The input's order follows the machine's date format (`$F30E`): YY-MM-DD on the CF-3300, MM-DD-YY on the two Philips
machines. The Handbook's `<month>-<day>-<year>` example is format 1's order, refused on the CF-3300 `[M]` `[P]`. **The
shown year's digits follow the line width (LINLEN), not the date format**: two digits at width 29 or less, four from
30 up -- the CF-3300 shows `84-01-01` at its power-on width 29 and `1984-01-01` after `MODE 30` / `31` / `32` / `40`,
`84-01-01` again after `MODE 29`; the machines that start wider show four digits throughout `[M [cmd_datewidth_20261213.out](../../scratchpad/cmd_datewidth_20261213.out), [cmd_datewidth2_20261213.out](../../scratchpad/cmd_datewidth2_20261213.out)]`. (Corrected
2026-12-13: this page first tied the digits to the date format.) A machine with a clock skips the date prompt at a cold
start ([command-line.md](command-line.md)) `[M]`. The date stamps files written afterwards
([COPY.md](COPY.md)).

### Separators, years, ranges `[M [cmd_open_date_20261203.out](../../scratchpad/cmd_open_date_20261203.out)]`

| input | CF-3300 (format 0, YY-MM-DD) | VG-8020 + HBD-F1, NMS 8250 (format 1, MM-DD-YY) |
| --- | --- | --- |
| `-`, `/`, `.` between the fields | all accepted, in the machine's order (`85/3/3`, `85.3.3`) | all accepted (`3/3/85`, `3.3.85`) |
| the other machine's order | `Invalid date` | `Invalid date` |
| two-digit years | 80-99 → 1980-1999, 00-79 → 2000-2079 (`79-3-3` shows Fri: 2079-03-03; `0-3-3` Fri: 2000) | the same (`3-3-79` → 3-03-2079, `1-1-80` → 1-01-1980) |
| four-digit year | `2001-3-3` → 01-03-03 (Sat 2001) | `3-3-2001` → 3-03-2001; `2001-3-3` refused |
| a long last field | `3-3-2001` → 2003-03-20: the day takes two digits, the rest is ignored | |
| 30 February, `13-13-13` | `Invalid date` | `Invalid date` |
| 31 December | accepted | accepted |

On the NMS 8250, `3/3/85` set **3 January 1985** (shown `Thu  1-03-1985`) in both runs, while `3.3.85` set 3 March;
the VG-8020 + HBD-F1 set 3 March for both `[M]`; the cause is open `[A]`.

### How it is set: the fields, then the BDOS `[M [m2_slice4_20261216.out](../../scratchpad/m2_slice4_20261216.out), the calls of cmd_misc and cmd_open_date]`

COMMAND.COM reads three numbers in the machine's order with `-`, `/` or `.` between them -- a month or a day two
digits at most, the year four (so `3-3-2001` on the CF-3300 is day 20, and on format 1 `2001-3-3` stops at the
month's third digit) -- and leaves the rest of the line unread. A year below 100 becomes 1980-2079. Then SDATE
(2Bh: HL the year, D the month, E the day) **judges the values**: `85-2-30`, `13-13-13` and the other machine's order
reach the BDOS and are refused there; a line that does not parse (`2001-3-3` on format 1) never calls it. Either way:
CR LF `Invalid date`, CR LF `Enter new date: `, BUFIN; an empty answer keeps the date. The same loop is the cold
start's date prompt.

### A missing year, and what a line that stops leaves behind `[M [m2_datequirk_20261216.out](../../scratchpad/m2_datequirk_20261216.out), cmd_open_date]`

When the year comes last (format 1), a line that ends after the second field -- or goes on with anything but a
separator (`3-3x`, and `3-123`: the day takes two digits) -- **takes the year from GDATE**: GDATE, then SDATE with the
current year. When the year comes first (format 0), such a line (`85-3`) does not parse.

Two places where a line can stop parsing **leave a state behind**, and the next empty answer is then not "kept":

| the line stops | year last (format 1) | year first (format 0) |
| --- | --- | --- |
| no digit at all (`x`) | nothing left | nothing left |
| after the first field, no separator (`3`, `3x`, `2001-3-3`; `85`, `85x`, `12345`) | the empty answer: GDATE, then SDATE with a month and day never set (DE = `D30D`), refused | the empty answer: "Invalid date", no call |
| no digit for the second field (`3-`, `85-`) | nothing left | nothing left |
| no digit for the third field (`3-3-`, `3-3-x`; `85-3-`) | the empty answer: SDATE with values never set (DE = `D355`, HL = `F459`), no GDATE, refused | nothing left |

Either way "Invalid date" and the question again follow, and the Enter after that keeps the date. The same as
the command's argument and as an answer. Ours does the same calls with DE = 0 -- a month the BDOS refuses as surely
-- in place of the values left over in Microsoft's memory.

## Open

- Format 2 (DD-MM-YY), on no machine we have: taken as format 1 -- the year last -- for the two rules above `[A]`.
- Whether the state of a line that stopped survives the end of the command (Ctrl-C at the question, then DATE and
  an empty answer) `[A]`; ours clears it at every DATE and TIME.

- The NMS 8250's `3/3/85` → 3 January; date format 2 (no machine measured has it) `[A]`.
- Whether `DATE` on the NMS 8250 writes the clock chip or only DOS's date `[A]`.
- (Settled: the cold-start date prompt follows `$F338`, the clock flag: [shell.md](../interface/shell.md).)
