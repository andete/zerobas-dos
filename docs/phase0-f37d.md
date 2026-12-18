<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Phase 0, measurement 1 — the disk ROM's own `$F37D`, with no MSXDOS.SYS (D-P0F37D, D-P0ABSBUF, D-ABSBRIDGE)

These are the phase-0 lab notes, kept as measured then; the current description of the ROM surface (contract B)
is [rom-surface.md](interface/rom-surface.md) in [interface/](interface/README.md). A later finding that overturns a
rule here is noted at the rule.

Measured 2026-12-03 on five disk ROMs: National CF-3300; Philips VG-8020 with a Philips NMS 1200 and with a
Sony HBD-F1 (zerobas's `Philips_VG_8020_HBDF1` machine); zerobas's disk ROM (C-BIOS_MSX1_EU_REPACK_DISK as
installed on this machine); Philips NMS 8250 (MSX2). Evidence: [f37d_all_20261203.out](../evidence/f37d_all_20261203.out)
(the final run, all five), the CF-3300 runs that built the probe up ([run 1](../evidence/f37d_CF_run1.out),
[2](../evidence/f37d_CF_run2.out), [3](../evidence/f37d_CF_run3.out), [4](../evidence/f37d_CF_run4.out), [5](../evidence/f37d_CF_run5.out), [6](../evidence/f37d_CF_run6.out), [7](../evidence/f37d_CF_run7.out), [8](../evidence/f37d_CF_run8.out), [9](../evidence/f37d_CF_run9.out) and
[11](../evidence/f37d_CF_run11.out)), [f37d_vgm2_buf3.out](../evidence/f37d_vgm2_buf3.out),
[f37d_M2_20261203.out](../evidence/f37d_M2_20261203.out), and under Microsoft's MSX-DOS
[absbuf_20261203.out](../evidence/absbuf_20261203.out) / [absbuf_HB_20261203.out](../evidence/absbuf_HB_20261203.out).
D-ABSBRIDGE: [transplant_CF_20261203.out](../evidence/transplant_CF_20261203.out),
[transplant_CF_wide.out](../evidence/transplant_CF_wide.out), [transplant_CF_code_coarse.out](../evidence/transplant_CF_code_coarse.out),
[transplant_CF_kernel.out](../evidence/transplant_CF_kernel.out), [transplant_CF_all.out](../evidence/transplant_CF_all.out),
[absbridge_v5_ram.out](../evidence/absbridge_v5_ram.out), [absbridge_20261203.out](../evidence/absbridge_20261203.out),
[absbridge_stack512.out](../evidence/absbridge_stack512.out), [absbridge_v5.out](../evidence/absbridge_v5.out),
[absbridge_v5_traps.out](../evidence/absbridge_v5_traps.out).
Probes: [f37dx.asm](../probes/dos/f37dx.asm) + [f37d_probe.py](../probes/dos/f37d_probe.py);
[absbuf.asm](../probes/dos/absbuf.asm) + [absbuf_probe.py](../probes/dos/absbuf_probe.py);
[absbridge.asm](../probes/dos/absbridge.asm) + [absbridge_probe.py](../probes/dos/absbridge_probe.py); the page-0
services both `$F37D` probes share: [p0svc.inc](../probes/dos/p0svc.inc).

## Answer

**A MSXDOS.SYS can stand on the ROM's own `$F37D`**, given four page-0 services, all published (MSX2 Technical
Handbook appendix 1): CALLF `$0030`, CALSLT `$001C`, ENASLT `$0024`, and an interrupt handler at `$0038` that passes
interrupts on to the BIOS (the handler is our design). With those, every MSX-DOS 1 function answered from a DOS
environment with the same A as from BASIC on the CF-3300, the HBD-F1 and zerobas's ROM `[M E3]`.

