<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The ROM surface — what MSXDOS.SYS uses in the disk ROM (contract B)

> **Spec:** DRAFT 1 (2026-12-03). Two routes, both measured on the National CF-3300, the Philips VG-8020 + HBD-F1 and
> the Philips NMS 8250 (and, for `$F37D`, the VG-8020 + NMS 1200 and zerobas's disk ROM). The published route:
> [phase0-f37d.md](../phase0-f37d.md) (probe [f37dx.asm](../../probes/dos/f37dx.asm)). The de-facto route: Microsoft's
> MSXDOS.SYS's calls into the ROMs, recorded as calls on an external interface by ruling 2026-12-03
> ([msxstart_20261203.out](../../scratchpad/msxstart_20261203.out),
> [bdosmap_CF_20261203.out](../../scratchpad/bdosmap_CF_20261203.out), [bdosmap_HBM2_20261203.out](../../scratchpad/bdosmap_HBM2_20261203.out);
> probes [msxstart_probe.py](../../probes/dos/msxstart_probe.py), [bdosmap.asm](../../probes/dos/bdosmap.asm) +
> [bdosmap_probe.py](../../probes/dos/bdosmap_probe.py)). Nothing inside Microsoft's code was recorded: only where control
> crossed from its RAM into a ROM, with the registers.

## Summary

MSXDOS.SYS does no disk or console work of its own: every BDOS function ends up in the disk ROM. There are two ways in.

- **Published: `$F37D`**, the disk ROM's BDOS entry for Disk BASIC (C = the function). It works from a DOS memory
  layout given four page-0 services, with one gap (absolute sectors into a page-0 buffer on two ROMs) that a page-3
  bounce buffer closes.
- **De-facto: a fixed entry address per function.** Microsoft's MSXDOS.SYS puts the disk ROM in page 1 through the
  ROM's RAM routine `$F368`, enters the function's code by RET at its own address, and puts RAM back through `$F36B`.
  **The addresses are the same on three vendors' disk ROMs** (National, Sony's HBD-F1, Philips), so they are an
  interface in practice, not one ROM's internals.

Which route our MSXDOS.SYS takes is a ruling still to make (spec-plan "contract B"); this page holds what each needs.

## Specification

### Route 1: `$F37D` from a DOS environment

| requirement | why | |
| --- | --- | --- |
| page-0 CALLF (`$0030`) | `$F37D` reaches it first, for every function, on all five ROMs | `[M phase0-f37d rule 1]` |
| page-0 CALSLT (`$001C`) | used next (21 of 43 functions on the CF-3300) | `[M rule 2]` |
| page-0 ENASLT (`$0024`) | absolute sectors; the ROM switches page 2 with it (to 3-1 on the CF-3300), so the caller's code must not be in page 2 | `[M rules 2, 3]` |
| `$0038` passes interrupts to the BIOS | without it the console functions wait for ever; the ROM enables interrupts during disk work | `[M rule 4]` |
| absolute sectors (2Fh / 30h) through a page-3 buffer | with the buffer in page 0 they hang on the NMS 1200 and the NMS 8250; in page 3 they work on all five | `[M rules 6, 15]` |
| function 00h never passed on | from this environment it starts Disk BASIC's warm start | `[M rule 8]` |
| interrupts normalised after the call | they come back off (CF-3300, HBD-F1), on (NMS 1200, NMS 8250), or either (zerobas) | `[M rule 9]` |

With those every function answered with the same A as from BASIC `[M rule 5]`. On the CF-3300 a page-0 sector
buffer also needs what Microsoft's MSXDOS.SYS sets up at its start; what that is is open `[A]`.

### Route 2: the de-facto entries

**The call.** For every function Microsoft's MSXDOS.SYS calls `$F368` (page 1 → the disk ROM), enters the ROM by RET
at the function's entry, and at the end calls `$F36B` (page 1 → RAM). The ROM's own calls go through the BIOS's
inter-slot routine `$F38C` `[M bdosmap]`.

