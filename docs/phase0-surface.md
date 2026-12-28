<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Phase 0, measurement 2 — the surface of contracts A to D (D-P0SURFACE)

These are the phase-0 lab notes, kept as measured then (2026-12-03 and the days after); the current description of
contracts A to D is the interface pages, [interface/](interface/README.md), built from these notes and measured
further since. A later finding that overturns a conclusion here is noted where it stands. They were
measured with COMMAND.COM 1.08; 1.11 differs in its size and in HL at a program's entry (`$5800`).

Published facts from the MSX2 Technical Handbook (ASCII 1987; the public English text
by Nestor Soriano, 1997), chapter 3 "MSX-DOS", cited `[P §]`. Measured facts cite their run `[M file]`; open ones
are `[A]`. Evidence: [bootin_20261203.out](../evidence/bootin_20261203.out),
[bootin_slide_20261203.out](../evidence/bootin_slide_20261203.out), the zerobas runs
[bootin_report_20261203.out](../evidence/bootin_report_20261203.out),
[bootin_zb_20261203.out](../evidence/bootin_zb_20261203.out) / [bootin_zb2_20261203.out](../evidence/bootin_zb2_20261203.out),
[msxstart_20261203.out](../evidence/msxstart_20261203.out), [absbridge_v8.out](../evidence/absbridge_v8.out),
[commandcom_CF_20261203.out](../evidence/commandcom_CF_20261203.out), [commandcom_HBM2_20261203.out](../evidence/commandcom_HBM2_20261203.out),
[cells_CF_20261203.out](../evidence/cells_CF_20261203.out), [cells_HBM2_20261203.out](../evidence/cells_HBM2_20261203.out),
[cells3_CF_20261203.out](../evidence/cells3_CF_20261203.out), [regshell_CF_20261203.out](../evidence/regshell_CF_20261203.out),
and [phase0-f37d.md](phase0-f37d.md). Probe: [bootin.asm](../probes/dos/bootin.asm) +
[bootin_probe.py](../probes/dos/bootin_probe.py): on a copy of the oracle disk, Microsoft's MSXDOS.SYS is replaced by
ours, so the disk ROM and the disk's own boot sector start it.

## Contract A — boot-in: disk ROM + boot sector → MSXDOS.SYS

The procedure is published `[P 1.3, "Procedure for invoking MSX-DOS"]`: the disk ROM's INIT allocates its work area;
the boot sector is read to `$C000`; `$C01E` is called with carry reset; RAM below 64 KB means Disk BASIC; "the
environment for MSX-DOS is prepared and C01EH is called with a CY flag set. MSXDOS.SYS is loaded from 100H, and the
execution jumps to 100H"; without MSXDOS.SYS, Disk BASIC.

What a MSXDOS.SYS finds at its entry, on the three machines where ours was entered (CF-3300, VG-8020 + HBD-F1, NMS
8250) `[M bootin, bootin_slide]`:

