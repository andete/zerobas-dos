<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 1 — the interfaces

MSXDOS.SYS sits between four neighbours, and COMMAND.COM adds a fifth, the user. Each boundary has its own page.
Every row is published (`[P]`, MSX2 Technical Handbook ch.3), measured black-box on the references (`[M]`, with the
run cited), or open (`[A]`). The references are Microsoft's MSXDOS.SYS 1.03 and COMMAND.COM 1.11 (1.08 until 2026-12-19: rows measured
then say which where it matters; D-CMD111) on the National
CF-3300, the Philips VG-8020 + HBD-F1, the Philips NMS 8250 and (for the recorded answers) the NMS 8255; our
own files also run on C-BIOS with zerobas's disk ROM. The method: [spec-plan.md](../spec-plan.md),
[spec-method.md](../spec-method.md); the lab notes: [phase0-surface.md](../phase0-surface.md),
[phase0-f37d.md](../phase0-f37d.md).

```
                                   User
                                    ^ E  commands, prompts, errors
                                    v
   .COM programs                COMMAND.COM
        | C  $0005, page 0          ^ D  loads, checks, reloads it
        v                           |
   +------------------- MSXDOS.SYS -------------------+
        ^ A  loads it, enters it    | B  which ROM entries it calls
        |                           v
   Boot sector                   Disk ROM
```

| | page |
| --- | --- |
| A | [Boot-in](boot-in.md): how the disk ROM starts MSXDOS.SYS |
| B | [The ROM surface](rom-surface.md): `$F37D`, and the de-facto entries Microsoft's MSXDOS.SYS uses |
| C | [The program environment](program-environment.md): page 0, `$0005`, FCBs, the tail, keys, disk errors |
| D | [MSXDOS.SYS and COMMAND.COM](shell.md): the checksum registration, re-entry, reload, shared cells |
| E | [The commands](../command/README.md) |

## The address map

Every address the pages name, in one list. "Who" is who provides it.

**The addresses from `$C300` to `$DC80` are for MSX-DOS at `($0006)` = `$D606`, the usual case.** When the disk ROM's RAM starts lower (a cartridge or a program that claims RAM), MSXDOS.SYS and COMMAND.COM sit whole pages lower, and all of these addresses move down by the same pages: `$D606` becomes `$D506`, `$D406`, ... ([program-environment.md](program-environment.md), [shell.md](shell.md)). A program takes the top of its memory from `($0006)`.

**The disk ROM's own RAM below its fixed work area moves too, by the bytes claimed (not whole pages):** `$DD0E`, the FAT
buffers and the DPBs below. Drive A's DPB, `$F197` on the NMS 8250, is `$F0CF` after a claim of 200 bytes
([m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)); so is IX at a program's entry.

