<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# What has to be known before the code is written — the completeness map

Joost, 2026-12-03: "ideally we should have enough information to be able to write all the code just based on it,
with minimal iteration." This page lists every behaviour MSXDOS.SYS and COMMAND.COM must have, with its state:

- **P** published (MSX2 Technical Handbook, cited on the spec pages);
- **M** measured, black-box, on the references (cited);
- **open** not yet known well enough to code from: each names the probe that will close it.

The work is done when no row says open; then each contract gets its spec page with rules files
([spec-method.md](spec-method.md)) and the build follows. Pages: [phase0-surface.md](phase0-surface.md) (A, C, D),
[phase0-f37d.md](phase0-f37d.md) (B's background).

## MSXDOS.SYS

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| S1 | entered at `$0100`; entry registers, slots, interrupts | M | phase0-surface A |
| S2 | the ROM's environment at entry (RDSLT, `$F37D`, `$0005` already answer) | M | phase0-surface A |
| S3 | the de-facto disk-ROM calls at its start, in order, with registers | M (targets, registers) | phase0-surface; their *contracts*: S4 |
| S4 | what each de-facto entry does (`$4030`, `$50A9`, `$4462`, `$5604`, `$47B2`, `$402D`, `$5454`): inputs → outputs, memory it changes | open | call each from our stand-in, the inputs varied; outputs and changed published / our cells recorded |
| S5 | relocation: where its resident part lives (`$D606` up, `$0006`) and what it leaves in page 0 | M (`$0006` = `$D606`); open (page 0's entries after its start) | page-0 inventory by behaviour: call each entry from a .COM, as in phase0-f37d |
| S6 | page 1 = RAM after its start; slots a program finds | open | .COM entry state probe (C1) |
| S7 | `$0005`: every function, as the ROM's kernel answers it, through MSXDOS.SYS | M for most via zerobas's exercisers + phase0-f37d; open: through Microsoft's `$0005` under DOS for the full set | run f37dx's table as a .COM under Microsoft's MSX-DOS |
| S8 | warm boot `$0000`: the checksum check, re-entry or reload | M (range from `$D613`-`$D618`; re-entry at the registered start; reload entered at `$0100` with BC = HL = the file's length) | phase0-surface D |
| S9 | the checksum algorithm | M (16-bit sum of little-endian words; the length in words) | phase0-surface D |
| S10 | reload: which file, from which drive, "INSERT A DISKETTE" when absent | P (message) / open (behaviour, keys) | delete COMMAND.COM on a copy after boot; probe the prompt and keys |
| S11 | Ctrl-C / Ctrl-S / Ctrl-P / Ctrl-N during console calls | P (meaning) / open (exact moments, what Ctrl-C returns to) | console probe with typed control keys |
| S12 | function 00h, and a program's RET | M (RET → `$0000`) / open (function 00h's path) | .COM calling function 00h |
| S13 | disk errors: the Abort / Retry / Ignore prompt, keys, what each returns | P (text, keys) / open (results) | write-protected disk image + a .COM writing; the three answers |
| S14 | the interrupt handler at `$0038` and the slot routines `$000C`-`$0030` under DOS | open | page-0 inventory (S5) |
| S15 | the BIOS jump table MSXDOS.SYS keeps for CP/M ("BIOS ... not normally used") | P (exists) / open (where, which entries) | look for it by behaviour only if a corpus program uses it (D-P0CORPUS) |
| S16 | `$F37D` after MSXDOS.SYS's start | open | the same table through `$F37D` from a .COM |
| S17 | the cells MSXDOS.SYS keeps for COMMAND.COM | M (`$D613`-`$D619`, the batch block `$D61B`-`$D658` with its FCB at `$D62F`) / open (`$D61A`) | phase0-surface D |

## COMMAND.COM

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| C1 | what a .COM finds at entry: registers, SP and the stack's top, page 0, slots, interrupts | open | a .COM recording its entry state, run from the prompt and from a batch file |
| C2 | start: banner, date prompt, AUTOEXEC.BAT on a cold start only | P / M (sessions) | phase0-surface D |
| C3 | the prompt `A>`, default drive, changing drive (`B:`) | P / open (B: on one drive: the swap prompt) | session probe |
| C4 | the command line: parsing, separators, upper-casing, `$005C` / `$006C` / `$0080` filled | P / open (exact rules: spaces, delimiters, wildcard expansion into the FCBs, long names) | a .COM printing what it receives, for a matrix of command lines |
| C5 | internal commands: BASIC COPY DATE DEL DIR FORMAT MODE PAUSE REM REN TIME TYPE VERIFY | P (syntax) / M partly (zerobas's dossession: 25 rows) / open (each one's full matrix: options, errors, wildcards, devices) | one spec page per command, each with its case matrix (spec-method) |
| C6 | external commands: search order, `.COM` vs `.BAT`, drive prefixes, "Bad command or file name" | P / open | session probe matrix |
| C7 | batch files: `%0`-`%9`, nesting (a batch calling a batch does not return), PAUSE, Ctrl-C during a batch | P / open | batch matrix; batch FCB (`$D62F`?) running |
| C8 | template editing at the command line (the special keys) | P (key list) / open (exact behaviour) | key-matrix probe |
| C9 | the checksum registration (`$D613`-`$D618`) and its re-entry point | M | phase0-surface D |
| C10 | DIR's date format per machine | M (`$F30E`: 0 YMD, 1 MDY, 2 DMY) / open (the time column on MSX2: a clock?) | phase0-surface D |
| C11 | device names (CON, PRN, LST, NUL, AUX) in COPY / TYPE | P / open | COPY matrix |
| C12 | messages: one class per situation | open | the message catalogue, built from all of the above |

## Both, across machines

| # | behaviour | state | where / how it closes |
| --- | --- | --- | --- |
| X1 | every row above on CF-3300, VG-8020 + HBD-F1, NMS 8250 (and the MSX2 set) | partly | each probe runs on all three |
| X2 | zerobas's ROM: boots our MSXDOS.SYS | open (reset on the first call; in zerobas's inbox) | zerobas's side |
| X3 | VG-8020 + NMS 1200: does not boot this oracle disk in openMSX | M | a second oracle disk, if Joost has one |
| X4 | programs that need more than the published surface | open | D-P0CORPUS |