| item | value | |
| --- | --- | --- |
| entry address | `$0100` (a NOP slide past `$0100` was never reached) | `[P]` `[M]` |
| what is loaded | the whole file: 6,493 bytes (2.7 × Microsoft's 2,432) loaded in full | `[M]` |
| BC, HL | the file's length (`$195D` for 6,493 bytes, `$09E2` for 2,530) | `[M]` |
| DE | `$0000` | `[M]` |
| IX | a DPB address: `$F195` CF-3300, `$F196` HBD-F1, `$F197` NMS 8250 | `[M]` |
| IY | `$C0AB` (inside the boot sector's page at `$C000`) | `[M]` |
| SP | `$F51F` | `[M]` |
| AF | `$0142`: A = 01h, F = 42h (Z and N set) | `[M]` |
| interrupts | off | `[M]` |
| slots | pages 0, 2, 3: page 3's RAM slot; **page 1: the disk ROM** (CF-3300 3-1, HBD-F1 slot 1, NMS 8250 3-3) | `[M]` |
| RDSLT `$000C` | works: reads our own byte from page 3's slot | `[M]` |
| `$F37D` | works: version → A = 22h, HL = `$0022` | `[M]` |
| `$0005` | **not set up**: `$0005`-`$0007` read `00 00 00` at entry and after each call (CF-3300). A call there runs through page 0's bytes; it came back with A = 03h, HL = `$04DB` / `$04DA`, no BDOS answer. (Corrected 2026-12-03: the first run's "HL = `$0022`" was HL left by the `$F37D` call made just before; zerobas questioned it.) | `[M` [standin_zb_order231_20261203.out](../evidence/standin_zb_order231_20261203.out), [standin_zb_order321_20261203.out](../evidence/standin_zb_order321_20261203.out)`]` |

So the disk ROM's "environment for MSX-DOS" provides RDSLT and `$F37D`, but **no `$0005`**; MSXDOS.SYS installs its
own page 0 and moves itself up `[P 1.3]`. What MSXDOS.SYS does in that move (page 1 to RAM, its
kernel at `$D606`, `$0006`) is the part not yet measured `[A]`.

**Machines where ours was not entered:**

- **VG-8020 + NMS 1200:** never reached our file, as Microsoft's MSX-DOS never boots there in openMSX
  ([phase0-f37d.md](phase0-f37d.md) rule 10) `[M bootin_slide]` -- an openMSX extension bug, since corrected (rule 10); not measured again `[A]`.
- **zerobas's disk ROM:** loads our file at `$0100` and enters it. **Superseded by the pinned runs below**: the first
  runs used the shared machine zerobas reinstalls during its own work. With RDSLT as our first call, it resets and boots
  again every 3.5 s (a breakpoint on our own entry fired 7 times in 25 s in a session check); with `$F37D` first, it is
  entered once and page 0 then shows slot 1, an empty slot, for the rest of the minute [M
  [bootwatch_20261203.out](../evidence/bootwatch_20261203.out), the kept probe
  [bootwatch_probe.py](../probes/dos/bootwatch_probe.py)].
  **Pinned** (machine ZBDOS_91afb407d, built by [zb_machine.py](../probes/dos/zb_machine.py) from zerobas's pushed
  commit 91afb407d; the same program on the CF-3300; driver [runs/standin_zb.sh](../probes/dos/runs/standin_zb.sh)):
  calls `$F37D`, `$0005`, RDSLT in that order: entered at `$0100` 17 times in 60 s, every 3.55 s (the CF-3300: once);
  RDSLT, `$F37D`, `$0005` or `$0005`, `$F37D`, RDSLT: entered once, then page 0 shows slot 0 (the main ROM) from 8 s to 60 s
  (the CF-3300: once, page 0 RAM again from 15 s) [M [standin_zb_watch_20261203.out](../evidence/standin_zb_watch_20261203.out),
  [standin_zb_watch123_20261203.out](../evidence/standin_zb_watch123_20261203.out),
  [standin_zb_watch321_20261203.out](../evidence/standin_zb_watch321_20261203.out)]. The re-entering order includes
  a call to the empty `$0005`, a fault of the program's own; the entry state matched zerobas's report (DE = `$0001`,
  F = 44h against the CF-3300's 0 and 42h) [M [standin_zb_order231_20261203.out](../evidence/standin_zb_order231_20261203.out), [standin_zb_order321_20261203.out](../evidence/standin_zb_order321_20261203.out)]. Our code then resets the machine with its first
  call out: RDSLT (`$000C`) in one order, `$F37D` in the other `[M bootin_report]`. Two later runs of the same file
  entered without our record surviving `[M bootin_zb, bootin_zb2]`: not reproducible as one behaviour. Microsoft's
  MSXDOS.SYS boots on zerobas (it never calls those before setting up its own page 0). Reported to zerobas.

## MSXDOS.SYS's own start: its calls into the ROMs

Ruling 2026-12-03: Microsoft's code calling the ROMs is a call on an external interface; targets and registers may be
recorded. [msxstart_probe.py](../probes/dos/msxstart_probe.py) boots an unmodified copy of the oracle disk and, from
MSXDOS.SYS's entry (`$0100`, RAM in page 0) to COMMAND.COM's start (the next such arrival), records every move of
control from RAM into a ROM: target, slot, registers. A move with SP two higher than the step before is a return into
a ROM that had called RAM code, counted and not given an address [M [msxstart_20261203.out](../evidence/msxstart_20261203.out)].

| target | ROM | calls (CF / HBD-F1 / NMS 8250) | registers at the first call (CF-3300) | published? |
| --- | --- | --- | --- | --- |
| `$4030` | disk | 1 / 1 / 1 | BC = `$0980` (its own length), HL = `$F1C9`, IX = `$F195` | no |
| `$5454` | disk | 53 / 53 / 53 | E = the character (the banner) | no |
| `$00A2` | BIOS | 53 / 53 / 53 | CHPUT, reached from `$5454` | yes (BIOS) |
| `$0038`, `$0030` | BIOS | 19+21 / 5+7 / 7+8 | the interrupt; `$0030` then reaches each ROM's own timer routine (`$782B` / `$78B7` / `$7900`) | yes (BIOS) |
| `$50A9` | disk | 1 / 1 / 1 | HL = `$D606` (its kernel's base), DE = `$DC80`, IX = `$F195` | no |
| `$4462` | disk | 1 / 1 / 1 | HL = `$CE3C`, DE = `$DC5B`, IX = `$F1AA` | no |
| `$5604` | disk | 1 / 1 / 1 | HL = `$DC5C`, DE = `$F2B9` | no |
| `$4013` | disk | 1 / 1 / 1 | DSKCHG | yes (MSX2 TH, disk ROM entries) |
| `$47B2` | disk | 1 / 1 / 1 | (loads COMMAND.COM: the window closes after it) | no |
| `$4010` | disk | 2 / 2 / 2 | DSKIO, HL = `$0100` | yes |
| `$402D` | disk | 1 / – / 1 | HL = `$0100` | no |

**Microsoft's MSXDOS.SYS calls the same unpublished disk-ROM addresses, in the same order and with the same registers,
on three vendors' disk ROMs** (National, Sony, Philips) `[M]`: a de-facto interface, not one ROM's internals. Only the
timer routines' addresses differ, and those are reached from the BIOS's interrupt hook, not called by Microsoft's code.

**The CF-3300 question (phase0-f37d.md rule 18) is not answered by `$4030` + `$50A9`:** our stand-in calling both, with
Microsoft's registers, before putting RAM in page 1, still hangs on every absolute sector call [M
[absbridge_v8.out](../evidence/absbridge_v8.out)]. The remaining candidates (`$4462`, `$5604`, what `$F37D` leads to
after a DOS boot) take arguments that point into Microsoft's kernel `[A]`. (Later resolved, 2026-12-15: the hang was
our stand-in's own slot routines leaving SLTTBL stale, [phase0-f37d.md](phase0-f37d.md) rule 18; none of these
candidates was needed.)

## `$0005` under MSX-DOS: MSXDOS.SYS's dispatch into the disk ROM's BDOS

Rulings 2026-12-03: Microsoft's code calling the ROMs is an external interface; Joost approved explicitly the hop from
MSXDOS.SYS's code into the ROMs' RAM-resident routines. [bdosmap.asm](../probes/dos/bdosmap.asm) calls 41 rows of
MSX-DOS 1 functions through `$0005` from a .COM; [bdosmap_probe.py](../probes/dos/bdosmap_probe.py) records, per row,
every call into a ROM from RAM code outside the TPA, MSXDOS.SYS's calls into the ROMs' RAM-resident routines, and its
entries into a ROM made by RET (told from real returns: a real return matches an earlier call out of that ROM at the
same stack depth). Nothing inside MSXDOS.SYS's own code is recorded [M [bdosmap_CF_20261203.out](../evidence/bdosmap_CF_20261203.out),
[bdosmap_HBM2_20261203.out](../evidence/bdosmap_HBM2_20261203.out)].

