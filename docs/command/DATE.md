<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `DATE` — show or set the date

`DATE` shows the date and lets you change it. New files get this date.

```
DATE [date]
```

```
A>DATE
Current date is Tue 12-01-2026
Enter new date:
```

Type a new date, or just press Return to keep this one. `DATE 2-3-85` sets the date at once.

**The order of day, month and year is the machine's own.** Look at how `DATE` shows it, and type it the same way:

| the machine shows | you type | for example |
| --- | --- | --- |
| `Tue 12-01-2026` | month-day-year | `DATE 2-3-85` is 3 February 1985 |
| `Sun 84-01-01` | year-month-day | `DATE 85-2-3` is 3 February 1985 |

- The year can be two digits (80 to 99 is 1980 to 1999, 00 to 79 is 2000 to 2079) or four.
- `-`, `/` and `.` all work between the numbers. Use `-` or `.` on a Philips NMS 8250: there `3/3/85` became 3 January.
- When the year comes last you can leave it out.
- A machine without a clock forgets the date when it is switched off, and asks for it at each start. An
  [AUTOEXEC.BAT](batch.md#a-batch-file-that-runs-by-itself) skips that question.

`Invalid date`: there is no such date, or the order is the other one. You are asked again.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `DATE` | "Current date is" + weekday + date, then "Enter new date:"; Enter alone keeps the date | `[M]` |
| the date shown, date format 0 (CF-3300) | `Sun 84-01-01` at the power-on width (29), `Sun 1984-01-01` from width 30 up (YY-MM-DD, zero-padded) | `[M]` |
| the date shown, date format 1 (VG-8020 + HBD-F1, NMS 8250) | `Sun  1-01-1984`, `Thu 12-03-2026` (MM-DD-YY, month space-padded; four-digit year at their widths) | `[M]` |
| `DATE 85-02-03`, format 0 | sets it: the next `DATE` shows "Sun 85-02-03" (the weekday computed) | `[M]` |
| `DATE 2-3-85`, format 1 | sets it (back at the prompt) | `[M]` |
| `DATE 2-3-85` on format 0, `DATE 85-02-03` on format 1, `DATE 13-13-13` | "Invalid date" and "Enter new date:" again; Enter keeps the old date | `[M]` |
| NMS 8250 (clock) | `DATE` shows the clock's date (the host's date under openMSX) | `[M]` |
| an answer longer than 12 characters | the first 12 are taken; each key more rings the bell and is not shown (`85-3-3XXXXXXXXX` → `85-3-3XXXXXX`, taken) | [M [date_answer_20261217.out](../../evidence/date_answer_20261217.out)] |

The input's order follows the machine's date format: YY-MM-DD on the CF-3300, MM-DD-YY on the two Philips
machines. The MSX2 Technical Handbook's `<month>-<day>-<year>` example is format 1's order, refused on the CF-3300
`[M]` `[P]`. **DATE's shown year: its digits follow the line width, not the date format**: two digits at width 29, four
from 30 up -- the CF-3300 shows `84-01-01` at its power-on width 29 and `1984-01-01` after `MODE 30` / `31` / `32` /
`40`, `84-01-01` again after `MODE 29`; the machines that start wider show four digits throughout [M [cmd_datewidth_20261213.out](../../evidence/cmd_datewidth_20261213.out), [cmd_datewidth2_20261213.out](../../evidence/cmd_datewidth2_20261213.out)].
A machine with a clock skips the date prompt at a cold start ([command-line.md](command-line.md)) `[M]`. The date
stamps files written afterwards ([COPY.md](COPY.md)).

#### Separators, years, ranges [M [cmd_open_date_20261203.out](../../evidence/cmd_open_date_20261203.out)]