**One gap, on two ROMs, with a measured workaround** (since resolved: the NMS 8250's was our stale SLTTBL, rule 18; the NMS 1200's an openMSX extension bug, rule 6): on the NMS 1200 and the NMS 8250, absolute sector I/O (`$2F` /
`$30`) with the sector buffer in page 0 hangs from that environment; with the buffer in page 3 it works on all five
`[M E3 rows 34-38]`. Under Microsoft's MSXDOS.SYS a page-0 buffer works (NMS 8250, CF-3300, HBD-F1) `[M absbuf]`, so
the machine's state bridges it; which state differs per ROM (D-ABSBRIDGE, below): on the NMS 8250 the disk ROM's own
DOS boot is enough (a stand-in MSXDOS.SYS of ours works), on the CF-3300 it takes what Microsoft's MSXDOS.SYS sets up
at its start. A page-3 bounce buffer for `$2F` / `$30` works in every state on every ROM measured.

## How

A data disk (no MSX-DOS on it at all) boots into Disk BASIC; `AUTOEXEC.BAS` BLOADs our exerciser, which calls
`$F37D` once per row, 47 rows covering every MSX-DOS 1 function (plus DSKRST, the console inputs with typed keys, and
absolute sectors twice: buffer in page 0, then in page 3), in three passes:

| pass | environment | page 0 | FCB / DMA / block buffer |
| --- | --- | --- | --- |
| E1 | the published one: slots as Disk BASIC left them, interrupts on (MSX2 TH ch.3 §4: "F37DH ... MSX DISK-BASIC") | the BIOS | page 3 (`$C05C` / `$C080` / `$C400`) |
| E2 | a DOS program's: RAM in all four pages, interrupts off | ours: every entry a **trap** that records which entry was reached | page 0 (`$005C` / `$0080`), block buffer `$4000` |
| E3 | as E2 | ours, with CALLF, CALSLT, ENASLT working and `$0038` → the BIOS handler; every other entry still a trap | as E2 |

E3's services were added one at a time, each because the ROM reached it: CALLF (run 3), CALSLT (run 4), ENASLT and
the interrupt handler (run 5), ENASLT for page 2 (run 7). Two probe bugs were found on the way and fixed: CALLF /
CALSLT first restored every page's slot instead of the target page's only, and the secondary-slot switch first ran
from page 3 itself (the HBD-F1, in expanded slot 1, exposed it); it now runs from a routine in our page 0, as a BIOS
does from its own. A row that does not return in 10 s is resumed by the harness. Every run was predicted first.

For D-P0ABSBUF, a .COM exerciser runs from AUTOEXEC.BAT on a copy of the oracle disk under Microsoft's MSXDOS.SYS /
COMMAND.COM: RDABS sector 1 with the buffer at `$C000`, `$8000`, `$4000`, `$2000`, and WRABS the same bytes back when
the read is a FAT.

## Results

| | CF-3300 | VG + NMS 1200 | VG + HBD-F1 | zerobas | NMS 8250 |
| --- | --- | --- | --- | --- | --- |
| E1: rows returned (of 46 run) | 46 | 46 | 46 | 46 | 46 |
| E1: interrupts after return | off | on | off | off; on after console calls | on |
| E2: rows trapped at `$0030` (of 47) | 47 | 47 | 47 | 47 | 47 |
| E3: rows returned (of 46 run) | 46 | 44: RDABS, WRABS hang (page-0 buffer) | 46 | 46 | 45: WRABS hangs (page-0 buffer) |
| E3: absolute sectors, buffer in page 3 | returned | returned | returned | returned | returned |
| MSX-DOS: RDABS / WRABS, buffer in page 3, 2, 1, 0 | all return 00 | DOS does not boot (below) | all return 00 | not run | all return 00 |

Rules, each with its evidence:

1. **From a DOS environment the ROM's `$F37D` reaches CALLF (`$0030`) first, for every function, on all five ROMs**
   `[M E2, 47/47 each]`. So `$F37D` cannot be called with a bare page 0; the caller's page 0 must provide CALLF.
