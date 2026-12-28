<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# What had to be known before the code was written — the completeness map

Joost, 2026-12-03: "ideally we should have enough information to be able to write all the code just based on it,
with minimal iteration." This page lists every behaviour MSXDOS.SYS and COMMAND.COM must have, with its state.

**How this turned out (2026-12-16).** The map did its job: every row below was measured, or deferred by Joost, before
the build started on 2026-12-14; what stayed open sat in the pages' Open lists. Two parts of the plan were replaced. The acceptance bar is the recorded-answer
comparator ([compare_recorded.py](../tools/compare_recorded.py) against Microsoft's answers recorded on the reference
machines, [tests/recorded/](../tests/recorded/); [dev-workflow.md](dev-workflow.md), "Test strategy"), not spec pages
with rules files taken to FINAL: the pages in [interface/](interface/README.md) and [command/](command/README.md) are
reference descriptions of Microsoft's behaviour, and no rules file was written. And the `[A]` points left on those
pages were measured as each milestone needed them, not before the code ([build-design.md](build-design.md) section 5).
The rows' states below are as of the build's start, updated where a later run changed them.

The states:

- **P** published (MSX2 Technical Handbook, cited on the spec pages);
- **M** measured, black-box, on the references (cited);
- **open** not yet known well enough to code from: each names the probe that will close it.