**Every function:** MSXDOS.SYS calls `$F368` (the disk ROM's RAM routine that puts the disk ROM in page 1), **enters
the disk ROM's BDOS by RET at a function-specific address**, and at the end calls `$F36B` (RAM back in page 1). The
ROM's own calls go through the BIOS's inter-slot routine `$F38C` (CHPUT, CONST, DSKIO `$4010`, DSKCHG `$4013`) and,
for files, the disk ROM's `$5604`. **The entries, identical on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250:**

| function | entry | function | entry | function | entry |
| --- | --- | --- | --- | --- | --- |
| 0C VERSION | `$41EF` | 1B ALLOC | `$505D` | 23 FSIZE | `$501E` |
| 19 CURDRV | `$50C4` | 11 SFIRST | `$4FB8` | 24 SETRND | `$50C8` |
| 18 LOGIN | `$504E` | 12 SNEXT | `$5006` | 21 RDRND | `$4788` |
| 0E SELDSK | `$50D5` | 0F FOPEN | `$4462` | 27 RDBLK | `$47B2` |
| 1A SETDTA | `$5058` | 14 RDSEQ | `$4775` | 10 FCLOSE | `$456F` |
| 2A GDATE | `$553C` | 16 FMAKE | `$461D` | 15 WRSEQ | `$477D` |
| 2C GTIME | `$55DB` | 26 WRBLK | `$47BE` | 22 WRRND | `$4793` |
| 2E VERIFY | `$55FF` | 28 WRZER | `$47D1` | 17 FREN | `$4392` |
| 0B CONST | `$543C` | 2F RDABS | `$46BA` | 30 WRABS | `$4720` |
| 02 CONOUT | `$53A7` | 2B SDATE | `$5552` | 2D STIME | `$55E6` |
| 06 DIRIO | `$5454` | 0D DSKRST | `$509F` | | |

**Registers at the entry** (CF-3300): C = the function, B = the entry's low byte (MSXDOS.SYS takes the entry from a
table); DE and HL as the caller passed them (SETDTA's DE, RDABS's DE / HL, CONOUT's E), **except for the FCB
functions, where DE = `$DA40`: MSXDOS.SYS hands the ROM a copy of the caller's FCB in its own memory**, not `$005C`
(how a page-0 FCB is bridged); IX and IY are the caller's. Further RET targets in some rows (`$5087`, `$7497`, `$4348`,
`$4F65`, `$7758`, `$42F6`) carry IX = `$4010` / IY = `$0314` or DPB pointers: returns from the ROM's own inter-slot calls,
not entries.