2. **With CALLF working, it next uses CALSLT (`$001C`)** for 21 of 43 rows on the CF-3300 `[M run 3]`, then ENASLT
   (`$0024`) for absolute sectors `[M run 4]`. No other page-0 entry was reached in any E3 run (`$000C` RDSLT, `$0014`
   WRSLT, the RSTs, `$0000`, `$0005` were traps throughout) `[M E3]`, except rule 6.
3. **For absolute sector I/O the ROM switches page 2** with ENASLT, to slot 3-1 on the CF-3300 `[M run 7: "slot 87
   page 2"]`. A caller's own code must therefore not be in page 2 while it calls `$F37D`.
4. **The console needs the BIOS's interrupt handler**: with `$0038` only acknowledging, CONIN and BUFIN wait for ever
   `[M run 4]`; forwarded to the BIOS they read the typed keys `[M run 6]`. The ROM itself enables interrupts during
   disk work (ALLOC took 42 interrupts in E3) `[M run 4 detail]`.
5. **E3 answers as E1** on every row's A (SETDTA's A aside, which no published output defines) on all five ROMs where
   the row returns `[M E1 vs E3]`, and file data lands in page-0 RAM: RDSEQ leaves SECOND.DAT's record 0 at `$0080`
   `[M run 4 detail]`.
6. **NMS 1200 and NMS 8250: absolute sectors with a page-0 buffer fail from E3** (**resolved**: the NMS 8250's part was our stale SLTTBL, rule 18; the NMS 1200's was openMSX's NMS 1200 extension, which made the WD2793's registers reachable only in page 1 -- corrected in openMSX 6f9fe7250 (2026-12-13, `mem size 0x8000`); with that file both rows return 00 with and without `--sltsync`, no other row changes `[M [nms1200_fix_20261215.out](../evidence/nms1200_fix_20261215.out)]`). The NMS 1200 hangs on RDABS and
   WRABS; the NMS 8250 hung on WRABS in the last three runs and reached `$0005` in its first
   `[M [f37d_M2_20261203.out](../evidence/f37d_M2_20261203.out) row 35]` (a second run showed C = 01h, console input,
   as an error prompt would; that file was overwritten, so C = 01h is unsaved). With the buffer at `$C400` both return
   00 `[M E3 rows 37, 38]`.
7. **Under Microsoft's MSX-DOS, RDABS / WRABS work with the buffer in every page** on the CF-3300, the HBD-F1 and the
   NMS 8250, reading the same FAT sector (`F9 FF FF 03`, sum `C15D`) each time `[M absbuf]`.
8. **Function 0 from E3 starts Disk BASIC's warm start** (page 1 switches to the main ROM's slot and the probe is lost)
   `[M run 10's trace, printed in the session, not saved]`. Under MSX-DOS function 0 is MSXDOS.SYS's own warm boot and
   never reaches the ROM, so the table runs it in E2 only.
9. **Interrupt state after a return differs by ROM**: CF-3300 and HBD-F1 always off; NMS 1200 and NMS 8250 always on;
   zerobas off, on after its console functions `[M E1]`. A program cannot rely on either; MSXDOS.SYS can normalise it.
10. **Resolved, an openMSX bug** (the same extension fix as rule 6): with the corrected file the oracle disk boots to COMMAND 1.08's date prompt and DIR works `[M [nms1200_fix_boot_20261215.out](../evidence/nms1200_fix_boot_20261215.out)]`. As first measured: **in openMSX, the oracle disk does not boot MSX-DOS on the VG-8020 + NMS 1200**: page 0 becomes RAM, then `$0006`
    stays 0 and the screen blank for 60 s `[M [bootwatch_20261203.out](../evidence/bootwatch_20261203.out)]`. So that ROM has no Microsoft-DOS reading.

## D-ABSBRIDGE: where the page-0 sector buffer is bridged

Each variant boots a copy of the oracle disk; V1-V4 run our exerciser as a .COM under Microsoft's MSXDOS.SYS /
COMMAND.COM, V5 replaces MSXDOS.SYS's contents on the copy with a stand-in of ours (a NOP sled, then a stub that
copies the exerciser to `$C800`), so no Microsoft code runs after the boot sector. Sector 1 is read and written back,
buffer at `$C400` (page 3) and `$2000` (page 0).

