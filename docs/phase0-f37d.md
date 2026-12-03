<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Phase 0, measurement 1 — the disk ROM's own `$F37D`, with no MSXDOS.SYS (D-P0F37D)

> **Measured** 2026-12-03 on National CF-3300, Philips VG-8020 + NMS 1200, zerobas's disk ROM
> (C-BIOS_MSX1_EU_REPACK_DISK as installed on this machine) and Philips NMS 8250 (MSX2). Evidence:
> [f37d_all_20261203.out](../scratchpad/f37d_all_20261203.out) (the final run, all four), plus the CF-3300 runs that
> built the probe up step by step ([run 1](../scratchpad/f37d_CF_run1.out) …
> [run 11](../scratchpad/f37d_CF_run11.out)) and [f37d_vgm2_buf3.out](../scratchpad/f37d_vgm2_buf3.out).
> Probe: [f37dx.asm](../probes/dos/f37dx.asm), harness [f37d_probe.py](../probes/dos/f37d_probe.py).

## Answer

**A MSXDOS.SYS can stand on the ROM's own `$F37D`**, provided it gives the ROM four page-0 services, all published:
CALLF `$0030`, CALSLT `$001C`, ENASLT `$0024`, and an interrupt handler at `$0038` that passes interrupts on to the BIOS
(MSX2 Technical Handbook appendix 1; the handler is our design). With those, every MSX-DOS 1 function answered from a DOS
environment on the CF-3300 and on zerobas's ROM, with the same A as from BASIC `[M E3]`.

**One gap, on two ROMs:** on the VG-8020 + NMS 1200 and the NMS 8250, absolute sector I/O (`$2F` / `$30`) with the
sector buffer in page 0 hangs from that environment. With the buffer in page 3 it works `[M E3 rows 34-38]`. Whether
Microsoft's MSXDOS.SYS does something extra there (a bounce buffer, its own path) is the follow-up D-P0ABSBUF.

## How

A data disk (no MSX-DOS on it at all) boots into Disk BASIC; `AUTOEXEC.BAS` BLOADs our exerciser, which calls
`$F37D` once per row, 47 rows covering every MSX-DOS 1 function (and DSKRST, the console inputs with typed keys,
absolute sectors twice), in three passes:

| pass | environment | page 0 | FCB / DMA / block buffer |
| --- | --- | --- | --- |
| E1 | the published one: slots as Disk BASIC left them, interrupts on (MSX2 TH ch.3 §4: "F37DH ... MSX DISK-BASIC") | the BIOS | page 3 (`$C05C` / `$C080` / `$C400`) |
| E2 | a DOS program's: RAM in all four pages, interrupts off | ours: every entry a **trap** that records which entry was reached | page 0 (`$005C` / `$0080`), block buffer `$4000` |
| E3 | as E2 | ours, with CALLF, CALSLT, ENASLT working and `$0038` → the BIOS handler; every other entry still a trap | as E2 |

E3's services were added one at a time, each because the ROM reached it: CALLF (run 3), CALSLT (run 4), ENASLT and
the interrupt handler (run 5), ENASLT for page 2 (run 7, see below). A row that does not return in 10 s is resumed by
the harness. Every run was predicted first; the misses are in the runs' history below.

## Results

| | CF-3300 | VG-8020 + NMS 1200 | zerobas | NMS 8250 |
| --- | --- | --- | --- | --- |
| E1: rows returned (of 46 run) | 46 | 46 | 46 | 46 |
| E1: interrupts after return | off | on | off, on after console calls | on |
| E2: rows trapped at `$0030` (of 47) | 47 | 47 | 47 | 47 |
| E3: rows returned (of 46 run) | 46 | 44: RDABS, WRABS hang (page-0 buffer) | 46 | 45: WRABS hangs (page-0 buffer) |
| E3: same rows, buffer in page 3 | returned | returned | returned | returned |

Rules, each with its evidence:

1. **From a DOS environment the ROM's `$F37D` reaches CALLF (`$0030`) first, for every function, on all four ROMs**
   `[M E2, 47/47 each]`. So `$F37D` cannot be called with a bare page 0; the caller's page 0 must provide CALLF.