| input | CF-3300 (format 0, YY-MM-DD) | VG-8020 + HBD-F1, NMS 8250 (format 1, MM-DD-YY) |
| --- | --- | --- |
| `-`, `/`, `.` between the fields | all accepted, in the machine's order (`85/3/3`, `85.3.3`) | all accepted (`3/3/85`, `3.3.85`; but see the NMS 8250 below) |
| the other machine's order | `Invalid date` | `Invalid date` |
| two-digit years | 80-99 → 1980-1999, 00-79 → 2000-2079 (`79-3-3` shows Fri: 2079-03-03; `0-3-3` Fri: 2000) | the same (`3-3-79` → 3-03-2079, `1-1-80` → 1-01-1980) |
| four-digit year | `2001-3-3` → 01-03-03 (Sat 2001) | `3-3-2001` → 3-03-2001; `2001-3-3` refused |
| a long last field | `3-3-2001` → 2003-03-20: the day takes two digits, the rest is ignored | |
| 30 February, `13-13-13` | `Invalid date` | `Invalid date` |
| 31 December | accepted | accepted |

**The NMS 8250's `3/3/85`.** On the NMS 8250, Microsoft's MSX-DOS 1.03 set **3 January 1985** for `DATE 3/3/85`
(shown `Thu  1-03-1985`) in both runs, while `3.3.85` set 3 March; the VG-8020 + HBD-F1 set 3 March for both `[M]`.
This is the reference's behaviour as measured; its cause is open `[A]`.
zerobas-dos: ours shows the same 3 January on the NMS 8250 -- cmd_open_date agrees with Microsoft's screens on all
four machines ([m3_both_judge2_20261216.out](../../evidence/m3_both_judge2_20261216.out)).

**A missing year** [M [m2_datequirk_20261216.out](../../evidence/m2_datequirk_20261216.out), cmd_open_date]: when
the year comes last (format 1), a line that ends after the second field -- or goes on with anything but a separator
(`3-3x`, and `3-123`: the day takes two digits) -- keeps the current year. When the year comes first (format 0), such
a line (`85-3`) is `Invalid date`.

**A refused line no longer spoils the next answer** (COMMAND.COM 1.11, D-CMD111): after any "Invalid date", Enter
keeps the date and ends DATE, and a valid answer is set and ends it. Under 1.08 some refused lines left a state
behind, and the answer after them got another "Invalid date" whatever it was -- an Enter did not keep the date, a
valid date was set but still called invalid (`12345`, then `85-3-3`) [M [date_answer_20261217.out](../../evidence/date_answer_20261217.out),
[cmd111_20261219.out](../../evidence/cmd111_20261219.out)]; what 1.08 did is below.

### How the reference does it

The date format is the system cell `$F30E` (0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY). The year's digit count follows the
line width (LINLEN); this page first tied it to the date format and was corrected on 2026-12-13 after cmd_datewidth.

#### How it is set: the fields, then the BDOS [M [m2_slice4_20261216.out](../../evidence/m2_slice4_20261216.out), the calls of cmd_misc and cmd_open_date]

