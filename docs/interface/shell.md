<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSXDOS.SYS and COMMAND.COM — loading, checking, reloading the shell (contract D)

> **Spec:** DRAFT 1 (2026-12-03). Published: MSX2 Technical Handbook ch.3 §1.3, §2.1 `[P]`. Measured on the National
> CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 under Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08.
> Their calls on each other and the addresses of the cells one uses in the other's memory are recorded by ruling
> 2026-12-03; a cell's meaning comes only from its effect when our own bytes are written into it, never from a value
> Microsoft's code put there ([commandcom_CF_20261203.out](../../scratchpad/commandcom_CF_20261203.out),
> [commandcom_HBM2_20261203.out](../../scratchpad/commandcom_HBM2_20261203.out),
> [cells_CF_20261203.out](../../scratchpad/cells_CF_20261203.out), [cells_HBM2_20261203.out](../../scratchpad/cells_HBM2_20261203.out),
> [cells3_CF_20261203.out](../../scratchpad/cells3_CF_20261203.out),
> [regshell_words_CF_20261203.out](../../scratchpad/regshell_words_CF_20261203.out),
> [regshell_words2_CF_20261203.out](../../scratchpad/regshell_words2_CF_20261203.out),
> [session_reload_20261203.out](../../scratchpad/session_reload_20261203.out); probes
> [commandcom_probe.py](../../probes/dos/commandcom_probe.py), [regshell.asm](../../probes/dos/regshell.asm)). The lab
> notes: [phase0-surface.md](../phase0-surface.md) "Contract D".

## Summary

MSXDOS.SYS loads COMMAND.COM at `$0100` like any program. COMMAND.COM then **registers its resident part** with
MSXDOS.SYS: three words in MSXDOS.SYS's memory give the start, the length in words, and the 16-bit sum of those words.
After every external program (its RET to `$0000`, or function 00h) MSXDOS.SYS sums that area again. If the sum
matches, it jumps to the registered start; if not, it reloads COMMAND.COM from disk and enters it at `$0100`, asking
for the DOS disk if the file is not there. COMMAND.COM keeps its batch-file state in MSXDOS.SYS's memory too, so a
batch file survives the programs it runs.

The two files talk only through `$0005`, these cells, and the warm boot; COMMAND.COM makes no direct ROM call `[M]`.

## Specification

### The checksum registration

