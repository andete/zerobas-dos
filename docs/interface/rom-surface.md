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

**`$F37D` inside MSX-DOS.** From a .COM under Microsoft's MSX-DOS, VERSION, CURDRV, GDATE, GTIME, ALLOC and CONST
through `$F37D` return the same A, BC, HL (and DE where published) as through `$0005`; only VERSION's DE differs (0000h
/ 0300h, not a published result); CONOUT and STROUT print. The 13 FCB functions give the same FCB through both
([program-environment.md](program-environment.md)). The same on the three machines `[M [cmd_progenv1_20261203.out](../../scratchpad/cmd_progenv1_20261203.out), [fcbcopy_20261203.out](../../scratchpad/fcbcopy_20261203.out)]`.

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

### Route 2: the calls COMMAND.COM makes for BASIC and FORMAT

COMMAND.COM's own code makes no ROM call except for two commands, the same on the three machines `[M [handover_20261214.out](../../scratchpad/handover_20261214.out)]`:

| command | the call | registers |
| --- | --- | --- |
| BASIC | `$F368`, then a jump to **`$4022`** in the disk ROM | HL = `$D06E`, SP = `$D529` |
| FORMAT | `$F368`, then a jump to **`$4025`** in the disk ROM, which runs the whole dialogue | HL = `$0100` |

BASIC's `CALL SYSTEM` comes back by reloading MSXDOS.SYS, whose start then calls `$4030` first, as at power-on.

**On the sources of the entry names.** DSKIO (`$4010`), DSKCHG (`$4013`), GETDPB (`$4016`), CHOICE (`$4019`) and DSKFMT
(`$401C`) are named here, as in zerobas, after "MSX2 TH, disk ROM interface"; the public English translation of the
Handbook (chapters 2-5, appendices 1-6, checked 2026-12-14) does not contain that table, so the source is to be
confirmed `[A]`. `$4022`, `$4025`, `$402D` and `$4030` appear in no source we have: their behaviour is measured only.

### Route 2: what each start call does, measured by calling it

Our stand-in MSXDOS.SYS ([startcall.asm](../../probes/dos/startcall.asm) + [startcall_probe.py](../../probes/dos/startcall_probe.py),
driver [runs/startcall.sh](../../probes/dos/runs/startcall.sh)) is started by the boot as Microsoft's would be, installs
**our** page-0 services (CALLF, CALSLT, ENASLT, `$0038` to the BIOS) and no `$0005`, and calls each entry with
Microsoft's registers, then with other inputs on buffers of ours. Per call it records the registers and slots after,
**the RAM addresses the call changed** (pages showing RAM before and after; addresses only, ruling 2026-12-03), and
every call the ROM made into our page-0 services `[M [startcall_20261203.out](../../scratchpad/startcall_20261203.out)]`.