| address | what | who | page |
| --- | --- | --- | --- |
| `$0000` | warm boot | MSXDOS.SYS | [C](program-environment.md), [D](shell.md) |
| `$0005`, `($0006)` | BDOS entry; the TPA's end (`$D606`) | MSXDOS.SYS (not set up before it starts: zeros) | [A](boot-in.md), [C](program-environment.md) |
| `$000C`-`$0024`, `$0030`, `$0038` | slot routines, CALLF, interrupts | page 0 under DOS | [C](program-environment.md) |
| `$005C`, `$006C`, `$0080` | FCBs, DMA / tail | COMMAND.COM fills them | [C](program-environment.md) |
| `$0100` | load and entry address of MSXDOS.SYS, COMMAND.COM and programs | | [A](boot-in.md), [C](program-environment.md), [D](shell.md) |
| `$C000`, `$C01E` | the boot sector and its entry | the disk | [A](boot-in.md) |
| `$C300`-`$D345` | COMMAND.COM 1.08's resident, checksummed part | COMMAND.COM | [D](shell.md) |
| `$D529` | a program's SP at entry | COMMAND.COM | [C](program-environment.md) |
| `$D606` | MSXDOS.SYS's resident part starts | MSXDOS.SYS | [C](program-environment.md) |
| `$D613`-`$D618` | the checksum registration (start, words, sum) | MSXDOS.SYS's memory, written by COMMAND.COM | [D](shell.md) |
| `$D619`, `$D61A`, `$D61B`-`$D6D4` | batch running; COMMAND.COM's warm flag; the batch state (FCB at `$D62F`), up to `$D6D4` for a full command line | the same | [D](shell.md) |
| `$DA40` | Microsoft's MSXDOS.SYS's copy of an FCB handed to the ROM (ours: `$DC5B`); a program's IY at entry | MSXDOS.SYS | [B](rom-surface.md), [C](program-environment.md) |
| `$DBFE`-`$DBFF` | the word under COMMAND.COM's SP at re-entry | MSXDOS.SYS | [D](shell.md) |
| `$DC00` | COMMAND.COM's SP at re-entry | | [D](shell.md) |
| `$DC5B` | the FCB COMMAND.COM is loaded with (IY at its entry); ours also hands the ROM its FCB copies there | MSXDOS.SYS | [B](rom-surface.md), [D](shell.md) |
| `$DD0E` (CF-3300; `$DD08`, `$DD09`) | the bottom of the disk ROM's RAM under DOS, as `$4030` returns it | disk ROM | [B](rom-surface.md) |
| `$DF94`, `$E595` (CF-3300; +1, +2 on the others) | drive B's and drive A's FAT buffers | disk ROM | [B](rom-surface.md) |
| `$F195`, `$F1AA` (CF-3300; +1, +2 on the others) | drive A's and drive B's DPB | disk ROM | [A](boot-in.md), [B](rom-surface.md) |
| `$F1C9` | disk-ROM RAM routine: STROUT's entry | disk ROM | [B](rom-surface.md) |
| `$F23B`, `$F30E`, `$F338` | printer echo; date format; clock present | disk-ROM work area | [D](shell.md) |
| `$F306` | the ROM's flag cell, set before every function's entry | MSXDOS.SYS writes it, the ROM reads it | [B](rom-surface.md) |
| `$F323`, `$F325` | the disk-error and Ctrl-C handler pointers (DISKVE, BREAKV) | MSXDOS.SYS writes them at its start | [B](rom-surface.md) |
| `$F340` | MSX-DOS's warm flag | disk ROM and MSXDOS.SYS; BASIC's `$4022` writes it | [A](boot-in.md), [D](shell.md) |
| `$F355`-`$F35C` (`$F357`, `$F359` measured) | the drive table: each drive's DPB address; `$50A9` returns the next free slot (`$F359`) | disk ROM | [B](rom-surface.md) |
| `$F368`, `$F36B` | disk ROM into page 1; RAM back | disk ROM (RAM routines) | [B](rom-surface.md) |
| `$F37D` | the disk ROM's BDOS entry | disk ROM | [A](boot-in.md), [B](rom-surface.md) |
| `$F38C` | the BIOS's inter-slot call routine, used by the ROM's BDOS | BIOS | [B](rom-surface.md) |
| `$003B`, `$004B` | page-0 addresses the disk ROM's RAM code calls (not published entries; `$003B` sets a secondary-slot register) | page 0 under DOS | [B](rom-surface.md) |
| `$4010`, `$4013` | DSKIO, DSKCHG `[P]` | disk ROM | [B](rom-surface.md) |
| `$4022`, `$4025` | the disk ROM's BASIC and FORMAT entries | disk ROM | [B](rom-surface.md), [D](shell.md) |
| `$535D` | prints "^C" (A = 03h), called by the Ctrl-C handler | disk ROM | [B](rom-surface.md) |
| `$41EF`-`$55FF`, `$4030`, `$50A9`, `$5604`, `$402D` | the de-facto BDOS entries; unpublished start calls | disk ROM | [B](rom-surface.md) |

## What is still open

The open lists on each page; the whole map, with the probe that closes each row, is
[spec-completeness.md](../spec-completeness.md). MSX-DOS 2 has begun its own page: [dos2.md](dos2.md).
