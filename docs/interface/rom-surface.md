<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The ROM surface — what MSXDOS.SYS uses in the disk ROM (contract B)

> **Sources:** Two routes, both measured on the National CF-3300, the Philips VG-8020 + HBD-F1 and
> the Philips NMS 8250 (and, for `$F37D`, the VG-8020 + NMS 1200 and zerobas's disk ROM). The published route:
> [phase0-f37d.md](../phase0-f37d.md) (probe [f37dx.asm](../../probes/dos/f37dx.asm)). The de-facto route: Microsoft's
> MSXDOS.SYS's calls into the ROMs, recorded as calls on an external interface by ruling 2026-12-03
> ([msxstart_20261203.out](../../evidence/msxstart_20261203.out),
> [bdosmap_CF_20261203.out](../../evidence/bdosmap_CF_20261203.out), [bdosmap_HBM2_20261203.out](../../evidence/bdosmap_HBM2_20261203.out);
> probes [msxstart_probe.py](../../probes/dos/msxstart_probe.py), [bdosmap.asm](../../probes/dos/bdosmap.asm) +
> [bdosmap_probe.py](../../probes/dos/bdosmap_probe.py)). Nothing inside Microsoft's code was recorded: only where control
> crossed from its RAM into a ROM, with the registers.

## Summary

MSXDOS.SYS does no disk or console work of its own: every BDOS function ends up in the disk ROM. There are two ways in.

- **Published: `$F37D`**, the disk ROM's BDOS entry for Disk BASIC (C = the function). It works from a DOS memory
  layout given four page-0 services, with one gap (absolute sectors into a page-0 buffer on the NMS 1200, an openMSX extension bug, rule 6; the NMS 8250's
  was our stale SLTTBL, rule 18) that a page-3 bounce buffer closes -- after a Disk BASIC boot. After a DOS boot with page 1 set to RAM the CF-3300 hung on every
  absolute-sector call under our stand-in: **the stand-in's slot routines did not keep SLTTBL in step** with the
  secondary-slot registers they wrote; keeping it, the CF-3300 answers them all ([phase0-f37d.md](../phase0-f37d.md)
  rule 18, resolved 2026-12-15).
- **De-facto: a fixed entry address per function.** Microsoft's MSXDOS.SYS puts the disk ROM in page 1 through the
  ROM's RAM routine `$F368`, enters the function's code by RET at its own address, and puts RAM back through `$F36B`.
  **The addresses are the same on three vendors' disk ROMs** (National, Sony's HBD-F1, Philips), so they are an
  interface in practice, not one ROM's internals.

Our MSXDOS.SYS takes route 2 (contract B, decided; [build-design.md](../build-design.md) 3.3); route 1 is what programs that call `$F37D` themselves rely on. The functions whose entry was never measured go through `$F37D` (route 1) in ours: BUFIN (0Ah), FDEL (13h, its FCB copied in and back as for the other FCB functions), 1Ch-20h, 25h and 29h (the zero rows of `ftab` in [resident.asm](../../src/msxdos/resident.asm)).

## Specification

### Route 1: `$F37D` from a DOS environment

| requirement | why | |
| --- | --- | --- |
| page-0 CALLF (`$0030`) | `$F37D` reaches it first, for every function, on all five ROMs | `[M phase0-f37d rule 1]` |
| page-0 CALSLT (`$001C`) | used next (21 of 43 functions on the CF-3300) | `[M rule 2]` |
| what the page-0 CALSLT / CALLF keep | Microsoft's MSXDOS.SYS's return IX = the address called and IY changed (CALLF: IY high = the slot, IY low = the flags), and change the alternate registers; RDSLT changes BC and DE. A ROM that works under Microsoft's relies on none of these. **The restarts fall into the slot entries, and some programs use that:** a call of `$0008` / `$0010` / `$0020` (RST 08h / 10h / 20h) answers exactly as RDSLT / WRSLT / ENASLT; `$0018` and `$0028` do not come back. **What Microsoft's slot entries give back follows one rule** (the same on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250; 15 RDSLT, 10 WRSLT and 14 ENASLT cases, [m4_slt_20261217.out](../../evidence/m4_slt_20261217.out), [m4_slt.asm](../../probes/dos/runs/m4_slt.asm)). With m the page's two bits in A8h, P the slot's primary in every field (p × 55h) and `old` A8h before the call: RDSLT / WRSLT give D = `old`, B = P and m, C = not m (an expanded slot: B = `old`, C = the primary in bits 7-6), F as the OR that makes the page's value (`old` and not m) or (P and m), A = the byte (RDSLT) or `old` (WRSLT), E = the byte (RDSLT) or kept; ENASLT gives A = A8h afterwards with F of that OR, B = P and m, C = not m, D = P, E = m. HL is kept and interrupts stay off. Not following it: an expanded slot of primary 3 read in page 0. Ours keep BC and DE and give other flags (WRSLT: A = the slot). A corpus program calls RST 08h and goes on differently ([m4_rst_20261217.out](../../evidence/m4_rst_20261217.out), [m4_trace_20261217.out](../../evidence/m4_trace_20261217.out)). **Not matched, by decision (Joost, 2026-12-17):** the published interface lets these entries change AF, BC and DE (ENASLT: all registers), so a program may not rely on what they leave; the one corpus program tied to it calls `$0008` (BASIC's RST 08h) under MSX-DOS, where it is no entry, and matching would cost about 95 bytes of resident code that has none to spare (D-P0CORPUS) | `[M [m1_altregs_20261215.out](../../evidence/m1_altregs_20261215.out)]` (registers at the crossing, a program of ours calling) |
| page-0 ENASLT (`$0024`) | absolute sectors; the ROM switches page 2 with it (to 3-1 on the CF-3300), so the caller's code must not be in page 2 | `[M rules 2, 3]` |
| `$0038` passes interrupts to the BIOS | without it the console functions wait for ever; the ROM enables interrupts during disk work | `[M rule 4]` |
| absolute sectors (2Fh / 30h) through a page-3 buffer | after a Disk BASIC boot: with the buffer in page 0 they hung on the NMS 1200 until openMSX's extension was corrected ([nms1200_fix_20261215.out](../../evidence/nms1200_fix_20261215.out)), and on the NMS 8250, only WRABS, until our slot routines kept SLTTBL ([slt_f37d_20261215.out](../../evidence/slt_f37d_20261215.out)); in page 3 they work on all five. After a DOS boot with page 1 RAM under our stand-in, a page-0 buffer (`$2000`) works on the NMS 8250 and the HBD-F1, and the CF-3300 hangs with either buffer (rule 18) | `[M rules 6, 11, 15, 18; [absbridge_p3b_20261214.out](../../evidence/absbridge_p3b_20261214.out)]` |
| function 00h never passed on | from this environment it starts Disk BASIC's warm start | `[M rule 8]` |
| interrupts normalised after the call | they come back off (CF-3300, HBD-F1), on (NMS 1200, NMS 8250), or either (zerobas); on the NMS 8250 / 8255 the calls of startcall steps 21-31 through `$F37D` came back off, and FOPEN entered directly at `$4462` (step 3) came back on on all three -- so it depends on the function or on the route, not separated `[A]` | `[M rule 9, startcall]` |

