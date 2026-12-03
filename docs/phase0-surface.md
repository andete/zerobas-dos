<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Phase 0, measurement 2 — the surface of contracts A to D (D-P0SURFACE)

> **In progress** (2026-12-03). Published facts from the MSX2 Technical Handbook (ASCII 1987; the public English text
> by Nestor Soriano, 1997), chapter 3 "MSX-DOS", cited `[P §]`. Measured facts cite their run `[M file]`; open ones
> are `[A]`. Evidence: [bootin_20261203.out](../scratchpad/bootin_20261203.out),
> [bootin_slide_20261203.out](../scratchpad/bootin_slide_20261203.out), the zerobas runs
> [bootin_report_20261203.out](../scratchpad/bootin_report_20261203.out),
> [bootin_zb_20261203.out](../scratchpad/bootin_zb_20261203.out) / [bootin_zb2_20261203.out](../scratchpad/bootin_zb2_20261203.out),
> and [phase0-f37d.md](phase0-f37d.md). Probe: [bootin.asm](../probes/dos/bootin.asm) +
> [bootin_probe.py](../probes/dos/bootin_probe.py): on a copy of the oracle disk, Microsoft's MSXDOS.SYS is replaced by
> ours, so the disk ROM and the disk's own boot sector start it.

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
| `$0005` | **already works** before any MSXDOS.SYS code: version → HL = `$0022` (A = 00h) | `[M]` |

So the disk ROM's "environment for MSX-DOS" already provides a working `$0005` and page-0 slot routines; MSXDOS.SYS
replaces them with its own and moves itself up `[P 1.3]`. What MSXDOS.SYS does in that move (page 1 to RAM, its
kernel at `$D606`, `$0006`) is the part not yet measured `[A]`.

**Machines where ours was not entered:**

- **VG-8020 + NMS 1200:** never reached our file, as Microsoft's MSX-DOS never boots there in openMSX
  ([phase0-f37d.md](phase0-f37d.md) rule 10) `[M bootin_slide]`.
- **zerobas's disk ROM:** loads our file at `$0100` and enters it every 3.5 s: a breakpoint on our own entry fired 7
  times in 25 s, the CF-3300's once `[M session check, not saved]`. Our code then resets the machine with its first
  call out: RDSLT (`$000C`) in one order, `$F37D` in the other `[M bootin_report]`. Two later runs of the same file
  entered without our record surviving `[M bootin_zb, bootin_zb2]`: not reproducible as one behaviour. Microsoft's
  MSXDOS.SYS boots on zerobas (it never calls those before setting up its own page 0). Reported to zerobas.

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

## Contract D — MSXDOS.SYS and COMMAND.COM (published part)

| item | |
| --- | --- |
| MSXDOS.SYS loads COMMAND.COM from `$0100` and jumps to its start; COMMAND.COM moves itself up | `[P 1.3]` |
| no COMMAND.COM: "INSERT A DISKETTE" and a wait for the right disk | `[P 1.3]` |
| after an external command's RET, MSXDOS.SYS checks COMMAND.COM by a checksum and reloads it when destroyed | `[P 1.3]` |
| first boot: AUTOEXEC.BAT runs as a batch file | `[P 1.3]` |
| disk errors: "Abort, Retry, Ignore?", keys A, R, I; "Bad FAT" | `[P 2.1]` |

## Open

- **MSXDOS.SYS's own start**, between its entry and COMMAND.COM: what it sets (page 1 RAM, `$0005`, `$0006`, page 0),
  and its calls into the disk ROM. On the CF-3300 the ROM needs something done there ([phase0-f37d.md](phase0-f37d.md)
  rule 18). Observing Microsoft's code calling the ROM needs a ruling first `[A]`.
- Warm boot (`$0000`), Ctrl-C, the COMMAND.COM reload, measured `[A]`.
- The inventory of page 0 after MSXDOS.SYS's start: which entries answer as what `[A]`.