**STROUT** (09h) is entered by RET at `$F1C9`, a disk-ROM RAM routine (B = `$C9`, DE = the string), which prints each
character through the ROM's `$53A8`. **FDEL**'s entry is not visible: for the FCB functions MSXDOS.SYS calls `$F368`
with BC = 0, and FDEL's work starts in a disk-ROM RAM routine reached without a recorded transition `[A]`.

MSXDOS.SYS's start calls are the same table: `$4462` FOPEN and `$47B2` RDBLK load COMMAND.COM, `$5454` DIRIO prints
the banner. STROUT and FDEL enter by another path (via a disk-ROM RAM routine into `$53A8` / `$5604`) `[A]`; when the
FCB copy goes back to the caller `[A]`.

## Contract C — what a program receives from COMMAND.COM, measured

[args.asm](../probes/dos/args.asm) / [args_probe.py](../probes/dos/args_probe.py) record a .COM's entry state and the
FCBs and tail it gets, for 25 command lines, on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250: **identical on
all three**, IX aside (each ROM's own DPB address) [M [args_20261203.out](../evidence/args_20261203.out)].

| item | value |
| --- | --- |
| registers at entry | AF = `$0044`, BC = `$581A`, DE = `$0080`, HL = `$0000`, IX = a DPB address, IY = `$DA40` |
| SP, and the word on its top | `$D529`; `$0000` (a RET goes to `$0000`, the warm boot) |
| interrupts; slots | on; all four pages RAM (page 3's slot) |
| `($0006)` | `$D606` |
| FCB names | upper-cased, cut to 8.3, `*` filled with `?` to the field's end |
| FCB drive byte | 0 none, 1 `A:`, 2 `B:`, FFh a drive that does not exist (`C:`, `x:`) |
| between arguments | space, `,`, `;`, `=`, `+` separate; `/` takes the next character with it (`/SW` → `W`); `"` ends the parse (both FCBs blank) |
| inside a name | `<`, `>`, `|`, `:` (when not a drive) stay part of it; a second dot ends the extension (`1.2.3` → `1`.`2`) |
| the tail at `$0080` | length byte, then the text after the command's name exactly as typed (case, spaces), then CR |
| the command's own name | `A:ARGS` and a leading space both run ARGS |
| batch parameters | `ARGS %1 %2 %0` run as `ARGB one two` gives the tail ` one two ARGB` |

## Contract C — page 0's slot routines for a program, measured

[pg0.asm](../probes/dos/pg0.asm), run from the prompt through [args_probe.py](../probes/dos/args_probe.py) `--asm pg0`,
calls each page-0 slot routine on its own memory only, on all three machines with the same results [M
[pg0_20261203.out](../evidence/pg0_20261203.out)]:

| entry | call | result | interrupts after |
| --- | --- | --- | --- |
| `$000C` RDSLT | page 3's slot, our byte | the byte (5Ah) | off |
| `$0014` WRSLT | page 3's slot, our byte, E = A5h | written | off |
| `$001C` CALSLT | IY high = page 3's slot, IX = our routine | our routine ran (A = 77h) | off |
| `$0030` CALLF | RST 30h + slot + our routine | our routine ran (A = 66h) | off |
| `$0024` ENASLT | page 3's slot, H = 80h (page 2) | page 2 still answers | off |
| `$001C` CALSLT | the main ROM's slot (EXPTBL), IX = `$009C` CHSNS | Z set (no key) | on |

## Sessions: warm boot, reload, control keys, disk errors

Scripted sessions under Microsoft's MSX-DOS ([session_probe.py](../probes/dos/session_probe.py), scripts and driver in
[runs/](../probes/dos/runs/): `session_ctrl.txt`, `session_reload.txt`, `session_errors.txt`, `sessions.sh`); only the
screen is observed [M [session_ctrl_20261203.out](../evidence/session_ctrl_20261203.out),
[session_reload_20261203.out](../evidence/session_reload_20261203.out),
[session_errors_20261203.out](../evidence/session_errors_20261203.out)]. The table is read from the CF-3300's run.
The VG-8020 + HBD-F1 and the NMS 8250 ran the same scripts and show the same kinds of prompts, but the per-step screen
snapshots overlap, so their counts differ and they have not been compared step by step `[A]`.

| situation | what happens |
| --- | --- |
| function 00h from a .COM | back at `A>`, no banner: the warm boot |
| COMMAND.COM missing when it must be reloaded | "Insert DOS disk in default drive / and strike any key when ready"; a key with it still missing repeats the prompt; with a disk that has it, a key reloads it and returns to `A>` (the Handbook's text is "INSERT A DISKETTE": wording is free, keys and result are not) |
| Ctrl-S during DIR | output stops; any key resumes it |
| Ctrl-C during DIR | `^C`, the listing stops, back at the prompt |
| Ctrl-C at PAUSE's "Strike a key when ready" | `^C` echoed `[A: what follows]` |
| Ctrl-P | printer echo on: output stops while no printer is ready (as `$F23B` = 01) |
| a disk read with no disk | "Not ready error reading drive A / Abort, Retry, Ignore?" |
| R | retries: the same prompt while the disk is out; the command goes on once it is back |
| I | ignores this sector: with the disk still out, the next read gives the same prompt |
| A | ends the command: back at `A>` |

Open: Ctrl-C in the middle of TYPE's output (the run's Ctrl-C came after the file had been shown), what follows
Ctrl-C at PAUSE and inside a batch file, the write errors (write protect) `[A]`. The harness loses some keys typed
right after a disk-heavy command (DEL, I): its prompt detection is not yet exact there.

## Contract C — what a program sees (published part)

| item | | |
| --- | --- | --- |
| `$0000`-`$00FF` "system scratch area", used "for exchanging data with other programs" | `[P 1.3]` |
| `$0005`: the BDOS entry; function number in C | `[P 4]` |
| `($0006)`: the TPA's end; MSXDOS.SYS always lies above it | `[P 1.3]`; `$D606` on CF-3300, HBD-F1, NMS 8250 `[M phase0-f37d rule 14]` |
| `$005C` / `$006C`: the first two command-line parameters as FCB drive + name + extension | `[P 2.4]` |
| `$0080`: the default DMA; the command line's tail as length + text | `[P 2.4]`; DMA reset to `$0080` at system reset and by DSKRST `[P 4]` |
| `$0100`: where an external command is loaded and called; it ends with RET | `[P 2.4]` |
| function 00h: "the system is reset by jumping to 0000H" | `[P 4]` |
| console input: Ctrl-C ends the program (system reset), Ctrl-P / Ctrl-N printer echo on / off, Ctrl-S pause | `[P 4, function 0Ah's text]` |
| version (0Ch): HL = `$0022` | `[P 4]` |
| the slot routines at `$000C`-`$0030` and `$0038` under MSX-DOS | not in chapter 3 `[A]`; zerobas measured programs calling them under DOS |

## Contract D — what COMMAND.COM and MSXDOS.SYS use of each other, measured

Ruling 2026-12-03: their calls on each other (targets, registers) and the addresses of cells one reads or writes in
the other's memory may be recorded. [commandcom_probe.py](../probes/dos/commandcom_probe.py) boots an unmodified copy of
the oracle disk with two programs of ours (TINY.COM prints a character and returns; CLOBBER.COM zeroes `$0200` up to 64
bytes below its stack and returns), types: Enter at the date, `TINY`, `DIR`, `CLOBBER`, `DIR`, and records from
COMMAND.COM's start. Only accesses to a page showing RAM count, so a ROM reading itself is never recorded [M
[commandcom_CF_20261203.out](../evidence/commandcom_CF_20261203.out),
[commandcom_HBM2_20261203.out](../evidence/commandcom_HBM2_20261203.out)]. The same on the CF-3300, the VG-8020 +
HBD-F1 and the NMS 8250, where `$0006` = `$D606` on all three:

| item | value | |
| --- | --- | --- |
| COMMAND.COM's calls out of the TPA | only `$0005` (plus interrupts); no direct ROM call | `[M]` |
| an external command's RET | goes to `$0000` (the return address its caller left) | `[M]` |
| MSXDOS.SYS's check after it | reads `$C300`-`$D345`: COMMAND.COM's resident part, the checksum the Handbook describes `[P 1.3]` | `[M]` |
| re-entry, part intact | MSXDOS.SYS enters COMMAND.COM at `$C300` | `[M]` |
| re-entry, part destroyed (CLOBBER) | COMMAND.COM is reloaded and entered at `$0100`; it then writes `$D613`-`$D618` and `$DBFE`-`$DBFF` again | `[M]` |
| cells COMMAND.COM writes in MSXDOS.SYS's memory | at its start: `$D613`-`$D618`, `$D61A`, `$D62F`-`$D63B`, `$DBFE`-`$DBFF` | `[M]` |
| cells COMMAND.COM reads there | `$D619`, `$D61A` (every command) | `[M]` |
| disk-ROM work-area cells it uses | `$F23B` (read and written every command), `$F30E` (DIR, start), `$F338` (start) | `[M]` |
| published cells it reads | `$0007`, `$005C`-`$005D`, `$0081`; `$F3B0` LINLEN, `$F3DD` CSRX (MSX2 TH appendix 4) | `[M]` |
| page 0 it writes | `$005C`-`$007C` (the two FCBs), `$0080`-`$0081` (the tail) before running a command | `[M]` `[P 2.4]` |
| BDOS functions used | 02, 09, 0A, 0E, 0F, 11, 12, 19, 1A, 1B, 27, 2A in this session | `[M]` |