| variant | entry | page 0 | CF-3300 | VG + HBD-F1 | NMS 8250 |
| --- | --- | --- | --- | --- | --- |
| V1 | `$0005` | Microsoft's | both | both | both |
| V2 | `$F37D` | Microsoft's | both | both | both |
| V3 | `$F37D` | ours (CALLF, CALSLT, ENASLT, `$0038`) over Microsoft's | both | both | both |
| V4 | `$0005` | ours over Microsoft's | page 0: read leaves zeros, write hangs | both | both |
| V5 | `$F37D` | ours; our stand-in MSXDOS.SYS, every other entry a trap | page 0: read works, write hangs, no entry reached | both | both |
| E3 (above) | `$F37D` | ours, after a Disk BASIC boot | both | both | page 0: write hangs |

"both" = the page-3 and the page-0 buffer read and write back the FAT sector, A = 00.

Rules:

11. (Void 2026-12-15: the E3 failure was our stale SLTTBL, rule 18.) **On the NMS 8250 the bridge is the disk ROM's DOS-boot state**: after a Disk BASIC boot our page-0 services fail on
    a page-0 buffer (E3); after the ROM's DOS boot the same services work, with Microsoft's MSXDOS.SYS (V3) and without
    it (V5) `[M absbridge_stack512, absbridge_v5]`. Our MSXDOS.SYS, booted the same way, inherits it.
12. (Void 2026-12-15: V4 and V5 work with SLTTBL kept, rule 18.) **On the CF-3300 a page-0 WRABS needs more than the ROM's DOS boot**: it works after a Disk BASIC boot (E3) and
    after Microsoft's MSXDOS.SYS has started (V3), and hangs after the ROM's DOS boot with our stand-in (V5) without
    reaching any page-0 entry (all were traps) `[M absbridge_v5_traps]`. So Microsoft's MSXDOS.SYS sets up some state at
    its start that the write path needs; pinning it means reading the disk ROM's work area (`$F100`-`$F37F`), which the
    capture library masks because the ROM's resident code lives there too `[A]`.