With those every function answered with the same A as from BASIC, SETDTA's A and the rows that hung excepted -- measured
after a Disk BASIC boot (E3), not after a DOS boot `[M rule 5]`. After a DOS boot the CF-3300's absolute sectors need
page-0 slot routines that keep SLTTBL (`$FCC5` + the slot) in step with every secondary-slot register they write
(rule 18): with that, from a program under our MSXDOS.SYS, RDABS and WRABS of a sector through `$0005` and through
`$F37D`, with the buffer in page 0, 2 or 3, all return A = 00h on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250,
as under Microsoft's `[M [absk_20261215.out](../../evidence/absk_20261215.out), [absbridge_slt_20261215.out](../../evidence/absbridge_slt_20261215.out)]`.

**`$F37D` inside MSX-DOS.** From a .COM under Microsoft's MSX-DOS, VERSION, CURDRV, GDATE, GTIME, ALLOC and CONST
through `$F37D` return the same A, BC, HL (and DE where published) as through `$0005`; only VERSION's DE differs (0000h
/ 0300h, not a published result; the probe set only E, so possibly its own D); CONOUT and STROUT print. The FCB functions fcbcopy measured (12 functions in 13 rows) give the same FCB through both
([program-environment.md](program-environment.md)). The same on the three machines `[M [cmd_progenv1_20261203.out](../../evidence/cmd_progenv1_20261203.out), [fcbcopy_20261203.out](../../evidence/fcbcopy_20261203.out)]`.

### Route 2: the de-facto entries

**The call.** For every function Microsoft's MSXDOS.SYS calls `$F368` (page 1 → the disk ROM), enters the ROM by RET
at the function's entry, and at the end calls `$F36B` (page 1 → RAM) `[M bdosmap]`.

**The ROM never calls into MSXDOS.SYS's code.** With bdosmap's class split at `$4030`'s answer (below it, from
`($0006)` up, MSXDOS.SYS; above it the disk ROM's own RAM code), every move from a ROM or the ROMs' RAM code into
MSXDOS.SYS's code over the 42 rows (41 rows of 34 distinct functions -- SETDTA appears in several, FCLOSE twice -- and row 255) is a return (SP two higher): 131 on each of the
three machines, no call, no jump (class and stack direction only, no address) `[M [bdosmap_split_20261214.out](../../evidence/bdosmap_split_20261214.out)]`. So our MSXDOS.SYS
owes the ROM no callback. **The one exception is Ctrl-C**: at a program's console input (CONIN with 03h in the keyboard
buffer) the ROM reads the word at **`$F325`-`$F326`**, switches page 1 back to RAM through its RAM routines and page-0
ENASLT, and **jumps** (no return address) into MSXDOS.SYS's code. **`$F325` holds a pointer to a word that holds the
handler's address**: a program that put its own routine's address straight into `$F325` was never entered (the
CF-3300 hung, the HBD-F1's CONIN returned FAh, the NMS 8250 went back to `A>`); one that put there the address of a
word holding its routine's address was entered on all three, by a jump, with SP = `$DBF8`, port A8h = FFh (RAM in
every page) and interrupts off `[M [blockers_20261214.out](../../evidence/blockers_20261214.out)]`. (The second read happens in the disk ROM's RAM code, which the
`$D000`-up ROM-read watch did not cover.) **MSXDOS.SYS writes `$F323`-`$F326` at its start**; nothing else writes
them from power-on on `[M [kcells_20261214.out](../../evidence/kcells_20261214.out)]`. MSXDOS.SYS's code then calls,
**directly** (not by RET), `$535D` (DE = `$D612`, HL = `$D76D`; not in the entry table), STROUT `$F1C9` (DE = `$D951`;
30 characters through `$53A8`) and CONIN `$5445`, where the run ends waiting for a key (timeout); the program did not
get control back within it. The same on the three machines `[M [ctlc_path_20261214.out](../../evidence/ctlc_path_20261214.out)]`. With A = 03h `$535D` prints "^C" where the cursor is: Microsoft's handler calls it so ([conmap_20261215.out](../../evidence/conmap_20261215.out):
A = 03h at the call), and ours calls it the same way (`$F368`, a direct call, `$F36B`) and prints what Microsoft's
prints (session_ctrl; [build-design.md](../build-design.md)). Other values of A are not measured `[A]`. (`$F323` / `$F325` are DISKVE and BREAKV in the usual MSX naming, as zerobas's RAM map names `$F323`; the published
source is not pinned in either project `[A]`.)

**A disk error: the handler at `$F323`.** `$F323`-`$F324` (DISKVE) is a pointer of the same form: it holds the
address of a word that holds the handler's address -- a program putting its routine's address straight there got no
prompt and its program ended; through a word of its own, its routine was entered. MSXDOS.SYS sets it at its start
(above); the word and the handler both lie in MSXDOS.SYS's memory, from `($0006)` up (classes, not values). On a
disk error the disk ROM **calls** the handler (a RET from it comes back) with every page RAM, interrupts off, SP in the
system stack below `$DC00` at a depth that depends on the function (`$DBF2` from RDABS, `$DBEA` from SFIRST, `$DBE8`
from RDSEQ), and **A = the drive (00h for A:), B = 01h (the media byte for a refused media byte, below), C = the
error code with bit 0 set for a write** -- 02h
"Not ready" on a read (disk ejected, and on the CF-3300 / NMS 8250 also a read of sector 1440, past the end of a
720 KB disk; the HBD-F1 says "Disk error" there), 01h "Write protect" on a write; F as left (00h here, 08h with C = 08h on the HBD-F1: not contract); DE = the word + 1 and HL =
the handler (left by the ROM following the pointer, not information) `[M [diskve_20261214.out](../../evidence/diskve_20261214.out)]`. **The handler prints the message
and the question, not the ROM**: with a handler of ours that returns at once, no "Not ready error" and no "Abort,
Retry, Ignore?" appear. **What the handler returns in C decides**: 0 ignore (the program's RDABS gets A = FFh), 1
retry (the ROM repeats the access, and calls the handler again if it fails again), 2 abort (the program ends, back at
`A>`); C left as entered (02h, the same as 2) ended it too; other values were not returned `[A]` `[M [abort_20261214.out](../../evidence/abort_20261214.out)]` (that output
predates the print fix below: its register lines are garbled, its outcomes are not). The same on the three machines. This agrees with zerobas's D-DISKVE (2026-11-17, its docs/TODO-done.md; the cell in its docs/ram-map.md),
which measured the register encoding first and found Abort to be a warm boot, not a jump through `$F325`; it names
the handler COMMAND.COM's, where our class reading puts it in MSXDOS.SYS's memory. (Corrected 2026-12-14: an earlier
reading of this page, C = 31h, SP = `$DB42`, was a print bug in our probe that garbled every low byte.)

