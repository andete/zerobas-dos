<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSXDOS.SYS and COMMAND.COM — loading, checking, reloading the shell (contract D)

> **Spec:** DRAFT 1 (2026-12-03), review pass 1 (2026-12-14) applied. Published: MSX2 Technical Handbook ch.3 §1.3, §2.1 `[P]`. Measured on the National
> CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (the reload drive also on the NMS 8255) under Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08.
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

The two files talk only through `$0005`, these cells, and the warm boot. COMMAND.COM's own direct ROM calls are the two
handovers, BASIC (`$4022`) and FORMAT (`$4025`) ([rom-surface.md](rom-surface.md)); no other was seen in the commands
traced (the date prompt, TINY, DIR, CLOBBER, REM, a batch file, BASIC, FORMAT) `[M]`. All runs had `($0006)` =
`$D606`: whether the cells below move with `($0006)` on another configuration is not measured `[A]`.

## Specification

### The checksum registration

| cell (MSXDOS.SYS's memory) | meaning | the experiment | |
| --- | --- | --- | --- |
| `$D613`-`$D614` | start of the checked area; also **where MSXDOS.SYS re-enters** after a passing check (`$C300` for COMMAND.COM 1.08) | `$C400` written: MSXDOS.SYS sums `$C400`-`$D445` instead and, mismatching, reloads | `[M cells]` |
| `$D615`-`$D616` | length **in words** (`$0823` for 1.08: `$C300`-`$D345`) | a block of ours registered with 7 → 14 bytes read (`$B000`-`$B00D`); `$C400` written: the whole watched TPA is read (wrapping; reads above the top are not watched). **Length 0** (start 0, sum 0, cells X2): the whole TPA is read and COMMAND.COM reloaded -- 0 is not an empty area that passes | `[M regshell_words, cells]` |
| `$D617`-`$D618` | the **16-bit sum of the little-endian words** | the right sum over our own block (`$359F`): our block runs; a byte sum and three other candidates: rejected (the reload at `$0100` logged for the byte sum; for the others only that our block did not run). **The whole word is compared**: `$35A0` (low byte off) and `$369F` (high byte off) both reload `[M [reg_bytes_20261214.out](../../scratchpad/reg_bytes_20261214.out)]` | `[M regshell_words, regshell_words2]` |

COMMAND.COM writes these three words at its start and again after every reload `[M commandcom]`.

### The warm path

| step | what happens | |
| --- | --- | --- |
| a program ends: RET (to the `$0000` left on its stack) or function 00h | control reaches MSXDOS.SYS's warm boot | `[P 1.3]` `[M]` |
| the check | MSXDOS.SYS sums the registered area (for 1.08 it reads `$C300`-`$D345`) | `[P 1.3]` `[M]` |
| passing | MSXDOS.SYS enters the registered start **by RET**, with HL = that start, SP = `$DC00` (our block at `$B000`: HL = `$B000`, DE = the sum `$359F`, BC = 0; COMMAND.COM at `$C300`: HL = `$C300`) | `[M commandcom, cells3, [reg_bytes_20261214.out](../../scratchpad/reg_bytes_20261214.out)]` |
| failing | COMMAND.COM is loaded again and entered at `$0100` with **BC = HL = its length** (`$1980`, 6,528 bytes, a whole number of 128-byte records: "the file's size" and "the bytes read" are not separated `[A]`), SP = `$DC00` | `[M regshell_words2, cells3, cells4]` |
| other exits | Ctrl-C, Ctrl-STOP, Abort on a disk error, a direct `JP $0000`: not traced; function 00h measured only with COMMAND.COM intact | `[A]` |
| which drive the reload reads | **the default drive**. With two drives (NMS 8255) and `B>` current, `A:CLOBBER` is followed by "Insert DOS disk in default drive" while B's disk has no COMMAND.COM; once a DOS disk is in B, a key reloads it and `B>` returns `[M [cmd_twodrive_20261213.out](../../scratchpad/cmd_twodrive_20261213.out)]`. On a one-drive machine: with `B>` current on a one-drive machine, `A:CLOBBER` (run from A:) is followed by "Insert diskette for drive B:", then the reload and `B>`; `A:TINY`, which leaves COMMAND.COM intact, asks for no disk | `[M [cmd_reload_drive_20261203.out](../../scratchpad/cmd_reload_drive_20261203.out)]` |
| no COMMAND.COM on the disk | "Insert DOS disk in default drive" / "and strike any key when ready"; a key with it still missing asks again; with it present, a key reloads it and returns to `A>` | `[P 1.3]` `[M session_reload]` |

The Handbook's prompt reads "INSERT A DISKETTE"; the wording is free, the keys and the result are not (ruling
2026-12-02) `[P]`.

### The other cells