### What the cells mean

Each cell's meaning comes from its effect: our own bytes are written into it at the start of a phase (`--poke`), and
the change shows in what may be recorded -- where MSXDOS.SYS enters COMMAND.COM, which range it reads, the screen. No
value Microsoft's code put there is read [M [cells_CF_20261203.out](../evidence/cells_CF_20261203.out)]:

| cell | meaning | the experiment (before TINY unless said) |
| --- | --- | --- |
| `$D613`/`$D614` | **start of COMMAND.COM's checksummed area** (`$C300`) | `$C400` written: MSXDOS.SYS reads `$C400`-`$D445` instead, finds a mismatch, reloads COMMAND.COM |
| `$D615`/`$D616` | **its length** (`$1046`) | `$C400` written: MSXDOS.SYS reads from `$C300` on past the TPA's top; zeroing all six bytes the same |
| `$D617`/`$D618` | **the checksum** | `$C400` written: the same `$C300`-`$D345` read, a mismatch, a reload (entered at `$0100`) |
| `$D619` | **a batch file is running** | FFh written: the next prompt is "Insert disk with batch file / and strike any key when ready" |
| `$D61A` | not visible with FFh or 01 | COMMAND.COM writes it at its start and reads it every command `[A]` |
| `$D62F`-`$D63B` | **the running batch file's FCB** (not the reload's file) | `TEST    BAT` written there with `$D619` = FFh, then `REM`: COMMAND.COM reads and runs TEST.BAT's next line (`TINY`). `TINY    COM` there before CLOBBER: COMMAND.COM is still the one reloaded `[M cells3]` |
| `$D61B`-`$D658` | the batch's state | running a batch file writes `$D619` and all of it `[M cells3, B0]`; it reaches `$D6D4` with a full command line (2026-12-15, [shell.md](interface/shell.md)) |
| `$DBFE`-`$DBFF` | stack | COMMAND.COM is entered with SP = `$DC00` `[M cells3: IN C300 ... SP=DC00]` |
| `$F30E` | **the date format** DIR uses: 0 YY-MM-DD, 1 M-DD-YY, 2 DD-MM-YY | written before DIR: `02-04-11` / ` 4-11-02` / `11-04-02` `[M cells3]` |
| `$F338` | 01 before COMMAND.COM starts: nothing visible | `[M cells3, F4]` `[A]` |
| `$F23B` | **printer echo on** (Ctrl-P) | 01 written before DIR: the "D" echoes and output stops, waiting for a printer that is not there |