The plan was: the work is done when no row says open; then each contract gets its spec page with rules files
([spec-method.md](spec-method.md)) and the build follows. Reader pages: [interface/](interface/README.md) (A to D),
[command/](command/README.md) (E); lab notes: [phase0-surface.md](phase0-surface.md) (A, C, D),
[phase0-f37d.md](phase0-f37d.md) (B's background).

## MSXDOS.SYS

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| S1 | entered at `$0100`; entry registers, slots, interrupts | M | phase0-surface A |
| S2 | the ROM's environment at entry (RDSLT and `$F37D` answer; `$0005` is not set up: zeros) | M | phase0-surface A |
| S3 | the de-facto disk-ROM calls at its start, in order, with registers | M (targets, registers) | phase0-surface; their *contracts*: S4 |
| S4 | what each de-facto entry does | M: the BDOS entries are BDOS functions; `$4030` returns the bottom of the disk ROM's RAM, `$50A9` drive B's DPB, `$402D` the disk ROM's slot, `$5604` an upper-casing 11-byte copy, `$F368` / `$F36B` switch page 1 through page-0 ENASLT ([rom-surface.md](interface/rom-surface.md)) (`$50A9`'s HL: the drive table's next free slot) / open: none for the build (the area below drive B's FAT buffer is the ROM's, not examined) | startcall probe |
| S5 | relocation: where its resident part lives (`$D606` up, `$0006`) and what it leaves in page 0 | M (`$0006` = `$D606`; RDSLT, WRSLT and ENASLT answer and leave interrupts off; CALSLT and CALLF leave them as the routine did, D-CALSLTEI) | phase0-surface C |
| S6 | page 1 = RAM after its start; slots a program finds | M (all four pages RAM, page 3's slot, at a program's entry: [program-environment.md](interface/program-environment.md)) | args probe |
| S7 | `$0005`: how MSXDOS.SYS dispatches each function to the ROMs | M: `$F368`, the ROM BDOS entry per function (39 of 41, three vendors identical), registers (FCB copied to `$DA40`), `$F36B` / STROUT measured (via `$F1C9`); FDEL's de-facto entry not seen -- the build reaches FDEL through `$F37D`, measured to answer as `$0005` ([rom-surface.md](interface/rom-surface.md)) (the FCB copy-back: M, 37 bytes, [program-environment.md](interface/program-environment.md)) | phase0-surface |
| S8 | warm boot `$0000`: the checksum check, re-entry or reload | M (range from `$D613`-`$D618`; re-entry at the registered start; reload entered at `$0100` with BC = HL = the file's length) | phase0-surface D |
| S9 | the checksum algorithm | M (16-bit sum of little-endian words; the length in words) | phase0-surface D |
| S10 | reload: which file, from which drive, the prompt when absent | M (prompt, keys, recovery; the default drive) | phase0-surface sessions |
| S11 | Ctrl-C / Ctrl-S / Ctrl-P / Ctrl-N during console calls | M (DIR, PAUSE, Ctrl-P, mid-TYPE; a program's CONIN / BUFIN / 08h / CONOUT end it, DIRIO / 07h return 03h; a printer wait needs CTRL+STOP) | session scripts, progenv |
| S12 | function 00h, and a program's RET | M (both: the warm boot, back at `A>`) | phase0-surface |
| S13 | disk errors: the Abort / Retry / Ignore prompt, keys, what each returns | M (Not ready and write protect: A, R, I; a program's call: A ends it, I returns A = FFh, R goes on once the disk is back) | session scripts; progenv |
| S14 | the interrupt handler at `$0038` and the slot routines `$000C`-`$0030` under DOS | M (slot routines); `$0038` hands interrupts to the BIOS (bdosmap: `$0038` calls in every row) | phase0-surface |
| S15 | the BIOS jump table MSXDOS.SYS keeps for CP/M ("BIOS ... not normally used") | P (exists) / **not needed** (2026-12-18): no corpus program uses it -- the memory manager's 3-byte-stride read from `$D606` was no jump-table use ([m4_mm_20261216.out](../evidence/m4_mm_20261216.out)) | closed with [D-P0CORPUS](../todo/done/D-P0CORPUS.md) |
| S16 | `$F37D` after MSXDOS.SYS's start | M (answers as `$0005` for every published result measured: [rom-surface.md](interface/rom-surface.md)) | progenv test 1 |
| S17 | the cells MSXDOS.SYS keeps for COMMAND.COM | M (`$D613`-`$D619`, `$D61A` the warm flag, the batch block `$D61B`-`$D6D4` with its FCB at `$D62F` (to `$D6D4` measured 2026-12-15, [m1_batcharea_20261215.out](../evidence/m1_batcharea_20261215.out)); `$F338` the clock flag) | phase0-surface D |

## COMMAND.COM

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| C1 | what a .COM finds at entry: registers, SP and the stack's top, page 0, slots, interrupts | M | phase0-surface C |
| C2 | start: banner, date prompt, AUTOEXEC.BAT on a cold start only | P / M (sessions) | phase0-surface D |
| C3 | the prompt `A>`, default drive, changing drive (`B:`) | M ([command-line.md](command/command-line.md)) | |
| C4 | the command line: parsing, separators, upper-casing, `$005C` / `$006C` / `$0080` filled | M (25 lines, three machines) | phase0-surface C |
| C5 | internal commands: BASIC COPY DATE DEL DIR FORMAT MODE PAUSE REM REN TIME TYPE VERIFY | M (the reference machines compared step by step: [docs/command/](command/README.md); machine differences are the date format, the screen width and the clock) / open: each page's open list | session scripts `runs/cmd_*.txt` |
| C6 | external commands: search order, `.COM` vs `.BAT`, drive prefixes, "Bad command or file name" | M (prefixes, the error; a .COM before a .BAT of the same name) | session probe |
| C7 | batch files: `%0`-`%9`, nesting (a batch calling a batch does not return), PAUSE, Ctrl-C during a batch | M (three machines: [batch.md](command/batch.md); nesting confirmed) | `runs/cmd_batch.txt`, `cmd_more.txt` |
| C8 | template editing at the command line (the special keys) | M (every key of MSX2 TH tables 3.5-3.7, three machines: [command-line.md](command/command-line.md)) | `runs/cmd_edit.txt` |
| C9 | the checksum registration (`$D613`-`$D618`) and its re-entry point | M | phase0-surface D |
| C10 | DIR's date format per machine | M (`$F30E`: 0 YMD, 1 MDY, 2 DMY; the time column and the one-line count follow the line width, not a clock: [DIR.md](command/DIR.md)) | cmd_width |
| C11 | device names (CON, PRN, LST, NUL, AUX) in COPY / TYPE | M (PRN / LST wait for a printer, AUX at once, NUL as source writes no file: [COPY.md](command/COPY.md)) | `runs/cmd_more.txt` |
| C12 | messages: one class per situation | M (33 classes with origin and keys, every recorded screen row classified, checked by `make check` with a control: [messages.md](command/messages.md)) | `tools/message_catalogue.py`, `probes/lib/messages.py` |

## Both, across machines

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| X1 | every row above on CF-3300, VG-8020 + HBD-F1, NMS 8250 (and the MSX2 set) | M (every measured row on the CF-3300, VG-8020 + HBD-F1 and NMS 8250; the recorded answers hold these and the NMS 8255) | each probe runs on all of them |
| X2 | zerobas's ROM: boots our MSXDOS.SYS | M: cbios-disk-rom-4 starts our stand-in from a disk it formatted (SP / IX / IY of its own; `$0005` does not return there) and answers `$4030`, `$50A9`, FOPEN ([boot-in.md](interface/boot-in.md), [rom-surface.md](interface/rom-surface.md)); commit 91afb407d failed on our first call out (bootwatch). Since M3 (2026-12-16) our two files boot and run on C-BIOS's disk machine, which carries zerobas's disk ROM: since C-BIOS 0.35 (2026-12-20) every script CI replays there agrees ([cb035_ours_20261220.out](../evidence/cb035_ours_20261220.out)) | zerobas's side |
| X3 | VG-8020 + NMS 1200 (the first plan's second MSX1 reference): does not boot this oracle disk in openMSX -- **resolved 2026-12-15**: openMSX's extension bug (6f9fe7250); with the corrected file it boots ([nms1200_fix_boot_20261215.out](../evidence/nms1200_fix_boot_20261215.out)) | M | the installed openMSX corrected by hand the same day (that one line), and the oracle disk boots there with no overlay ([nms1200_installed_20261215.out](../evidence/nms1200_installed_20261215.out)); no answers recorded there: the VG-8020 + HBD-F1 is the second MSX1 reference |
| X4 | programs that need more than the published surface | **judged** (2026-12-18): every corpus program that differs depends on what MSX-DOS does not promise -- leftover memory, COMMAND.COM's own code, registers left open -- documented as not supported ([program-environment.md](interface/program-environment.md), [m4_resweep_20261218.out](../evidence/m4_resweep_20261218.out)) | closed with [D-P0CORPUS](../todo/done/D-P0CORPUS.md) |

## Review passes (spec-method §6)

The interface pages' review history; none of the passes was clean, and the pages did not go FINAL (How this turned
out, above).

| pass | pages | reviewers | result |
| --- | --- | --- | --- |
| 1 (2026-12-14) | [boot-in.md](interface/boot-in.md), [rom-surface.md](interface/rom-surface.md), [program-environment.md](interface/program-environment.md), [shell.md](interface/shell.md) | implementer + test writer each (8) | **not clean**: factual errors fixed (MSXDOS.SYS's own start calls are `$4030`, `$50A9`, FOPEN, RDBLK -- `$5604`, `$4013`, `$4010`, `$402D` are nested inside FOPEN / RDBLK; BC = 0 at the FCB entries; RDRND's entry; STROUT's `$F1C9` on the CF-3300 only; `$D61A` read at start and reload only; COMMAND.COM's BASIC / FORMAT ROM calls; zerobas's boot-in records; citations); rule pairs the cases cannot separate moved to each page's Open list `[A]`. The ones the code depends on are in [build-design.md](build-design.md) section 6, to measure early in M1. The command pages are not yet reviewed. |
| 2 (2026-12-14) | the same four | implementer + test writer each (8), fresh | **not clean**: factual errors fixed -- a second page-0 call `$004B` (and `$003B` is the disk ROM's slot, also via CALSLT; both trapped: never reached under our page 0); STROUT `$F1C9` and `$535D` called directly in the Ctrl-C path on all three; "131 returns" over 42 rows; CONIN's entry measured; the "kernel-by-RET" moves are the disk ROM's RAM code; FOPEN's register and cell changes; boot-in's table now cites a rerun of the kept probe (`$0005` returns the caller's A / HL; zeros on all three); the HBD-F1's slot 3 is not expanded; RDSEQ / RDRND rows are failed reads; the HBD-F1 never ran the R test; `$DBFE` written at start and reload only; the checksum's page-1 gap. Unseparated rules moved to each page's Open list `[A]`. |
| 3 (2026-12-14) | the same four | implementer + test writer each (8), fresh | **not clean**: one rule refuted by a run -- the passing warm boot enters COMMAND.COM's `$C300` by a jump (SP `$DC00` before and after, all three machines), our block's `$B000` by a RET: "by RET" is gone from shell.md and the build design ([entry_how_20261214.out](../evidence/entry_how_20261214.out)); factual errors fixed -- boot-in: `$0005` ran second, not third; the `$0005` call changes BC (code past `$0007` runs); the HBD-F1's slot-1 expansion was never read; zerobas-machine values came from zerobas FORMAT's boot sector; BC = HL = length holds for two boot sectors only; rom-surface: 41 rows are 34 functions; `$003B` on the CALSLT path is 54 of 164 / 109 calls; the HBD-F1's A = 77h there; FOPEN's cells per machine; the handler's SP depends on the function, F and B are not fixed, other keys re-ask, the DMK fault sits in the file's second cluster; program-environment: function 00h was measured (warm.asm F), the drive-kept rule ran on the NMS 8255 only, the batch rows ran on the CF-3300 too, Ctrl-C output counts, the FCB table's baseline, RDSEQ / RDRND failed past the file's end; shell: citations for `$D61A`, `$D62F`, `$F23B`, LINLEN, the other-exits row. Unseparated rules moved to each page's Open list `[A]`. |