| fn | name | entry | fn | name | entry | fn | name | entry |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 02 | CONOUT | `$53A7` | 12 | SNEXT | `$5006` | 22 | WRRND | `$4793` |
| 06 | DIRIO | `$5454` | 14 | RDSEQ | `$4775` | 23 | FSIZE | `$501E` |
| 0B | CONST | `$543C` | 15 | WRSEQ | `$477D` | 24 | SETRND | `$50C8` |
| 0C | VERSION | `$41EF` | 16 | FMAKE | `$461D` | 26 | WRBLK | `$47BE` |
| 0D | DSKRST | `$509F` | 17 | FREN | `$4392` | 27 | RDBLK | `$47B2` |
| 0E | SELDSK | `$50D5` | 18 | LOGIN | `$504E` | 28 | WRZER | `$47D1` |
| 0F | FOPEN | `$4462` | 19 | CURDRV | `$50C4` | 2A | GDATE | `$553C` |
| 10 | FCLOSE | `$456F` | 1A | SETDTA | `$5058` | 2B | SDATE | `$5552` |
| 11 | SFIRST | `$4FB8` | 1B | ALLOC | `$505D` | 2C | GTIME | `$55DB` |
| 2D | STIME | `$55E6` | 2E | VERIFY | `$55FF` | 2F | RDABS | `$46BA` |
| 30 | WRABS | `$4720` | 09 | STROUT | via `$F1C9` | 13 | FDEL | not seen |

Identical on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 `[M bdosmap_CF, bdosmap_HBM2]`.

**Registers at the entry** (CF-3300) `[M bdosmap_CF]`:

- C = the function; B = the entry's low byte (MSXDOS.SYS takes the entry from a table).
- DE and HL as the caller passed them (SETDTA's DE, RDABS's DE and HL, CONOUT's E).
- **For the FCB functions DE = `$DA40`**: the ROM gets a copy of the caller's FCB in MSXDOS.SYS's memory, not the
  caller's address.
- IX and IY are the caller's.

**STROUT** (09h) enters by RET at `$F1C9`, a disk-ROM RAM routine (B = `$C9`, DE = the string), which prints each
character through the ROM's `$53A8` `[M]`. **FDEL**'s entry was not seen: MSXDOS.SYS calls `$F368` with BC = 0 and the
work starts in a disk-ROM RAM routine without a recorded crossing `[A]`.

### Route 2: the calls at MSXDOS.SYS's start

From its entry at `$0100` to COMMAND.COM's start, in this order, the same on the three machines with the same
registers `[M msxstart]`:

| target | what it is | calls | registers at the first call (CF-3300) |
| --- | --- | --- | --- |
| `$4030` | not published | 1 | BC = `$0980` (MSXDOS.SYS's length), HL = `$F1C9`, IX = `$F195` |
| `$5454` | DIRIO: the banner, one character each | 53 | E = the character |
| `$50A9` | not published | 1 | HL = `$D606` (the kernel's base), DE = `$DC80`, IX = `$F195` |
| `$4462` | FOPEN (COMMAND.COM) | 1 | HL = `$CE3C`, DE = `$DC5B`, IX = `$F1AA` |
| `$5604` | not published (also used by the ROM for files) | 1 | HL = `$DC5C`, DE = `$F2B9` |
| `$4013` | DSKCHG `[P MSX2 TH, disk ROM entries]` | 1 | |
| `$47B2` | RDBLK (loads COMMAND.COM) | 1 | |
| `$4010` | DSKIO `[P]` | 2 | HL = `$0100` |
| `$402D` | not published | 1 (not on the HBD-F1) | HL = `$0100` |

The BIOS's `$0038` / `$0030` are reached by interrupts in between; they lead to each ROM's own timer routine, whose
address differs per ROM and which Microsoft's code does not call `[M]`.

## Open

- What `$4030`, `$50A9`, `$5604` and `$402D` do, and `$F368` / `$F36B`'s exact effects: call each from our stand-in
  `[A]` (completeness map S4).
- FDEL's entry; when the FCB copy at `$DA40` goes back to the caller `[A]`.
- `$F37D` after MSXDOS.SYS's start (completeness map S16) `[A]`.
- The CF-3300's page-0 sector buffer under route 1 ([phase0-f37d.md](../phase0-f37d.md) rules 12, 16-18) `[A]`.
- Whether zerobas's disk ROM provides the de-facto entries, after the provenance check D-KABIPROV `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md) (`$0005` as a program sees it),
zerobas's BDOS pages (the functions' behaviour through `$F37D`), [README.md](README.md).