The checksum's length counts **words**: our own block registered with length 14 made MSXDOS.SYS read 28 bytes
(`$B000`-`$B01B`) [M [regshell_CF_20261203.out](../evidence/regshell_CF_20261203.out)], so COMMAND.COM's
`$C300`-`$D345` is `$0823` words. At COMMAND.COM's re-entry HL = `$C300`, the start it registered.

The start, the checksum and the batch flag were repeated on the VG-8020 + HBD-F1 and the NMS 8250 with the same effect
[M [cells_HBM2_20261203.out](../evidence/cells_HBM2_20261203.out)]. In the same runs **DIR shows dates per machine**:
`02-03-25` without a time on the CF-3300, ` 3-25-02  6:03p` on the HBD-F1 and the NMS 8250; COMMAND.COM reads `$F30E`
during DIR, the likely source `[A]`. (By the 2026-12-02 ruling DIR's layout is presentation; its dates are not.)

**The checksum and the re-entry, from our own registered block** ([regshell.asm](../probes/dos/regshell.asm), driver
[runs/reg.sh](../probes/dos/runs/reg.sh)): with the length in words, MSXDOS.SYS reads exactly our 14 bytes
(`$B000`-`$B00D`); the **16-bit sum of the little-endian words** is accepted -- MSXDOS.SYS then runs our block at **the
registered start** (`$B000`: our routine's "R" appears) -- while a byte sum (and three other candidates) is rejected
and COMMAND.COM reloaded, entered at `$0100` with **BC = HL = `$1980`, COMMAND.COM's length** (as MSXDOS.SYS's own
entry gets its length) [M [regshell_words_CF_20261203.out](../evidence/regshell_words_CF_20261203.out),
[regshell_words2_CF_20261203.out](../evidence/regshell_words2_CF_20261203.out)]. The tracer logged no entry at
`$B000`: an entry made by RET counts as a return under its SP rule; the screen shows it.

So COMMAND.COM **registers its own checksum** -- where, how long, what -- in MSXDOS.SYS's memory, and MSXDOS.SYS checks
it after every program: our COMMAND.COM on Microsoft's MSXDOS.SYS can register whatever area it keeps resident, and our
MSXDOS.SYS must honour the same three words for Microsoft's COMMAND.COM.

So, for mixing:
- **Microsoft's COMMAND.COM on our MSXDOS.SYS** needs: `$0005`; our kernel's cells at `$D613`-`$D63B` and `$DBFE`-`$DBFF`
  with the meanings above; the warm path `$0000` → check `$C300`-`$D345` → enter `$C300`, or reload and
  enter `$0100`; and the disk-ROM cells `$F23B`, `$F30E`, `$F338` as the ROM keeps them `[M]`. The cells' meanings are
  the next measurement `[A]`. (Measured since: COMMAND.COM's cells reach `$D6D4`, its batch area;
  [shell.md](interface/shell.md).)
- **Our COMMAND.COM on Microsoft's MSXDOS.SYS** registers its own resident area and checksum at `$D613`-`$D618`, keeps
  the batch flag at `$D619`, and re-enters at the address MSXDOS.SYS jumps to after a passing check (`$C300` for
  Microsoft's: how that address is chosen is open) `[A]`. (Since: it is the start COMMAND.COM registers in
  `$D613`-`$D614`, [shell.md](interface/shell.md).)

## Contract D — MSXDOS.SYS and COMMAND.COM (published part)

| item | |
| --- | --- |
| MSXDOS.SYS loads COMMAND.COM from `$0100` and jumps to its start; COMMAND.COM moves itself up | `[P 1.3]` |
| no COMMAND.COM: "INSERT A DISKETTE" and a wait for the right disk | `[P 1.3]` |
| after an external command's RET, MSXDOS.SYS checks COMMAND.COM by a checksum and reloads it when destroyed | `[P 1.3]` |
| first boot: AUTOEXEC.BAT runs as a batch file | `[P 1.3]` |
| disk errors: "Abort, Retry, Ignore?", keys A, R, I; "Bad FAT" | `[P 2.1]` |

## Open (as of phase 0)

Each point below was measured later or carried into an interface page's Open list ([interface/](interface/README.md)).

- **What MSXDOS.SYS's start sets** (page 1 RAM, `$0005`, `$0006`, page 0) beyond its ROM calls above `[A]`; and on the
  CF-3300, which of them its ROM needs for `$F37D` from a full-RAM environment (rule 18) `[A]`.
- `$D61A`, `$D62F`-`$D63B`, `$DBFE`-`$DBFF`, `$F30E`, `$F338`, and how MSXDOS.SYS chooses `$C300` as the re-entry
  address `[A]`.
- Ctrl-C, function 00h, and what a .COM program sees at its entry (registers, stack) `[A]`.
- The inventory of page 0 after MSXDOS.SYS's start: which entries answer as what `[A]`.