13. **V4 on the CF-3300** (Microsoft's `$0005` with our routines under it) fails on page 0 in both runs: Microsoft's
    kernel and our routines do not combine there. It does not arise for our own MSXDOS.SYS `[M absbridge_20261203,
    absbridge_stack512]`.
14. **The TPA top (`$0006`) under Microsoft's MSX-DOS is `$D606` on the CF-3300, the VG + HBD-F1 and the NMS 8250**
    `[M absbridge V1-V4]` (the floor ruled 2026-12-02 for our `$0006`).
15. **A page-3 buffer works in every variant and state, on every ROM measured** `[M all of the above]`.

16. **On the CF-3300 the needed state is not a data cell in page 3's data areas.** Two CF-3300s in one openMSX process
    (rulings 2026-12-03): A under Microsoft's MSX-DOS, B under our stand-in, both paused just before the page-0 WRABS.
    They differ in 445 cells of `$DE00`-`$F37F` and the published work area, 474 with `$DD0E`-`$DDFF` and
    `$FFE7`-`$FFFE` added (addresses only, never values). Transplanting **all** of them from A into B still leaves B's
    write hanging; with nothing transplanted it hangs; A released writes `[M transplant_CF_20261203, transplant_CF_wide]`.
    What remains: code areas (the hooks, the inter-slot routines in RAM, Microsoft's resident kernel at `$D606`-`$DD0D`),
    pages 0-2, or state outside memory (FDC, VDP, interrupt mode) `[A]`.

17. **Microsoft's MSXDOS.SYS changes no hook, no inter-slot routine and nothing in `$FFCA`-`$FFFE`**: those ranges are
    identical between the two CF-3300s `[M transplant_CF_code_coarse: DIFF 0 each]`. Transplanting everything from
    `$D606` up, code included (2,126 / 2,131 bytes), still leaves B hanging `[M transplant_CF_code_coarse,
    transplant_CF_kernel]`. Transplanting all of pages 0-3 but our own program (10,744 bytes) crashes B
    `[M transplant_CF_all]`: the method's limit, a machine whose CPU and I/O state differ.
18. **After the disk ROM's DOS boot, the CF-3300's page 1 still shows the disk ROM (slot 3-1); under Microsoft's
    MSX-DOS it shows RAM (3-0)** `[M transplant_CF_20261203 SLOTS]`. Setting RAM there is MSXDOS.SYS's job. With our
    stand-in setting RAM in pages 0-2, the CF-3300's `$F37D` hangs on every absolute sector call, page-3 buffer
    included; the NMS 8250 and the HBD-F1 then answer everything, page-0 buffer included `[M absbridge_v5_ram]`.

    | CF-3300 state | page 1 | page-3 buffer | page-0 buffer |
    | --- | --- | --- | --- |
    | Disk BASIC boot, our DOS environment (E3) | RAM | works | works |
    | disk ROM's DOS boot, our stand-in | disk ROM | works | write hangs |
    | disk ROM's DOS boot, our stand-in | RAM | read hangs | read hangs |
    | Microsoft's MSX-DOS started | RAM | works | works |

    So after a DOS boot the CF-3300's ROM expects something Microsoft's MSXDOS.SYS does at its start, and it is not a
    page-3 data cell, a hook, or Microsoft's kernel with page 3's state `[M rules 16, 17]`. What MSXDOS.SYS does at its
    start (its calls into the ROM: targets and registers, black-box) is D-P0SURFACE's ground `[A]`.

    **Resolved 2026-12-15: it was our slot routines, not Microsoft's start.** The BIOS keeps a copy of each expanded
    slot's secondary-slot register in SLTTBL (`$FCC5` + the primary slot, MSX2 TH appendix 4) and restores from it;
    our p0svc.inc wrote the register and left SLTTBL stale. On the CF-3300 RAM (3-0) and the disk ROM (3-1) share
    slot 3, so every page-1 switch changed that register; on the NMS 8250 and the HBD-F1 the hang did not appear. The
    stand-in with SLTTBL kept in step (variant 11, p0svc.inc SLTSYNC) reads and writes with the page-3 and the page-0
    buffer on all three machines, where variant 5 hangs as before on the CF-3300 -- predicted from the same bug in our
    kernel (M1 slice 1), then run `[M [absbridge_slt_20261215.out](../evidence/absbridge_slt_20261215.out)]`. Our
    MSXDOS.SYS keeps SLTTBL and passes RDABS / WRABS through `$0005` and `$F37D` with buffers in pages 0, 2, 3 on the
    three machines `[M [absk_20261215.out](../evidence/absk_20261215.out)]`. Rules 16 and 17 stand as measured (they
    looked for the cause in memory; it was in our routines' bookkeeping).

    **Rerun the same day, the other page-0-buffer failures from our environment** (each predicted, old and new side by
    side `[M [slt_f37d_20261215.out](../evidence/slt_f37d_20261215.out), [slt_absbridge_20261215.out](../evidence/slt_absbridge_20261215.out)]`):

    | case | as first run | SLTTBL kept |
    | --- | --- | --- |
    | V4 on the CF-3300 (`$0005`, our page 0 over Microsoft's), page-0 buffer | read gives zeros, write hangs | read and write work (V12) |
    | E3 on the NMS 8250 (rule 6), page-0 WRABS | hangs | works (`f37d_probe --sltsync`) |
    | E3 on the NMS 1200 (rule 6), page-0 RDABS and WRABS | hang | **still hang** |

    Every other row as before. So rules 11 and 12 are void (the "bridge" was SLTTBL), and rule 6 holds for the NMS
    1200 only: its page 3 sits in slot 3 unexpanded (`page3 slot=3-`), so it has no secondary register to keep and
    its failure has another cause. A page-3 buffer still works everywhere (rule 15).

    **That cause was openMSX's NMS 1200 extension** (rerun 2026-12-15, predicted): the installed openMSX's file maps
    the WD2793's registers in page 1 only; Joost's correction (openMSX 6f9fe7250, 2026-12-13) maps them in page 2 as
    well. On an overlay user share holding the corrected file (the installed openMSX untouched), E3 rows 34 and 35 on
    the NMS 1200 return `A=00 HL=0000 DE=0001 BC=0001` without and with `--sltsync`; the other 139 rows are as before
    `[M [nms1200_fix_20261215.out](../evidence/nms1200_fix_20261215.out), run by [nms1200_fix.sh](../probes/dos/runs/nms1200_fix.sh)]`. Rule 6 is void.

The transplant method is checked by `make transplant-selftest` (two C-BIOS machines, our own program, one planted cell
among 16 noise cells; it must find exactly that cell). Two openMSX facts it relies on, measured on the way: a
`reverse goto` comes back as a new machine id, and after it openMSX replays the old future, debugger writes included,
until `reverse truncatereplay`.

A probe bug on the way: absbridge first gave itself a 96-byte stack, which the kernel, nested inter-slot calls and the
BIOS interrupt handler overflowed into its variables (NMS 8250 V3 crashed, CF V4 misread); with 512 bytes NMS 8250 V3
works and CF V4 still fails as in rule 13 `[M absbridge_20261203 vs absbridge_stack512]`.

## What this means for contract B

| option | what MSXDOS.SYS needs | evidence it works |
| --- | --- | --- |
| **published only**: `$0005` → `$F37D` | page-0 CALLF, CALSLT, ENASLT (pages 0-2), `$0038` → BIOS; code and stack in page 3 while calling; for `$2F` / `$30` a page-3 bounce buffer | all rows on all five ROMs; the bounce case is "buffer in page 3", which worked in every state (rule 15). Without the bounce: NMS 8250 fine after the ROM's DOS boot (rule 11), CF-3300 page-0 writes hang (rule 12) |
| **the de-facto kernel entries** (`$4030`, `$50A9`, `$47B2`, `$5454`, … as zerobas's ROM implements them) | those entries' contracts, from zerobas's spec, after the provenance check D-KABIPROV | Microsoft's MSXDOS.SYS calls the same entries with the same registers on three vendors' ROMs ([phase0-surface.md](phase0-surface.md)) |

**Decided 2026-12-03** ([spec-plan.md](spec-plan.md), rulings, "Contract B"): the second option, with one change from
the row above -- each entry's contract is measured black-box on the references' ROMs by calling it, not taken from
zerobas's spec; zerobas's ROM is one more ROM in the matrix, so the provenance check D-KABIPROV was closed as not
needed. The result is [rom-surface.md](interface/rom-surface.md).

The page-0 services the first option needs are contract C anyway (zerobas measured that programs call `$000C` …
`$0030` under DOS). So the published-only route adds no new surface; it moves the BDOS work into the ROM.

## Open (as of phase 0)

- **What Microsoft's MSXDOS.SYS does at its start that the CF-3300's ROM needs after a DOS boot** (rules 12, 16-18)
  `[A]`: not memory state the transplant can carry. Next: measure MSXDOS.SYS's start black-box (its calls into the ROM,
  their registers) under D-P0SURFACE. (Resolved 2026-12-15, rule 18: nothing of Microsoft's start was needed; the hang
  was our stand-in's slot routines leaving SLTTBL stale.)
- Absolute sectors with the buffer in **page 1 or 2** from E3 were not tried `[A]`; RDBLK / WRBLK at `$4000` returned
  on all five `[M E3 rows 21, 27]`.
- zerobas's ROM was the machine installed here, not rebuilt from [pins/zerobas.pin](../pins/zerobas.pin) `[A]`.
- The registers outside each function's published outputs differ between ROMs (zerobas most) `[M E1]`; whether any
  program depends on one is for the corpus scan (D-P0CORPUS).