**The handler's message table.** An emulated disk gives only codes 01h and 02h, so a program of ours called the
handler itself, the way the ROM does (through the pointer, A = the drive, B = 1, C = the code, interrupts off), with
every C from 00h to 20h, FEh and FFh, and drive B. Its address was never printed and its bytes never read. It
prints, for drive *d* (A = 0 gives A, 1 gives B), "reading" for an even C and "writing" for an odd one:

| C | printed | asks? | returns |
|---|---|---|---|
| 00h / 01h | `Write protect error reading` / `writing drive d` | yes | the key's C |
| 02h / 03h | `Not ready error reading` / `writing drive d` | yes | the key's C |
| 04h-09h, 0Bh-20h | `Disk error reading` / `writing drive d` | yes | the key's C |
| 0Ah | `Unsupported media type error reading drive d` | **no** | C = 2 (abort) at once |
| FEh, FFh | `Bad FAT, drive d` | **no** | C = 2 (abort) at once |

The handler starts a new line first (our program's text before the call had none) and ends with a new line, after
the echoed key or after a line that does not ask. Each asking line is followed by `Abort, Retry, Ignore? ` on a new
line; the key is echoed and the handler returns
C = 2 for A, 1 for R, 0 for I (A holds the key itself, or for the two lines that do not ask a leftover; not
contract). So the published DSKIO codes 04h (CRC), 06h (seek), 08h (record not found) and the rest all print "Disk
error" here; only write protect, not ready, 0Ah and the Bad FAT codes have their own lines. The same, character for
character, on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 `[M [dvecall_20261214.out](../../evidence/dvecall_20261214.out)]`. Any other key at the question is echoed
and the question is asked again on a new line (W, seen in [diskve_20261214.out](../../evidence/diskve_20261214.out)
and [abort_20261214.out](../../evidence/abort_20261214.out)); a key typed while the ROM was still retrying, before
the question, is not taken as the answer ([dmkerr_20261214.out](../../evidence/dmkerr_20261214.out)'s first run:
the question came again). Every call passed B = 1, so whether the line depends on B is not measured; nor the codes
between 21h and FDh, or drive values above 1 `[A]`. Lower-case a / r / i are taken as A / R / I on all four ([review_measure_20261219.out](../../evidence/review_measure_20261219.out)).

**Where 0Ah comes from: a media byte the disk ROM refuses.** Empty 720 KB disks of ours, swapped in while a program
waits, then a directory search (warm.asm G 3, the handler recorded and handed on), with one byte changed each:

| first FAT byte (BPB says F9h) | CF-3300 | VG-8020 + HBD-F1 | NMS 8250 |
|---|---|---|---|
| F9h (control), F8h, FBh | no error | no error | no error |
| 00h, F0h | C = **0Ch**, B = the byte: "Disk error reading", asks; asks again after Ignore | C = **0Ah**, B = the byte: "Unsupported media type", no question | as the HBD-F1 |
| FCh | no error | C = 0Ah, B = FCh | C = 0Ah, B = FCh |
| FAT bytes 1-2 not FFh FFh; the BPB's media byte 00h | no error | no error | no error |

A = 00h (the drive) in every call. So the code is the disk ROM's (the published DSKIO 0Ch, "other error", on the
CF-3300), **B carries the media byte** in these calls instead of 1, and the same bad disk prints a different line
on different machines. Only the first FAT byte counts: MSX-DOS 1 takes the media from the FAT, not from the BPB `[M
[badmedia_20261214.out](../../evidence/badmedia_20261214.out), [badmedia_A_20261214.out](../../evidence/badmedia_A_20261214.out)]`. (A swap within a second of the last access goes unnoticed on the CF-3300 and the NMS 8250, which then
keep the old disk's FAT: the disk ROM's change check is timed. The runs wait 3 s after each swap.)

**A broken cluster chain calls no handler.** A 4096-byte file of ours (four 1 KB clusters) read with RDSEQ: every
broken chain just ends the file early, with A = 01h and no handler call, on all three machines alike -- records read:
intact chain 20h; chain ending after two clusters 10h; into a free entry 11h; into cluster 1 18h; past the last
cluster, or into the bad-cluster mark FF7h, 19h; starting at cluster 0, 00h; starting past the last cluster, 09h `[M
[badfat_20261214.out](../../evidence/badfat_20261214.out)]`. The odd counts (a record or a cluster read after a broken link) are the reference's behaviour; what it
reads there is not measured `[A]`.

**FEh / FFh ("Bad FAT") were not produced** by any of these disks; which failure gives them is open `[A]`.

**Real-drive errors, through DMK images.** A `.dsk` image cannot fail a sector, but a DMK image holds the raw MFM
tracks (sector headers, data, CRCs), and openMSX's WD2793 -- the controller all three machines have -- checks them
as the chip does. [dmk.py](../../probes/dos/dmk.py) writes such an image of ours with one fault; the same 4096-byte
file read with RDSEQ, the fault in its second 1 KB cluster (cluster 3, logical sector 16) or, for the wrong track, its third
(cluster 4, on track 1):

| fault | CF-3300 | VG-8020 + HBD-F1 | NMS 8250 |
|---|---|---|---|
| none (control) | all 20h records, no error | same | same |
| a bad data CRC | C = **04h**: "Disk error reading", asks | same | same |
| no sector header (record not found) | C = **02h**: "**Not ready** error reading", asks | C = **08h**: "Disk error reading", asks | as the CF-3300 |
| a bad header CRC | as "no header" | as "no header" | as "no header" |
| every header on the track says track 5 | as "no header" | as "no header" | as "no header" |