COMMAND.COM reads three numbers in the machine's order with `-`, `/` or `.` between them -- a month or a day two
digits at most, the year four (so `3-3-2001` on the CF-3300 is day 20, and on format 1 `2001-3-3` stops at the
month's third digit) -- and leaves the rest of the line unread. A year below 100 becomes 1980-2079. Then SDATE
(2Bh: HL the year, D the month, E the day) **judges the values**: `85-2-30`, `13-13-13` and the other machine's order
reach the BDOS and are refused there; a line that does not parse (`2001-3-3` on format 1) never calls it. Either way:
`Invalid date` (on the row after the line: BUFIN's CR, then LF), CR LF `Enter new date: `, BUFIN, LF; an empty
answer keeps the date. (1.08: CR LF after BUFIN, and CR LF before `Invalid date`.) The same loop is the cold
start's date prompt.

#### A missing year, and what a line that stops leaves behind [M [m2_datequirk_20261216.out](../../evidence/m2_datequirk_20261216.out), cmd_open_date]

A missing year (format 1) is taken from GDATE: GDATE, then SDATE with the current year.

**COMMAND.COM 1.08 only** (1.11 leaves no state: an empty answer after any of these keeps the date and ends DATE;
cmd_open_date's answers, D-CMD111). Two places where a line can stop parsing left a state behind, and the next empty
answer was then not "kept":

| the line stops | year last (format 1) | year first (format 0) |
| --- | --- | --- |
| no digit at all (`x`) | nothing left | nothing left |
| after the first field, no separator (`3`, `3x`, `2001-3-3`; `85`, `85x`, `12345`) | the empty answer: GDATE, then SDATE with a month and day never set (DE = `D30D`), refused | the empty answer: "Invalid date", no call |
| no digit for the second field (`3-`, `85-`) | nothing left | nothing left |
| no digit for the third field (`3-3-`, `3-3-x`; `85-3-`) | the empty answer: SDATE with values never set (DE = `D355`, HL = `F459`), no GDATE, refused | nothing left |

Either way "Invalid date" and the question again follow, and the Enter after that keeps the date. The same as
the command's argument and as an answer.

Under 1.08 the state was used by the next answer whatever it was [M [date_answer_20261217.out](../../evidence/date_answer_20261217.out)].
A valid answer is parsed and set first (SDATE, taken), and then the calls of the table's empty answer follow: on
format 1 after `3`, GDATE and a refused SDATE; after `3-3-`, a refused SDATE; on format 0 after `12345`, no call.
Then "Invalid date" and the question again.

The answer is read by BUFIN with room for 12 characters: the disk ROM's BUFIN rings the bell (CHPUT 07h) for each
key past that and does not echo it [M [date_answer_20261217.out](../../evidence/date_answer_20261217.out)]. The
cold start's date prompt is the same question (the C-BIOS recording of cmd_open_misc echoes `BASIC A:HI.B` for a
typed-ahead `BASIC A:HI.BAS`).

zerobas-dos: ours makes the same calls with values of its own in place of those left over in Microsoft's memory --
DE = 0 (a month the BDOS refuses as surely) for every leftover, and for the third-field stop (`3-3-`, `3-3-x`) also
HL = `D454` where Microsoft's has `F459`; refused the same way (m2_datequirk, its "ours" sections).

### Open

- Date format 2 (DD-MM-YY): no machine measured has it; taken as format 1 -- the year last -- for the missing-year
  and leftover rules above `[A]`.
- The two-digit year below width 29: only 29 is measured under 30; `MODE 20`, `MODE 10` `[A]`.
- The cause of the NMS 8250's `3/3/85` → 3 January `[A]`.
- Whether the state of a line that stopped survives the end of the command (Ctrl-C at the question, then DATE and
  an empty answer) `[A]`; ours clears it at every DATE and TIME.
- Whether `DATE` on the NMS 8250 writes the clock chip or only DOS's date `[A]`.
- (Settled: the cold-start date prompt follows `$F338`, the clock flag: [shell.md](../interface/shell.md).)

### Measured on

Measured on: National CF-3300 (no clock, date format 0), Philips VG-8020 + HBD-F1 (no clock, date format 1), Philips
NMS 8250 (clock, date format 1), with Microsoft's MSX-DOS 1.03 / COMMAND.COM 1.08, and since 2026-12-19 COMMAND.COM
1.11 (the recorded answers again, D-CMD111; [cmd111_20261219.out](../../evidence/cmd111_20261219.out))
([cmd_misc_20261203.out](../../evidence/cmd_misc_20261203.out), script [cmd_misc.txt](../../probes/dos/runs/cmd_misc.txt);
the machines compared step by step: [compare_20261203.out](../../evidence/compare_20261203.out)).

The examples above that no other session types: [cmd_docs.json](../../tests/recorded/cmd_docs.json).
