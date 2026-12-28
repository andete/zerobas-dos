<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `BASIC` — go to Disk BASIC

`BASIC` leaves MSX-DOS and starts the BASIC in your machine, with the disk still there to use.

```
BASIC [program]
```

| example | what it does |
| --- | --- |
| `BASIC` | starts BASIC |
| `BASIC HI.BAS` | starts BASIC, then loads and runs HI.BAS |

To come back to MSX-DOS, type `CALL SYSTEM` (or `_SYSTEM`) in BASIC, with the MSX-DOS disk in the drive. A program can do that too, as its last line.

- Type the whole name: `BASIC HI` does not find HI.BAS.
- `File not found`: there is no such program. You are in BASIC then; `CALL SYSTEM` goes back.
- Save your BASIC program before `CALL SYSTEM`: MSX-DOS uses the same memory.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

### What happens

| case | what happens | |
| --- | --- | --- |
| `BASIC` | the machine's BASIC start screen: "MSX BASIC version 1.0" / "Copyright 1983 by Microsoft" / "N Bytes free" / "Disk BASIC version 1.0" (MSX1); "MSX BASIC version 2.1" / "Copyright 1986 by Microsoft" / "Disk BASIC version 1.0", no bytes-free line (NMS 8250); then `Ok` and the function-key row | `[M]` |
| memory BASIC gets | `PRINT FRE(0)` gives 23430 / 23431 / 23432 (CF-3300 / VG-8020 + HBD-F1 / NMS 8250; on the MSX1 machines the start screen shows the same figure); HIMEM (`$FC4A`) `$DE77` / `$DE78` / `$DE79` | `[M]` |
| the disk in BASIC | `FILES` lists the same disk | `[M]` |
| `CALL SYSTEM` | back at `A>`: no MSX-DOS banner, no date prompt, no "Insert DOS disk" (COMMAND.COM is on the disk) | `[M]` |
| `BASIC HI.BAS` | the start screen, then the program runs (`HI THERE`); its own `CALL SYSTEM` returns to `A>` | `[M]` |
| `BASIC NOFILE.BAS` | the start screen, then `File not found` and `Ok`: BASIC stays | `[M]` |
| `BASIC HI` (no extension) | the start screen, then `File not found`: no `.BAS` is added [M [cmd_open_misc_20261203.out](../../evidence/cmd_open_misc_20261203.out)] | `[M]` |
| afterwards | DOS works as before (`DIR` lists the disk; our file unchanged) | `[M]` |

The start screen and the memory figures are the BASIC ROM's and the disk ROM's, not COMMAND.COM's: COMMAND.COM's part
is to hand over, with the file's name when given `[P]` `[M]` (How the reference does it).

### How the reference does it

What `CALL SYSTEM` finds again is in [shell.md](../interface/shell.md).

**The handover.** COMMAND.COM calls `$F368` (page 1 to the disk ROM) and jumps to **`$4022`** in the disk ROM, with
HL = `$D06E` (in COMMAND.COM's memory, not read by the ROM: below) and SP = `$D529`. **`CALL SYSTEM` reloads
MSXDOS.SYS**: its start code runs again from `$0100` and makes the same first call as at power-on (`$4030` with
BC = `$0980`, HL = `$F1C9`), then jumps into its relocated kernel. The same on the three machines [M [handover_20261214.out](../../evidence/handover_20261214.out)].

**The file name** reaches BASIC in the command tail at `$0080` -- and the FCBs at `$005C` / `$006C` -- which
COMMAND.COM fills first as for any command; the ROM reads none of COMMAND.COM's memory but its stack, so HL = `$D06E`
is not read [M [m2_basic_20261216.out](../../evidence/m2_basic_20261216.out)]. Which of the two, the tail or the
FCB, the ROM reads is not measured: both are set.

**`$F340`, the warm flag, carries both ways.** MSXDOS.SYS's start reads and writes the disk-ROM work cell `$F340`, at
power-on and again when CALL SYSTEM starts it; the BASIC entry (`$4022`, the ROM's code) writes it too, and only the
ROM writes `$F346` (during CALL SYSTEM). By address and writer only, on the CF-3300 and the NMS 8250
[M [m1_f346_20261215.out](../../evidence/m1_f346_20261215.out)]; zerobas found the same by effect (its disk ROM
clears `$F340` at its cold start, MSXDOS.SYS starts warm when it is non-zero). An MSXDOS.SYS that leaves `$F340`
alone breaks both directions: under ours, `BASIC` on the CF-3300 met the disk ROM's own date question ("Enter date")
instead of the start screen, and CALL SYSTEM on the NMS 8250 was "Illegal function call". With `$F340` read at the
start (non-zero: a warm start -- no banner, COMMAND.COM's cells kept, COMMAND.COM loaded again) and set to 01h, both
work, with the same bytes free [M [m1_basic_20261215.out](../../evidence/m1_basic_20261215.out)]; the value
Microsoft's writes is not recorded (another's cell).
zerobas-dos: ours sets `$F340` to 01h, chosen by effect.

zerobas-dos: under our COMMAND.COM on the NMS 8250 / 8255 the prompt after `CALL SYSTEM` used to come one step sooner
than under Microsoft's (the same screens and calls, a timing;
[m2_slice5_judge_20261216.out](../../evidence/m2_slice5_judge_20261216.out)); it no longer shows: cmd_basic agrees on all
four machines ([zb_f349b9a91_20261219.out](../../evidence/zb_f349b9a91_20261219.out)).

### Open

- `CALL SYSTEM` with MSXDOS.SYS or COMMAND.COM missing from the disk `[A]`.
- A binary (`BSAVE`) file, a drive prefix (that run typed it inside BASIC) `[A]`.
- The screen mode and width BASIC starts in, and what DOS shows after `CALL SYSTEM` from SCREEN 2 `[A]`.
- (Settled: how the file name is handed over -- in the tail and the FCBs, How the reference does it.)

### Measured on

Measured on: National CF-3300, Philips VG-8020 + HBD-F1, Philips NMS 8250, with Microsoft's MSX-DOS 1.03 /
COMMAND.COM 1.08 ([cmd_basic_20261203.out](../../evidence/cmd_basic_20261203.out), script
[cmd_basic.txt](../../probes/dos/runs/cmd_basic.txt)).

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).