| cell (MSXDOS.SYS's memory) | meaning | the experiment | |
| --- | --- | --- | --- |
| `$D613`-`$D614` | start of the checked area; also **where MSXDOS.SYS re-enters** after a passing check (`$C300` for COMMAND.COM 1.08) | `$C400` written: MSXDOS.SYS sums `$C400`-`$D445` instead and, mismatching, reloads | `[M cells]` |
| `$D615`-`$D616` | length **in words** (`$0823` for 1.08: `$C300`-`$D345`) | a block of ours registered with 14 → 28 bytes read; `$C400` written: it reads past the TPA's top | `[M regshell, cells]` |
| `$D617`-`$D618` | the **16-bit sum of the little-endian words** | the right sum over our own block: our block runs; a byte sum and three other candidates: rejected, reload | `[M regshell_words, regshell_words2]` |

COMMAND.COM writes these three words at its start and again after every reload `[M commandcom]`.

### The warm path

| step | what happens | |
| --- | --- | --- |
| a program ends: RET (to the `$0000` left on its stack) or function 00h | control reaches MSXDOS.SYS's warm boot | `[P 1.3]` `[M]` |
| the check | MSXDOS.SYS sums the registered area (for 1.08 it reads `$C300`-`$D345`) | `[P 1.3]` `[M]` |
| passing | MSXDOS.SYS enters the registered start (`$C300`) with HL = that start, SP = `$DC00` | `[M commandcom, cells3, regshell]` |
| failing | COMMAND.COM is loaded again and entered at `$0100` with **BC = HL = its length** (as MSXDOS.SYS's own entry) | `[M regshell_words]` |
| which drive the reload reads | **the default drive**. With two drives (NMS 8255) and `B>` current, `A:CLOBBER` is followed by "Insert DOS disk in default drive" while B's disk has no COMMAND.COM; once a DOS disk is in B, a key reloads it and `B>` returns `[M [cmd_twodrive_20261213.out](../../scratchpad/cmd_twodrive_20261213.out)]`. On a one-drive machine: with `B>` current on a one-drive machine, `A:CLOBBER` (run from A:) is followed by "Insert diskette for drive B:", then the reload and `B>`; `A:TINY`, which leaves COMMAND.COM intact, asks for no disk | `[M [cmd_reload_drive_20261203.out](../../scratchpad/cmd_reload_drive_20261203.out)]` |
| no COMMAND.COM on the disk | "Insert DOS disk in default drive" / "and strike any key when ready"; a key with it still missing asks again; with it present, a key reloads it and returns to `A>` | `[P 1.3]` `[M session_reload]` |

The Handbook's prompt reads "INSERT A DISKETTE"; the wording is free, the keys and the result are not (ruling
2026-12-02) `[P]`.

### The other cells

| cell | meaning | | |
| --- | --- | --- | --- |
| `$D619` | **a batch file is running**: FFh written makes the next prompt "Insert disk with batch file / and strike any key when ready" | read every command | `[M cells]` |
| `$D61A` | **COMMAND.COM's warm flag**: written non-zero at its first start; when MSXDOS.SYS reloads it (entry at `$0100`) and the cell reads 00h, COMMAND.COM starts as at power-on -- banner, date prompt -- instead of going straight to the prompt. 00h written before TINY: TINY and DIR re-enter normally, the reload after CLOBBER shows "COMMAND version 1.08" and the date prompt; 01h / FFh: no change | read every command | `[M [cells4_20261203.out](../../scratchpad/cells4_20261203.out)]` |
| `$D61B`-`$D658` | the running batch file's state; all of it written when a batch starts | | `[M cells3]` |
| `$D62F`-`$D63B` | **the running batch file's FCB**: `TEST    BAT` written there with `$D619` = FFh, then `REM`: TEST.BAT's next line runs. It is not the reload's file name | | `[M cells3]` |
| `$DBFE`-`$DBFF` | COMMAND.COM's stack (it is entered with SP = `$DC00`) | | `[M cells3]` |

Disk-ROM work-area cells COMMAND.COM uses `[M commandcom, cells3]`:

| cell | meaning | |
| --- | --- | --- |
| `$F23B` | printer echo (Ctrl-P): 01 written, output waits for a printer; read and written every command | `[M]` |
| `$F30E` | the date format: 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY (DIR, DATE; [DATE.md](../command/DATE.md)) | `[M]` |
| `$F338` | **the clock flag**: non-zero, COMMAND.COM skips the cold-start date prompt. The NMS 8250 (clock) with 00h written at COMMAND.COM's start asks the date and shows DOS's own date (`Sun  1-01-1984`), not the clock's; 01h there, or 00h on the CF-3300 (no clock), changes nothing | `[M [cells4_20261203.out](../../scratchpad/cells4_20261203.out)]` |

Published cells it reads: `$0007`, `$005C`-`$005D`, `$0081`; `$F3B0` LINLEN, `$F3DD` CSRX `[M]` `[P MSX2 TH appendix 4]`.
DIR's layout follows the screen width ([DIR.md](../command/DIR.md)), likely read from LINLEN `[A]`. It writes `$005C`-`$007C` and
`$0080`-`$0081` before running a program `[M]` `[P 2.4]`.

### Cold start

| item | | |
| --- | --- | --- |
| MSXDOS.SYS prints the banner ("MSX-DOS version 1.03", "Copyright 1984 by Microsoft") before COMMAND.COM starts | 53 characters through the ROM's DIRIO | `[M msxstart]` |
| COMMAND.COM prints "COMMAND version 1.08" | | `[M]` |
| AUTOEXEC.BAT on the disk: run as a batch file, in place of the date prompt | first boot only | `[P 1.3]` `[M]` |
| no AUTOEXEC.BAT: the date prompt unless `$F338` is non-zero (the NMS 8250, which has a clock) | | `[M]` |

### Mixing the two

- **Microsoft's COMMAND.COM on our MSXDOS.SYS** needs `$0005`; the cells `$D613`-`$D658` and `$DBFE`-`$DBFF` with
  the meanings above; the warm path (check, enter the registered start, or reload and enter `$0100` with BC = HL = the
  length); and the disk ROM's `$F23B`, `$F30E`, `$F338` as the ROM keeps them `[M]`.
- **Our COMMAND.COM on Microsoft's MSXDOS.SYS** registers its own resident area at `$D613`-`$D618` (any start and
  length: MSXDOS.SYS re-enters at the start it is given), keeps `$D619` and the batch block, and expects the reload at
  `$0100` `[M regshell]`.

## Open

- The batch block's layout beyond the FCB; `$D61A` = 00h during a batch file (that run's keys were mistimed) `[A]`.
- Who sets `$F338` (the disk ROM at its start, from the clock's presence?) and `$D61A` = 00h at power-on (MSXDOS.SYS,
  so our MSXDOS.SYS must clear it) `[A]`; whether AUTOEXEC.BAT also follows `$D61A` `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md), [batch.md](../command/batch.md),
[README.md](README.md).