2. **With CALLF working, it next uses CALSLT (`$001C`)** for 21 of 43 rows on the CF-3300 `[M run 3]`, then ENASLT
   (`$0024`) for absolute sectors `[M run 4]`. No other page-0 entry was reached in any E3 run (`$000C` RDSLT, `$0014`
   WRSLT, the RSTs, `$0000`, `$0005` were traps throughout) `[M E3]`, except rule 6.
3. **For absolute sector I/O the ROM switches page 2** with ENASLT, to slot 3-1 on the CF-3300 `[M run 7: "slot 87
   page 2"]`. A caller's own code must therefore not be in page 2 while it calls `$F37D`. (The probe moved to page 3.)
4. **The console needs the BIOS's interrupt handler**: with `$0038` only acknowledging, CONIN and BUFIN wait for ever
   `[M run 4]`; forwarded to the BIOS they read the typed keys `[M run 6]`. The ROM itself enables interrupts during
   disk work (ALLOC took 42 interrupts in E3) `[M run 4 detail]`.
5. **E3 answers as E1** on every row's A (SETDTA's A aside, which no published output defines) on all four ROMs
   `[M E1 vs E3]`, and file data lands in page-0 RAM: RDSEQ leaves SECOND.DAT's record 0 at `$0080` `[M run 4 detail]`.
6. **NMS 8250: WRABS with a page-0 buffer reached `$0005` in its first run**
   `[M [f37d_M2_20261203.out](../scratchpad/f37d_M2_20261203.out) row 35]`, in a second run with C = 01h (console input,
   as an error prompt would; that run's file was overwritten by the final run, so C = 01h is unsaved), and hung in the
   last two runs `[M f37d_vgm2_buf3, f37d_all]`. Not one reproducible behaviour; all are failures.
7. **Function 0 from E3 starts Disk BASIC's warm start** (page 1 switches to the main ROM's slot and the probe is lost)
   `[M run 10's trace, printed in the session, not saved]`. Under MSX-DOS function 0 is MSXDOS.SYS's own warm boot and
   never reaches the ROM, so the table runs it in E2 only.
8. **Interrupt state after a return differs by ROM**: CF-3300 always off; VG and NMS 8250 always on; zerobas off, on
   after its console functions `[M E1]`. A program cannot rely on either; MSXDOS.SYS can normalise it.

## What this means for contract B

| option | what MSXDOS.SYS needs | evidence it works |
| --- | --- | --- |
| **published only**: `$0005` → `$F37D` | page-0 CALLF, CALSLT, ENASLT (pages 0-2), `$0038` → BIOS; code and stack in page 3 while calling; for `$2F` / `$30` a page-3 bounce buffer (or not, on CF-3300 and zerobas) | all 47 rows on CF-3300 and zerobas; all but page-0 absolute sectors on VG and NMS 8250 |
| **the de-facto kernel entries** (`$4030`, `$50A9`, `$47B2`, `$5454`, … as zerobas's ROM implements them) | those entries' contracts, from zerobas's spec, after the provenance check D-KABIPROV | not measured here |

The page-0 services the first option needs are contract C anyway (zerobas measured that programs call `$000C` …
`$0030` under DOS). So the published-only route adds no new surface; it moves the BDOS work into the ROM.

## Open

- **D-P0ABSBUF:** under Microsoft's MSXDOS.SYS on the VG-8020 + NMS 1200 and the NMS 8250, does RDABS / WRABS with
  the DMA at `$0080` work? If it does, MSXDOS.SYS bridges something this probe does not; a bounce buffer is the obvious
  candidate, to measure, not assume `[A]`.
- A buffer in **page 1** for absolute sectors, and for the block functions on VG / NMS 8250 in E3, was not tried
  separately: RDBLK / WRBLK at `$4000` returned on all four `[M E3 rows 21, 27]`, absolute sectors at `$4000` not at all
  `[A]`.
- zerobas's ROM was the machine installed here, not rebuilt from [pins/zerobas.pin](../pins/zerobas.pin) `[A]`.
- The `$F37D` registers outside each function's published outputs differ between ROMs (zerobas most) `[M E1]`;
  whether any program depends on one is for the corpus scan (D-P0CORPUS).