A = 00h, B = 01h in every call. After Ignore on the CRC error the read goes on to the end (20h records: the sector's
bytes as they came). A sector that cannot be found reads as "Not ready" on two of the three machines: the code is
the disk ROM's (above), and no case gave 06h (seek: the ROMs do not verify the track on a seek, or report it as
these). `[M [dmkerr_20261214.out](../../evidence/dmkerr_20261214.out)]`. A write to a faulty sector is possible the same way, not yet run `[A]`; write fault has no WD2793 signal, and it
and a drive that stops mid-transfer would need changes to openMSX `[A: real hardware]`.

**Page 0 and the disk ROM's RAM code.** Microsoft's page-0 code calls into the disk ROM's RAM code at fixed offsets
from `$4030`'s answer -- `+$A0` (with every interrupt, before the BIOS's `$0038`), `+$146` (before the ROM's inter-slot
calls such as `$4013` / `$4010`), `+$18D` (with the page-1 switches), and is returned to at `+$189` / `+$1FE` -- **the
same offsets on the three vendors' ROMs**. `$F368` / `$F36B` jump (not call) into that RAM code. The RAM code calls
page 0's CALSLT (`$001C`), ENASLT (`$0024`) and `$0038`, and **two page-0 addresses that are not published entries,
`$003B` and `$004B`** (named under the ruling of 2026-12-14); the ROM itself calls `$001C` and `$0038` (by interrupt
and by CALL); nothing from the RAM code goes into a ROM except through page 0 `[M [bdosmap_split_20261214.out](../../evidence/bdosmap_split_20261214.out)]`.

**`$003B` and `$004B`, by their effect** (registers and slots at the call and the return):

- **`$003B`** sets the secondary-slot register of the disk ROM's primary slot: A = the A8h value with page 3 on that
  slot, E = the mask of the bits to change, D = their new value; the register becomes (before AND NOT E) OR D; it
  returns L = the register before and A = the A8h value restored, BC, DE, H kept. The CF-3300: A = FFh (page 3 on
  slot 3), D = 04h, E = 0Ch puts page 1 on 3-1 (L = 00h), D = 00h puts it back; the NMS 8250: A = FFh, D = 0Ch / 08h, L = AAh /
  AEh; the HBD-F1: A = 7Fh (77h on the CALSLT path, page 1 on slot 1 too), page 3 on slot 1 (its disk cartridge), D = 00h, E = 0Ch, L = F0h. On the CF-3300 and the NMS
  8250 RAM and the disk ROM share slot 3, so only the HBD-F1 shows it is the disk ROM's slot, not slot 3.
- **`$004B`**: A = FFh (77h on the HBD-F1), HL = the disk ROM's primary slot's SLTTBL entry (`$FCC8`; `$FCC6` on the
  HBD-F1), DE = `$F304` / `$F3AE` / `$F3F0`; returns to `+$189` with BC, DE, HL kept, A kept (FFh) on the CF-3300 and
  the NMS 8250, F7h on the HBD-F1. Its effect on memory was not recorded `[A]`.

Both are reached only from Microsoft's page-0 routines' continuations in the RAM code: `$003B` from its ENASLT (`+$18D`)
and its CALSLT (`+$146`, IX = `$4013` / `$4010`: 54 of the 164 calls on the CF-3300 and the NMS 8250, 54 of 109 on the HBD-F1), `$004B` from its CALSLT. So the counts differ
from ENASLT's (ALLOC 3 `$003B` / 2 ENASLT, FREN 15 / 2 on the CF-3300; on the HBD-F1 one `$003B` per two ENASLTs)
`[M [bdosmap_split_20261214.out](../../evidence/bdosmap_split_20261214.out)]`. **Under our own page 0 neither is reached**: the stand-in with traps at `$003B` and `$004B` ran
the absolute sectors on the NMS 8250 and the HBD-F1 with no trap, and the CF-3300's hang reached neither `[M [absbridge_p0x_20261214.out](../../evidence/absbridge_p0x_20261214.out)]`.
Our MSXDOS.SYS owes nothing at `$003B` or `$004B`.

| fn | name | entry | fn | name | entry | fn | name | entry |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 02 | CONOUT | `$53A7` | 12 | SNEXT | `$5006` | 22 | WRRND | `$4793` |
| 06 | DIRIO | `$5454` | 14 | RDSEQ | `$4775` | 21 | RDRND | `$4788` |
| 0B | CONST | `$543C` | 15 | WRSEQ | `$477D` | 23 | FSIZE | `$501E` |
| 0C | VERSION | `$41EF` | 16 | FMAKE | `$461D` | 24 | SETRND | `$50C8` |
| 0D | DSKRST | `$509F` | 17 | FREN | `$4392` | 26 | WRBLK | `$47BE` |
| 0E | SELDSK | `$50D5` | 18 | LOGIN | `$504E` | 27 | RDBLK | `$47B2` |
| 0F | FOPEN | `$4462` | 19 | CURDRV | `$50C4` | 28 | WRZER | `$47D1` |
| 10 | FCLOSE | `$456F` | 1A | SETDTA | `$5058` | 2A | GDATE | `$553C` |
| 11 | SFIRST | `$4FB8` | 1B | ALLOC | `$505D` | 2B | SDATE | `$5552` |
| 2C | GTIME | `$55DB` | 2D | STIME | `$55E6` | 2E | VERIFY | `$55FF` |
| 2F | RDABS | `$46BA` | 30 | WRABS | `$4720` | 09 | STROUT | `$F1C9` (see below) |
| 01 | CONIN | `$5445` (from the Ctrl-C run) | 03 | AUXIN | `$546E` | 04 | AUXOUT | `$5474` |
| 05 | LSTOUT | `$5465` | 07 | raw input | `$5462` | 08 | input, no echo | `$544E` |
| 0A | BUFIN | `$50E0` (BC = 0, DE = `$DA40`: see below) | | | | | | |
| 13 | FDEL | not seen | | | | | | |

The entry addresses are identical on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250; registers were recorded on
the CF-3300 only `[M bdosmap_CF, bdosmap_HBM2]`. CONIN's (01h) entry is from the Ctrl-C run (BC = `$4501`, by RET, on
the three machines) `[M [ctlc_path_20261214.out](../../evidence/ctlc_path_20261214.out)]`. 03h-05h, 07h, 08h and 0Ah are
from conmap.asm, which types its input ahead (B = the entry's low byte, by RET, as for the other console functions;
the same on the three machines) `[M [conmap_20261215.out](../../evidence/conmap_20261215.out)]`. **BUFIN (0Ah)
is reached with BC = 0 and DE = `$DA40`**, MSXDOS.SYS's own area, as the FCB functions' copy: the caller's buffer is
presumably copied in and out (not separated); ours still sends 0Ah through `$F37D` with the caller's DE, which every
recorded script accepts, a CTRL+STOP at COMMAND.COM's prompt included (cmd_more: "A>^C" and a new prompt under both,
[m1_more_20261215.out](../../evidence/m1_more_20261215.out)); a caller's buffer in page 1 is the open case `[A]`. **Not measured:** 00h,
1Ch-20h, 25h, 29h -- bdosmap does not run them `[A]`. Function FFh (not defined): `$F368`, then a direct call (not by
RET) to `$50A9` with HL = `$D606`, then `$F36B`; at the call C = 0Dh and IX = `$F1AA`, not the caller's; the caller gets
A = B = 00h, F = 44h, DE and HL kept ([program-environment.md](program-environment.md), a function past the table) `[M bdosmap_CF row 255]`.