| cell | meaning | | |
| --- | --- | --- | --- |
| `$D619` | **a batch file is running**: FFh written makes the next prompt "Insert disk with batch file / and strike any key when ready"; with no batch file there the prompt repeats (cells X6). Other non-zero values, and what COMMAND.COM writes when a batch ends, are not measured `[A]` | read every command | `[M cells]` |
| `$D61A` | **COMMAND.COM's warm flag**: written non-zero at its first start; when MSXDOS.SYS reloads it (entry at `$0100`) and the cell reads 00h, COMMAND.COM starts as at power-on -- banner, date prompt -- instead of going straight to the prompt. 00h written before TINY: TINY and DIR re-enter normally, the reload after CLOBBER shows "COMMAND version 1.08" and the date prompt; 01h / FFh: no change. Measured on the CF-3300 (no clock) only | read at COMMAND.COM's start and at a reload | `[M [cells4_20261203.out](../../scratchpad/cells4_20261203.out)]` |
| `$D61B`-`$D658` | the running batch file's state; all of it written when a batch starts; `$D62F`-`$D63B` also written at COMMAND.COM's cold start; `$D63D`-`$D63E` rewritten on every batch line (unnamed) | | `[M cells3]` |
| `$D62F`-`$D63B` | **the running batch file's FCB**: drive byte 00 + `TEST    BAT` + 00 written there with `$D619` = FFh, then `REM`: a line of TEST.BAT runs (at the position `$D63D`-`$D63E` held). It is not the reload's file name. Another drive byte not tried `[A]` | | `[M cells3]` |
| `$DBFE`-`$DBFF` | the only bytes above the TPA COMMAND.COM's own code writes (in every traced phase: start, date, programs, DIR, reload, batch): one word below the `$DC00` it is entered with -- COMMAND.COM needs no more of MSXDOS.SYS's memory for its stack | | `[M cells3, commandcom]` |

Disk-ROM work-area cells COMMAND.COM uses `[M commandcom, cells3]`:

| cell | meaning | |
| --- | --- | --- |
| `$F23B` | printer echo (Ctrl-P): 01 written, output waits for a printer; read and written every command | `[M]` |
| `$F30E` | the date format: 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY (DIR, DATE; [DATE.md](../command/DATE.md)) | `[M]` |
| `$F338` | **the clock flag**: non-zero, COMMAND.COM skips the cold-start date prompt. The NMS 8250 (clock) with 00h written at COMMAND.COM's start asks the date and shows DOS's own date (`Sun  1-01-1984`), not the clock's; 01h there, or 00h on the CF-3300 (no clock), changes nothing | `[M [cells4_20261203.out](../../scratchpad/cells4_20261203.out)]` |

Published cells it reads: `$0007`, `$005C`-`$005D`, `$0081`; `$F3B0` LINLEN (in the CF-3300's start phase, not the HBD-F1's), `$F3DD` CSRX `[M]` `[P MSX2 TH appendix 4]`.
DIR's layout follows the screen width ([DIR.md](../command/DIR.md)), likely read from LINLEN `[A]`. It writes `$005C`-`$007C` and
`$0080`-`$0081` for every command line, internal commands included `[M]` `[P 2.4]`.

### Cold start

| item | | |
| --- | --- | --- |
| MSXDOS.SYS prints the banner ("MSX-DOS version 1.03", "Copyright 1984 by Microsoft") before COMMAND.COM starts | 53 calls of the ROM's DIRIO (the two lines and their CR LF are 51 characters: the other two not known) | `[M [msxstart_CF_20261203.out](../../scratchpad/msxstart_CF_20261203.out)]` |
| COMMAND.COM prints "COMMAND version 1.08" | | `[M]` |
| AUTOEXEC.BAT on the disk: run as a batch file, in place of the date prompt | first boot only (no AUTOEXEC.BAT run is linked here: [batch.md](../command/batch.md)) | `[P 1.3]` |
| no AUTOEXEC.BAT: the date prompt unless `$F338` is non-zero (the NMS 8250, which has a clock) | | `[M]` |
| COMMAND.COM missing at power-on; which drive the first load reads | not measured | `[A]` |

### Mixing the two

- **Microsoft's COMMAND.COM on our MSXDOS.SYS** needs `$0005`; the cells `$D613`-`$D658` and `$DBFE`-`$DBFF` left to
  it (their meanings as far as measured above); the warm path (check, enter the registered start, or reload and enter `$0100` with BC = HL = the
  length); and the disk ROM's `$F23B`, `$F30E`, `$F338` as the ROM keeps them `[M]`.
- **Our COMMAND.COM on Microsoft's MSXDOS.SYS** registers its own resident area at `$D613`-`$D618` (any start and
  length as far as measured -- one block, `$B000`, 7 words; a block reaching `$D606` or wrapping is not tried), keeps `$D619` and the batch block, and expects the reload at
  `$0100` `[M regshell]`.

## Open

- The batch block's layout beyond the FCB; `$D61A` = 00h during a batch file (that run's keys were mistimed) `[A]`.
- Who sets `$F338` (the disk ROM at its start, from the clock's presence?) and `$D61A` = 00h at power-on (MSXDOS.SYS,
  so our MSXDOS.SYS must clear it) `[A]`; whether AUTOEXEC.BAT also follows `$D61A` `[A]`.
- BC = HL on a reload of a file whose size is not a multiple of 128 `[A]`.
- The warm path from Ctrl-C, Ctrl-STOP, Abort and function 00h with a failing check `[A]`.
- A reload in the middle of a batch file; leaving the "Insert disk with batch file" loop `[A]`.
- `$D61A` = 00h on a machine with a clock; `$D619` values other than FFh `[A]`.
- Whether the cells move with `($0006)` (a configuration with a lower `$0006`) `[A]`.
- Who prints the one-drive "Insert diskette for drive B:" prompt on a reload (the disk ROM's swap prompt, presumably) `[A]`.
- `$F23B`: what COMMAND.COM writes there every command `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md), [batch.md](../command/batch.md),
[README.md](README.md).
