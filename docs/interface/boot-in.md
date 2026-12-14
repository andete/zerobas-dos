<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Boot-in — how the disk ROM starts MSXDOS.SYS (contract A)

> **Spec:** DRAFT 1 (2026-12-03). Published procedure: MSX2 Technical Handbook ch.3 §1.3 `[P]`. Measured with a
> MSXDOS.SYS of ours put on a copy of the oracle disk in place of Microsoft's, so the machine's own disk ROM and the
> disk's own boot sector start it, on the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250
> ([bootin_20261203.out](../../scratchpad/bootin_20261203.out), [bootin_slide_20261203.out](../../scratchpad/bootin_slide_20261203.out);
> probe [bootin.asm](../../probes/dos/bootin.asm) + [bootin_probe.py](../../probes/dos/bootin_probe.py)). The lab notes:
> [phase0-surface.md](../phase0-surface.md) "Contract A".

## Summary

At a cold start the disk ROM reads the boot sector to `$C000` and calls it; when the machine has 64 KB of RAM, the
boot sector loads the whole of MSXDOS.SYS at `$0100` and jumps there. At that moment pages 0, 2 and 3 are RAM, page 1
is still the disk ROM, interrupts are off. RDSLT and the disk ROM's `$F37D` answer, but **`$0005` is not set up
yet**: page 0 there holds zeros. MSXDOS.SYS's job from there is to set up its resident part (found afterwards from `$D606` up,
`($0006)` = `$D606` `[M]`), put RAM in page 1, install its own page 0, and load COMMAND.COM ([shell.md](shell.md));
how it does that in between is not measured `[A]`.

## Specification

### The procedure `[P 1.3]`

1. The disk ROM's INIT allocates its work area.
2. The boot sector is read to `$C000`; `$C01E` is called with carry reset.
3. With less than 64 KB of RAM, Disk BASIC starts.
4. Otherwise "the environment for MSX-DOS is prepared and C01EH is called with a CY flag set"; MSXDOS.SYS is loaded
   from `$0100` and execution jumps to `$0100`.
5. With no MSXDOS.SYS on the disk, Disk BASIC starts.

### What MSXDOS.SYS finds at `$0100`

The same on the three machines, where a value differs the machine is named `[M bootin, bootin_slide]`:

| item | value | |
| --- | --- | --- |
| entry address | `$0100`; a NOP slide placed past it was never reached by any other entry | `[P]` `[M]` |
| what is loaded | the whole file: a 6,493-byte file (2.7 × Microsoft's 2,432) was loaded in full | `[M]` |
| BC, HL | the file's length in bytes (`$195D` for 6,493; `$09E2` for 2,530) | `[M]` |
| DE | `$0000` | `[M]` |
| AF | `$0142` (A = 01h; Z and N set) | `[M]` |
| IX | a DPB address: `$F195` CF-3300, `$F196` VG-8020 + HBD-F1, `$F197` NMS 8250 | `[M]` |
| IY | `$C0AB` (in the boot sector's page) | `[M]` |
| SP | `$F51F` | `[M]` |
| interrupts | off | `[M]` |
| page 0, 2, 3 | RAM: page 3's slot | `[M]` |
| page 1 | **the disk ROM** (slot 3-1 CF-3300, 1 VG-8020 + HBD-F1, 3-3 NMS 8250) | `[M]` |
| RDSLT `$000C` | answers: reads a byte of ours from page 3's slot | `[M]` |
| `$F37D` | answers: version → A = 22h, HL = `$0022` | `[M]` |
| `$0005`-`$0007` | `00 00 00` (CF-3300; at entry and after each call): **no BDOS entry yet**. A call there runs through page 0 and returns, if at all, with no answer (A = 03h, HL = `$04DB` in one run). Corrected 2026-12-03: an earlier reading of HL = `$0022` was HL left by a `$F37D` call made just before | `[M [standin_zb_order231_20261203.out](../../scratchpad/standin_zb_order231_20261203.out)]` |

A MSXDOS.SYS may therefore be larger than Microsoft's `[M]` (the limit is open `[A]`), may use RDSLT and `$F37D`, but not `$0005`,
from its first instruction `[M]`, and must not assume page 1 is RAM `[M]`.

### From a disk zerobas formatted

zerobas's FORMAT (Microsoft's FORMAT under MSX-DOS on the pinned zerobas machine: COMMAND.COM jumps to the disk ROM's
`$4025`, here zerobas's) writes a 720 KB disk with choice 4 (1440 sectors, media F9h) `[M [zbformat_20261214.out](../../scratchpad/zbformat_20261214.out)]`. With our stand-in as
its MSXDOS.SYS, **zerobas's boot sector starts it on all four references and on zerobas**, at `$0100`, the whole
file loaded, BC = HL = its length, DE = 0, AF = `$0142`, interrupts off, page 1 the disk ROM; RDSLT and `$F37D`
answer, `$0005` holds zeros -- **but SP = `$C1FE`, IX = `$7A71` / `$7A72` / `$7A73` (not a DPB) and IY = `$C04C`**
on the references (zerobas's own machine: SP = `$F072`, IX = `$F195`, DE = 1, F = 44h) `[M [zbformat_bootin_20261214.out](../../scratchpad/zbformat_bootin_20261214.out)]`.

**Microsoft's MSXDOS.SYS boots from that disk too**: with its MSXDOS.SYS and COMMAND.COM copied onto it (image to
image, never read: `dos_capture.copy_file`), MSX-DOS 1.03 / COMMAND 1.08 start on the CF-3300, the VG-8020 + HBD-F1,
the NMS 8250, the NMS 8255 and zerobas, and the DIR session runs (716,800 bytes free on the fresh disk) `[M
[zbformat_msdos_20261214.out](../../scratchpad/zbformat_msdos_20261214.out)]`. So the different SP / IX / IY do not
matter to it, and the swap matrix's two boot sectors, Microsoft's and zerobas FORMAT's, both start Microsoft's files.

**So an MSXDOS.SYS may rely on** the entry at `$0100`, BC = HL = its length and page 1 showing the disk ROM, **and
not on SP, IX or IY**, which depend on the boot sector: it sets its own stack first and finds the DPBs itself (ALLOC,
or `$50A9` for drive B) `[M]`.

### The machines where it does not start

- **VG-8020 + NMS 1200**: under openMSX the oracle disk never reaches MSXDOS.SYS (page 0 becomes RAM, `$0006` stays
  0, the screen stays blank for 60 s), with Microsoft's file or ours `[M bootin_slide;
  [bootwatch_20261203.out](../../scratchpad/bootwatch_20261203.out)]`.
- **zerobas's disk ROM** (a machine built from zerobas's pushed commit 91afb407d, so no zerobas build changes it
  during the run, [zb_machine.py](../../probes/dos/zb_machine.py)): loads our file at `$0100` and enters it, with the
  entry state above except DE = `$0001` and F = 44h. A program calling `$F37D`, then `$0005`, then RDSLT is entered
  again every 3.55 s (the CF-3300: once); with RDSLT or `$0005` first it is entered once, then page 0 shows the main
  ROM's slot for the rest of the minute (the CF-3300: RAM) `[M [standin_zb_watch_20261203.out](../../scratchpad/standin_zb_watch_20261203.out),
  [standin_zb_watch123_20261203.out](../../scratchpad/standin_zb_watch123_20261203.out)]`. Microsoft's MSXDOS.SYS
  boots there. Reported to zerobas.

## Open

- The largest MSXDOS.SYS the boot sector loads; whether it ever reads past `$C000` `[A]`.
- Which of the start's settings the CF-3300's ROM needs before `$F37D` works from a full-RAM page 0
  ([rom-surface.md](rom-surface.md)) `[A]`.
- (Settled: zerobas FORMAT's boot sector starts ours and Microsoft's MSXDOS.SYS, with SP / IX / IY of its own -- above; the swap matrix in
  [spec-plan.md](../spec-plan.md)) `[A]`.

## Related

[rom-surface.md](rom-surface.md) (what MSXDOS.SYS calls in the ROM next), [shell.md](shell.md) (loading COMMAND.COM),
[README.md](README.md) (the address map).