**Registers at the entry** (CF-3300) `[M bdosmap_CF]`:

- For the console and system functions C = the function and B = the entry's low byte (not at the start's DIRIO,
  C = 80h, below). **For the FCB functions BC = `$0000`** and A holds a byte that differs per function (10h SFIRST,
  21h / 22h / 25h / 26h for others). **FOPEN (`$4462`) and SFIRST (`$4FB8`) do not read it**: entered the same way
  from a program of ours with A = 00h, 0Fh / 11h, FFh they give the same A and the same first FCB bytes on the three
  machines (the probe prints A and two bytes, not the whole FCB) `[M [fcba_20261214.out](../../evidence/fcba_20261214.out)]`;
  the other FCB functions, and whether the ROM reads BC, are not tested `[A]`.
- DE and HL as the caller passed them (SETDTA's DE, RDABS's DE and HL, CONOUT's E).
- **For the FCB functions DE = `$DA40`**: the ROM gets a copy of the caller's FCB in MSXDOS.SYS's memory, not the
  caller's address. `$DA40` is Microsoft's choice: ours hands the ROM its copy at `$DC5B` (FCBBUF) and passes every
  recorded script, so any FCB-sized area in MSXDOS.SYS's memory serves.
- **`$F306`, the ROM's flag cell: set before every entry.** MSXDOS.SYS's own code writes `$F304`, `$F305` and
  `$F306` once per call, each function the console's included (89 times in a row of one RDSEQ and 88 CONOUTs; the
  address and the writer's class only, no value), and the ROM's RDSEQ reads `$F306`; at RDSEQ's entry Microsoft's SP is `$DBFE`, one word on its stack (ours at the time of this run: `$DBFC`; the entry SP is not contract -- it follows each MSXDOS.SYS's own pushes) `[M [m1_rdseq_xing_20261215.out](../../evidence/m1_rdseq_xing_20261215.out): bdosmap_probe.py --com rdseq.asm, NMS 8250]`.
  **Left 00h, RDSEQ ends after one record**: our MSXDOS.SYS without the write read record 0 and then returned
  A = 01h (end of file) with the current record left at 1, on a 3-record file of ours, where Microsoft's read all three; 01h
  written there before each entry fixes it, 00h written there does not; through `$F37D` the read works either way
  (`$F37D` sets the cell itself) `[M [m1_rdseq_20261215.out](../../evidence/m1_rdseq_20261215.out)]`. The same
  run excluded as causes A (22h as Microsoft's), HL, the FCB copy's length (33 bytes then; both copy 37 now:
  [program-environment.md](program-environment.md)) and the entry SP (tried at `$DBFE`, as Microsoft's).
  The value 01h is zerobas's black-box finding (its `disk/kernel.asm`); what `$F304`-`$F305` hold, and whether the ROM reads
  them, is not measured: no ROM read of either was recorded in the RDSEQ rows `[A]`.
- **HL on the way back: B, A while `$F306` is still set.** A handler that clears the cell returns its own HL (GDATE:
  the year, ALLOC: the free clusters); one that leaves it set gives the caller HL = B, A (VERSION `$0022`, CURDRV
  `$C400` with B = C4h, CONST `$3C00`), the same through `$0005` as through `$F37D`, on the NMS 8250
  `[M [m1_regs_20261215.out](../../evidence/m1_regs_20261215.out)]`; our MSXDOS.SYS returned the ROM's HL raw
  (VERSION `$02F1`) before this rule.
- IX is the caller's (not at row 255, above). `$F368` keeps every register (its call and the RET into the function
  carry the same values in every row) `[M [bdosmap_split_20261214.out](../../evidence/bdosmap_split_20261214.out)]`. IY was never set by bdosmap: each call arrives with what the last one left (VERSION, the first, with `$DA40`), so whether IY passes through is not measured `[A]`.

**STROUT** (09h) is `$F1C9`, a disk-ROM RAM routine (B = `$C9`, DE = the string), which prints each character through
the ROM's `$53A8`: entered by RET in bdosmap's row on the CF-3300 (on the HBD-F1 and the NMS 8250 that row recorded
only the `$53A8` crossings), and called directly by MSXDOS.SYS's Ctrl-C path on all three `[M bdosmap_CF; [ctlc_path_20261214.out](../../evidence/ctlc_path_20261214.out)]`.
**The returns into the ROM from RAM below `$F100`** ("kernel-by-RET" in the 2026-12-03 bdosmap: `$5087` in ALLOC,
`$4348` in FMAKE, `$4F65` in WRSEQ, `$F1DC` / `$F1E1` in RDSEQ and others) come from the disk ROM's own RAM code: with
the class split at `$4030`'s answer they start above it, and nothing moves into MSXDOS.SYS's code except by return
(above) `[M [bdosmap_split_20261214.out](../../evidence/bdosmap_split_20261214.out)]`. **FDEL**'s entry was not seen: MSXDOS.SYS calls `$F368` with BC = 0 and the
work starts in a disk-ROM RAM routine without a recorded crossing `[A]`.

### Route 2: the calls at MSXDOS.SYS's start

From its entry at `$0100` to COMMAND.COM's start, in this order on the three machines `[M msxstart]`. The SP column
separates MSXDOS.SYS's own calls from the ROM's: FOPEN and RDBLK are entered at the start's stack (`$DBFE`), and the
calls deeper than that happen inside them `[M [msxstart_CF_20261203.out](../../evidence/msxstart_CF_20261203.out)]`:

| target | what it is | calls | SP | registers at the first call (CF-3300) | whose call |
| --- | --- | --- | --- | --- | --- |
| `$4030` | not published | 1 | `$8FFE` | BC = `$0980` (MSXDOS.SYS's length), HL = `$F1C9`, IX = `$F195` | MSXDOS.SYS (before it moves its stack) |
| `$5454` | DIRIO: the banner, one character each | 53 | `$8FF6` | E = the character; BC = `$0980` (C = 80h, not 06h), HL = `$DD0E` | MSXDOS.SYS (from a routine of its own) |
| `$50A9` | not published | 1 | `$DBFE` | HL = `$D606` (the kernel's base), DE = `$DC80`, IX = `$F195` | MSXDOS.SYS |
| `$4462` | FOPEN (COMMAND.COM) | 1 | `$DBFE` | BC = 0, HL = `$CE3C`, DE = `$DC5B`, IX = `$F1AA` (the NMS 8250: `$F1AC`, the HBD-F1: `$F1AB`, each machine's drive-B DPB) | MSXDOS.SYS |
| `$5604` | not published | 1 | `$DBF6` | HL = `$DC5C`, DE = `$F2B9` | **inside FOPEN** (from the disk ROM's RAM code) |
| `$4013` | DSKCHG `[P MSX2 TH, disk ROM entries]` | 1 | `$DBE0` | IX = `$4013` (an inter-slot call), HL = the drive's DPB | **inside FOPEN** |
| `$47B2` | RDBLK (loads COMMAND.COM) | 1 | `$DBFE` | DE = `$DC5B`, HL = `$D500` | MSXDOS.SYS |
| `$4010` | DSKIO `[P]` | 2 | `$DBD6` | IX = `$4010`, HL = `$0100` | **inside RDBLK** |
| `$402D` | not published | 1 (not on the HBD-F1) | `$DBC8` (`$DBCA` NMS 8250) | HL = `$0100`, DE = `$4909` (the NMS 8250: `$4009`) | **inside RDBLK** |

So the start calls our MSXDOS.SYS must make are `$4030`, `$50A9`, FOPEN and RDBLK (and the console output for its
banner), all entered by plain CALL with the disk ROM still in page 1 from the boot (no `$F368` in the start's
record); no SETDTA appears, so how RDBLK's buffer becomes `$0100` (DSKIO gets HL = `$0100`; RDBLK HL = `$D500`), and
the FCB's record size, are not measured `[A]`; `$5604`, `$4013`, `$4010` and `$402D` are the disk ROM's business inside FOPEN and RDBLK. What `$4030`
(`$8FFE`) and `$5454` (`$8FF6`, 53 times: one call per banner character) are called from beyond that is not separated
`[A]`.

The BIOS's `$0038` / `$0030` are reached by interrupts in between; they lead to each ROM's own timer routine, whose
address differs per ROM and which Microsoft's code does not call `[M]`.

### Route 2: the calls COMMAND.COM makes for BASIC and FORMAT

COMMAND.COM's own code makes no ROM call except for two commands, the same on the three machines `[M [handover_20261214.out](../../evidence/handover_20261214.out)]`:

| command | the call | registers |
| --- | --- | --- |
| BASIC | `$F368`, then a jump to **`$4022`** in the disk ROM | HL = `$D06E`, SP = `$D529`; also BC = `$C909`, DE = `$D347`, IX = `$F45E`, IY = `$DC5B` |
| FORMAT | `$F368`, then **`$4025`** in the disk ROM, which runs the whole dialogue | HL = `$0100`, SP = `$D527`; also BC = `$C200`, DE = `$D347`, IX = `$F45F`, IY = `$DC5B` |

Which of these registers the ROM reads is not measured (one value each). For BASIC, HL = `$D06E` is the same for
every line and **not read**: the ROM reads no address of COMMAND.COM's memory but its stack, and the file name is in
the tail at `$0080` (and the FCBs), which COMMAND.COM has written first `[M [m2_basic_20261216.out](../../evidence/m2_basic_20261216.out)]`. FORMAT's `$4025` is reached with SP two lower than BASIC's `$4022`: it may be a
CALL, and what happens when FORMAT ends was not traced (the run stops at "Strike a key when ready") `[A]`.

BASIC's `CALL SYSTEM` comes back through the boot sector, entered again at `$C01E` (HL = `$F323`, DE = `$F368`),
and MSXDOS.SYS's start, which calls `$4030` with the power-on registers and moves into its own code at `$D7B0` with
DE = `$DC80`; COMMAND.COM is entered at `$0100` with BC = HL = `$1980`, SP = `$DC00`; the screen shows no banner.
Whether `$50A9`, FOPEN and RDBLK are called again is not in the record (the probe does not watch them) `[M
[handover_20261214.out](../../evidence/handover_20261214.out)]` `[A]`.

**`$50A9` at every warm boot.** Microsoft's warm boot calls `$F368`, then `$50A9` directly with HL = `$D606` (its base: lower by whole pages when MSX-DOS sits lower; the
registers otherwise whatever the program or the error left: DE = `$0080` / `$0009`, BC = `$001A` / `$0101`), then
`$F36B`, before COMMAND.COM's first BDOS call -- after a program's RET and after a disk error's Abort alike (NMS 8250,
booted from a write-protected disk, three runs) `[M [m1_wp_20261215.out](../../evidence/m1_wp_20261215.out)]`.
The same three calls are what function FFh makes (above). With them in our warm boot, cmd_open_wp agrees on the four
references; without them COPY's second question (after I, then A) was missing. **The second question is raised
inside `$50A9`**: traced under ours, the disk-error handler is called again (C = 01h, a write) while the warm boot's
`$50A9` runs, so `$50A9` writes back what the ROM still holds for the disk -- the sector the Ignore left unwritten --
and a write-protected disk refuses it again `[M [m1_wp_20261215.out](../../evidence/m1_wp_20261215.out)]` `[A]` (the
ROM's buffers are not examined).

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
every call the ROM made into our page-0 services `[M [startcall_20261203.out](../../evidence/startcall_20261203.out)]`.

| entry | inputs (Microsoft's) | what it does | |
| --- | --- | --- | --- |
| `$4030` | BC = `$0980`, HL = `$F1C9` | returns, **at MSXDOS.SYS's start, HL = a fixed address per machine**: `$DD0E` CF-3300, `$DD08` VG-8020 + HBD-F1, `$DD09` NMS 8250, the same with BC = `$0100` / `$1234` and HL = `$E000`, measured in one configuration each (one boot disk, one interface); BC comes back as given and DE = 0 -- called with DE = 0, so kept and cleared are not separated, and the input A / F were not logged `[A]`; changes no RAM in pages 0, 2, 3; calls no page-0 service. **It lies at or below every RAM address the disk ROM writes** (table below), and Microsoft's code passes `$DC80` to `$50A9` as DE, presumably the end of its resident part `[A]`: the bottom of the disk ROM's RAM under DOS `[M]` `[A: that this is its meaning]` (called from a program under MSX-DOS it answers `$DD44` on the NMS 8250, so the answer depends on the state, not only the machine `[M [m4_floor_20261216.out](../../evidence/m4_floor_20261216.out)]`; a cartridge claiming RAM lowers it, see program-environment.md) | `[M]` |
| `$50A9` | HL = `$D606`, DE = `$DC80` | returns **DE = IX = drive B's DPB** (`$F1AA` / `$F1AB` / `$F1AC`: the IX that ALLOC returns for drive B; drive A's is the boot's IX, 21 bytes lower, the size of the published DPB `[P MSX2 TH ch.3]`) and HL = `$F359` on all three, A = 0, Z set, whatever HL and DE are (every machine measured has exactly two logical drives, so "drive B's" and "the last drive's" are not separated `[A]`); changes no RAM when the ROM holds no unwritten sector (at a warm boot it writes one back: below); no page-0 service. Microsoft's code passes that IX on to FOPEN next. **HL = `$F359` is the next free slot of the drive table**: read under the 2026-12-03 ruling, `$F357`-`$F358` hold drive B's DPB address (`$F1AA` / `$F1AB` / `$F1AC`) and `$F359`-`$F35A` hold `0000` (no drive C on these one-drive machines) `[M [startcall_20261203.out](../../evidence/startcall_20261203.out)]`; that drive A's address sits at `$F355` follows the pattern, not read `[A]` | `[M]` |
| `$4462` | HL = `$CE3C`, DE = an FCB, IX = `$F1AA` | FOPEN: A = 00h; the FCB gets COMMAND.COM's size (`$1980`), date, time and directory fields; 11 of the 12 bytes `$F2B8`-`$F2C3` change (the name), and on the CF-3300 `$F1BF`-`$F1C0` and `$F3F6` (the NMS 8250: `$F1C1`-`$F1C2`, `$F3F7`; the HBD-F1: no `$F1xx` cell), `$FC9E`-`$FCA2` too; it returns IX = `$F195` (drive A's DPB; given `$F1AA`), IY = `$EC55`, BC = `$FFFA`, so the caller's registers are not kept; it called DSKCHG with drive A's DPB though given drive B's IX (the drive presumably from the FCB, not separated) `[A]`; called with BC = `$000F` and IX = `$F1AA` on all three, not Microsoft's BC = 0 and per-machine IX, so whether FOPEN reads C or IX is not measured `[A]`; calls DSKCHG (`$4013`) in the disk ROM's slot through CALSLT; interrupts come back **on** | `[M]` |
| `$5604` | HL = `$DC5C`, DE = `$F2B9` | **copies 11 bytes from (HL) to (DE), upper-casing letters** (`abcdefghtxt` → `ABCDEFGHTXT`; `?` copied as is; the byte after the 11 untouched); returns HL + 11, DE + 11, BC = `$0300`; one disk-ROM work cell (`$F30C`) changed in some cases. Only a-z and `?` were tested (bytes 7Bh-FFh not), and steps 15 and 17 may test nothing (the buffers were not reset after steps 14 and 16). Called inside FOPEN, not by MSXDOS.SYS | `[M]` |
| `$402D` | HL = `$0100` | **does not jump to HL**: returns **A = the disk ROM's slot ID** (87h / 81h / 8Fh), C = 80h + the disk ROM's primary slot, HL = that primary slot's SLTTBL entry (`$FCC5` + slot `[P MSX2 TH appendix 4]`: `$FCC8` / `$FCC6` / `$FCC8`), B = DE = 0 (called with DE = 0); the same with HL = any address; no RAM, no page-0 service. All three disk ROMs sit in expanded slots, so "80h + primary" and "A AND 83h" are not separated. Called inside RDBLK, not by MSXDOS.SYS | `[M]` |
| `$F36B` | | page 1 to **page 3's RAM slot**, by calling page-0 **ENASLT** (`$0024`) with that slot (83h / 03h / 8Bh), H = page 1; **registers kept: AF, BC, DE, HL, IX, IY**, with the registers every function returns, through our page-0 ENASLT, on the CF-3300, HBD-F1, NMS 8250 and NMS 8255 (145 / 147 / 132 / 132 calls, our own code traced either side of the call: [m1_ramp1_20261215.out](../../evidence/m1_ramp1_20261215.out)). Every machine has its RAM in one slot, so "page 3's", "page 2's" and "a slot stored at boot" are not separated `[A]` | `[M]` |
| `$F368` | | page 1 to **the disk ROM**, by calling page-0 ENASLT with its slot (87h / 81h / 8Fh) | `[M]` |

**The disk ROM's RAM under DOS.** ALLOC (1Bh, published to return IX = the DPB and IY = the FAT buffer) on drives A and
B, and the RAM addresses the ROM wrote over FOPEN, ALLOC, SETDTA, SFIRST, SNEXT, RDSEQ, FMAKE, WRSEQ, FCLOSE through
`$F37D` (on a one-drive machine drive B's ALLOC asks for the disk: the ROM prints the prompt itself through CHPUT and
waits with CHGET, after KILBUF and GETDPB `$4016`) `[M [startcall_20261203.out](../../evidence/startcall_20261203.out) steps 21-31]`:

| | CF-3300 | VG-8020 + HBD-F1 | NMS 8250 |
| --- | --- | --- | --- |
| `$4030`'s HL | `$DD0E` | `$DD08` | `$DD09` |
| not written by any call measured | `$DD0E`-`$DF92` | `$DD08`-`$DF93` | `$DD09`-`$DF94` |
| drive B's FAT buffer (ALLOC B's IY; the byte below it written too) | `$DF94` | `$DF95` | `$DF96` |
| drive A's FAT buffer (ALLOC A's IY) | `$E595` | `$E596` | `$E597` |
| further work areas written | `$E78D`-`$F194` (incl. a 512-byte buffer at `$EF95`) | the same one higher, except that buffer (not written in this run) | the same, two higher |
| drive A's DPB (the boot's IX) / drive B's (`$50A9`'s IX) | `$F195` / `$F1AA` | `$F196` / `$F1AB` | `$F197` / `$F1AC` |
| cells written up to | `$F33F` | `$F33F` | `$F33F` |
| written in the BIOS work area as well | `$F3DC`, `$F3F6`-`$F3FA`, `$FBCC`, `$FBF0`-`$FBF1`, `$FC18`-`$FC1F`, `$FC9E`-`$FCA3` (over the steps; not all in every step) | | |

On the **NMS 8255** (the NMS 8250 with a second drive, a disk in each) every row is the NMS 8250's: `$4030` →
`$DD09`, `$50A9` → `$F1AC` / `$F359`, drive B's FAT buffer `$DF96`, `$F357` = `$F1AC`, `$F359` = `0000`; ALLOC on B
reads drive B's own disk with no prompt `[M [startcall_m5_20261213.out](../../evidence/startcall_m5_20261213.out)]`. So a one-drive machine already reserves everything for two logical
drives; the second drive only removes the swap prompts.

Each FAT buffer is 1,536 bytes (3 sectors) plus the byte below it, read from the distance between the two IY values;
no write filled one (drive B's writes stop at `$E593`) `[A]`. The cells just above drive B's DPB move with it
(`$F1BF`-`$F1C5` CF-3300, `$F1C6` HBD-F1, `$F1C1`-`$F1C7` NMS 8250); from `$F2B8` up the cells are the same addresses
on all three; below the DPBs the layout moves with each ROM's DPB address `[M]`.

The 645-652 bytes between `$4030`'s HL and drive B's FAT buffer, read under the 2026-12-03 ruling as statistics only:
575-624 non-zero bytes, 120-130 distinct values, no 512-byte window equal to a sector of the boot disk -- neither
power-on fill nor a sector buffer, and nothing measured writes there after boot `[M [startcall_20261203.out](../../evidence/startcall_20261203.out)]`. The pattern fits code
the disk ROM puts in RAM at its start; it was not examined further (clean-room rule). For our MSXDOS.SYS it is enough
that everything from `$4030`'s HL up belongs to the disk ROM `[A]`.

So the de-facto start calls are small: two that hand back addresses (`$4030`: the bottom of the disk ROM's RAM;
`$50A9`: drive B's DPB), FOPEN and RDBLK, and two page-1 switches that **need a working page-0 ENASLT**. None of
`$4030`, `$50A9` changes RAM in pages 0, 2, 3 when called like this at the start (a warm boot's `$50A9` can write a pending sector back: below); page 1 shows the ROM throughout, so a write there
would not be seen `[A]`. Making `$4030` and `$50A9` with Microsoft's registers before putting RAM in page 1 does
**not** remove the CF-3300's absolute-sector hang (rule 18) `[M [absbridge_v8.out](../../evidence/absbridge_v8.out)]`,
nor does a `$003B` routine of ours in the stand-in's page 0 (the NMS 8250 and the HBD-F1 work with and without it)
`[M [absbridge_p3b_20261214.out](../../evidence/absbridge_p3b_20261214.out)]`; keeping SLTTBL in step does
(variant 11) `[M [absbridge_slt_20261215.out](../../evidence/absbridge_slt_20261215.out)]`.

## Open

- `$50A9`'s HL with three or more logical drives (every machine measured has two) `[A]`.
- Whether the area below drive B's FAT buffer is the disk ROM's RAM code (not examined, by the clean-room rule) `[A]`.
- `$5604`'s work cell `$F30C`, and its A result (41h / 61h) `[A]`.
- FDEL's entry `[A]`. (The FCB copy at `$DA40` goes back whole, 37 bytes, after every FCB function: [program-environment.md](program-environment.md).)
- The CF-3300's absolute sectors under route 1 after a DOS boot with page 1 RAM ([phase0-f37d.md](../phase0-f37d.md)
  rules 12, 16-18): not the start calls, not the 445-474 page-3 data cells, not `$003B`; the rest of Microsoft's page
  0 (its transplant is refused by the capture library, page 3 only) and its code areas are untried `[A]`.
- zerobas's disk ROM (cbios-disk-rom-4) answers `$4030`, `$50A9` and FOPEN `[M [startcall_zbdos4_20261213.out](../../evidence/startcall_zbdos4_20261213.out)]`;
  its differences at `$5604` and `$402D` are inside FOPEN / RDBLK, so they are not ours; ALLOC on drive B's IX / IY
  differs; also `$F368` / `$F36B` write SLTTBL `$FCC8`, `$50A9` writes `$F242` and `$F33E`-`$F346`, FOPEN returns
  interrupts off and IX = `$DC5B`, SETDTA returns A = DFh `[M]`.
- The functions without a measured entry (00h, 1Ch-20h, 25h, 29h) `[A]`.
- IY through route 2; which registers survive `$F36B` with non-zero values; interrupts after a route-2 call `[A]`.
- The disk-error handler: which failure gives FEh / FFh ("Bad FAT"); the codes 21h-FDh; other keys
  at the question; what a broken chain's extra records read `[A]`. CRC and record-not-found errors are measured
  through DMK images (above); errors on a write are possible
  the same way but not run `[A]`; a seek error (06h) and write fault need real hardware or a changed openMSX `[A:
  real hardware]`.
- Ctrl-C: `$535D` with A other than 03h; and what happens after its CONIN (the key's effect, where
  control goes); which functions besides CONIN take the Ctrl-C path (CONOUT, STROUT, DIRIO, BUFIN, the FCB
  functions with 03h pending) `[A]`.
- The disk-error handler: where Abort transfers control (zerobas found a warm boot; which address is not measured
  here); which registers the ROM needs kept across the call (every handler tried returned at once or was
  Microsoft's); what Retry does when the error persists (any limit); which handler is in force if loading
  COMMAND.COM at the start fails `[A]`.
- Media bytes not tried: F1h-F7h, FAh, FDh-FFh -- whether the rule is "from F8h" or a list `[A]`.
- Rules the start-call table marks `[A]`: `$50A9` drive B's vs the last drive's DPB; FOPEN reading C or IX; `$5604`
  bytes 7Bh-FFh; `$402D` 80h + primary vs A AND 83h; `$F36B` page 3's slot vs a stored one; `$4030`'s A / F out
  (C2h / 80h at step 1, 01h / 00h at steps 10-11) and input (Microsoft's call: AF = `$0142`) `[A]`.
- Whether the ROM reads B for the console and system functions (tested for FOPEN and SFIRST only) `[A]`.
- Which BASIC / FORMAT registers the ROM reads; FORMAT's return; `$50A9`, FOPEN and RDBLK in the CALL SYSTEM restart
  `[A]`.
- `$004B`'s effect on memory (it is not reached under our page 0, so it matters only to understand Microsoft's) `[A]`.
- Whether `$4030`'s HL and the RAM layout depend on the configuration (a CTRL boot, a second interface) `[A]`.
- The source of the DSKIO / DSKCHG / GETDPB / CHOICE / DSKFMT names; `$4022` / `$4025` / `$4030` have no published
  source `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md) (`$0005` as a program sees it),
zerobas's BDOS pages (the functions' behaviour through `$F37D`), [README.md](README.md).