| entry | inputs (Microsoft's) | what it does | |
| --- | --- | --- | --- |
| `$4030` | BC = `$0980`, HL = `$F1C9` | returns **HL = a fixed address per machine**: `$DD0E` CF-3300, `$DD08` VG-8020 + HBD-F1, `$DD09` NMS 8250, the same with BC = `$0100` / `$1234` and HL = `$E000`; A, BC, F come back as given, DE = 0; changes no RAM in pages 0, 2, 3; calls no page-0 service. **It lies at or below every RAM address the disk ROM writes** (table below), and Microsoft's resident part ends below it (`$DC80`): the bottom of the disk ROM's RAM under DOS `[M]` `[A: that this is its meaning]` | `[M]` |
| `$50A9` | HL = `$D606`, DE = `$DC80` | returns **DE = IX = drive B's DPB** (`$F1AA` / `$F1AB` / `$F1AC`: the IX that ALLOC returns for drive B; drive A's is the boot's IX, 21 bytes lower, the size of the published DPB `[P MSX2 TH ch.3]`) and HL = `$F359` on all three, A = 0, Z set, whatever HL and DE are; changes no RAM; no page-0 service. Microsoft's code passes that IX on to FOPEN next. **HL = `$F359` is the next free slot of the drive table**: read under the 2026-12-03 ruling, `$F357`-`$F358` hold drive B's DPB address (`$F1AA` / `$F1AB` / `$F1AC`) and `$F359`-`$F35A` hold `0000` (no drive C on these one-drive machines) `[M [startcall_20261203.out](../../scratchpad/startcall_20261203.out)]`; that drive A's address sits at `$F355` follows the pattern, not read `[A]` | `[M]` |
| `$4462` | HL = `$CE3C`, DE = an FCB, IX = `$F1AA` | FOPEN: A = 00h; the FCB gets COMMAND.COM's size (`$1980`), date, time and directory fields; the name is also written to `$F2B9`-`$F2C3`; calls DSKCHG (`$4013`) in the disk ROM's slot through CALSLT; interrupts come back **on** | `[M]` |
| `$5604` | HL = `$DC5C`, DE = `$F2B9` | **copies 11 bytes from (HL) to (DE), upper-casing letters** (`abcdefghtxt` → `ABCDEFGHTXT`; `?` copied as is; the byte after the 11 untouched); returns HL + 11, DE + 11, BC = `$0300`; one disk-ROM work cell (`$F30C`) changed in some cases. Microsoft's call copies the FCB's name to `$F2B9` | `[M]` |
| `$402D` | HL = `$0100` | **does not jump to HL**: returns **A = the disk ROM's slot ID** (87h / 81h / 8Fh), C = 80h + the disk ROM's primary slot, HL = that primary slot's SLTTBL entry (`$FCC5` + slot `[P MSX2 TH appendix 4]`: `$FCC8` / `$FCC6` / `$FCC8`), B = DE = 0; the same with HL = any address; no RAM, no page-0 service | `[M]` |
| `$F36B` | | page 1 to **page 3's RAM slot**, by calling page-0 **ENASLT** (`$0024`) with that slot (83h / 03h / 8Bh), H = page 1; registers kept | `[M]` |
| `$F368` | | page 1 to **the disk ROM**, by calling page-0 ENASLT with its slot (87h / 81h / 8Fh) | `[M]` |

**The disk ROM's RAM under DOS.** ALLOC (1Bh, published to return IX = the DPB and IY = the FAT buffer) on drives A and
B, and the RAM addresses the ROM wrote over FOPEN, ALLOC, SETDTA, SFIRST, SNEXT, RDSEQ, FMAKE, WRSEQ, FCLOSE through
`$F37D` (on a one-drive machine drive B's ALLOC asks for the disk: the ROM prints the prompt itself through CHPUT and
waits with CHGET, after KILBUF and GETDPB `$4016`) `[M [startcall_20261203.out](../../scratchpad/startcall_20261203.out) steps 21-31]`:

| | CF-3300 | VG-8020 + HBD-F1 | NMS 8250 |
| --- | --- | --- | --- |
| `$4030`'s HL | `$DD0E` | `$DD08` | `$DD09` |
| not written by any call measured | `$DD0E`-`$DF92` | `$DD08`-`$DF93` | `$DD09`-`$DF94` |
| drive B's FAT buffer (ALLOC B's IY; the byte below it written too) | `$DF94` | `$DF95` | `$DF96` |
| drive A's FAT buffer (ALLOC A's IY) | `$E595` | `$E596` | `$E597` |
| further work areas written | `$E78D`-`$F194` (incl. a 512-byte buffer at `$EF95`) | the same one higher, except that buffer (not written in this run) | the same, two higher |
| drive A's DPB (the boot's IX) / drive B's (`$50A9`'s IX) | `$F195` / `$F1AA` | `$F196` / `$F1AB` | `$F197` / `$F1AC` |
| cells written up to | `$F33F` | `$F33F` | `$F33F` |

On the **NMS 8255** (the NMS 8250 with a second drive, a disk in each) every row is the NMS 8250's: `$4030` →
`$DD09`, `$50A9` → `$F1AC` / `$F359`, drive B's FAT buffer `$DF96`, `$F357` = `$F1AC`, `$F359` = `0000`; ALLOC on B
reads drive B's own disk with no prompt `[M [startcall_m5_20261213.out](../../scratchpad/startcall_m5_20261213.out)]`. So a one-drive machine already reserves everything for two logical
drives; the second drive only removes the swap prompts.

Each FAT buffer is 1,536 bytes (3 sectors) plus the byte below it. Above the DPBs the cells are the same addresses on all
three; below them the layout moves with each ROM's DPB address `[M]`.

The 645-652 bytes between `$4030`'s HL and drive B's FAT buffer, read under the 2026-12-03 ruling as statistics only:
575-624 non-zero bytes, 120-130 distinct values, no 512-byte window equal to a sector of the boot disk -- neither
power-on fill nor a sector buffer, and nothing measured writes there after boot `[M [startcall_20261203.out](../../scratchpad/startcall_20261203.out)]`. The pattern fits code
the disk ROM puts in RAM at its start; it was not examined further (clean-room rule). For our MSXDOS.SYS it is enough
that everything from `$4030`'s HL up belongs to the disk ROM `[A]`.

So the de-facto start calls are small: two that hand back addresses (`$4030`: the bottom of the disk ROM's RAM;
`$50A9`: drive B's DPB), one that finds the disk
ROM's slot (`$402D`), a name copy (`$5604`), FOPEN, and two page-1 switches that **need a working page-0 ENASLT**.
None of `$4030`, `$50A9`, `$402D` changes RAM in pages 0, 2, 3 when called like this; page 1 shows the ROM throughout,
so a write there would not be seen `[A]`. The CF-3300's page-0 sector buffer question (rule 18) is therefore not
answered by these calls' effects on RAM either.

## Open

- Whether the area below drive B's FAT buffer is the disk ROM's RAM code (not examined, by the clean-room rule) `[A]`.
- `$5604`'s work cell `$F30C`, and its A result (41h / 61h) `[A]`.
- FDEL's entry `[A]`. (The FCB copy at `$DA40` goes back whole, 37 bytes, after every FCB function: [program-environment.md](program-environment.md).)
- The CF-3300's page-0 sector buffer under route 1 ([phase0-f37d.md](../phase0-f37d.md) rules 12, 16-18) `[A]`.
- Whether zerobas's disk ROM provides the de-facto entries, after the provenance check D-KABIPROV `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md) (`$0005` as a program sees it),
zerobas's BDOS pages (the functions' behaviour through `$F37D`), [README.md](README.md).
