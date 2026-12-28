<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The program environment — what a .COM program gets (contract C)

What a program finds in memory when MSX-DOS 1 starts it, and what it may rely on. For people who write `.COM` programs.

## Summary

A .COM file is loaded at `$0100` and called there, with all four pages RAM and interrupts on. It calls the DOS at
`$0005` (function in C), finds the top of its memory at `($0006)`, its first two arguments as ready-made FCBs at
`$005C` and `$006C`, and the rest of the command line at `$0080`. It ends with RET (the stack's top holds `$0000`) or
function 00h; both return to COMMAND.COM (function 00h published `[P]`; measured by warm.asm's F mode, below). Page 0 also offers the MSX slot routines, so a program can reach the BIOS.

## Sources

Published: MSX2 Technical Handbook ch.3 §1.3, §2.4, §4 `[P]`. Measured under
Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08 on the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips
NMS 8250, the same on all three except where a row says otherwise ([args_20261203.out](../../evidence/args_20261203.out) for 25 command
lines, probe [args.asm](../../probes/dos/args.asm) + [args_probe.py](../../probes/dos/args_probe.py);
[pg0_20261203.out](../../evidence/pg0_20261203.out), probe [pg0.asm](../../probes/dos/pg0.asm); the sessions
[session_ctrl_20261203.out](../../evidence/session_ctrl_20261203.out),
[session_errors_20261203.out](../../evidence/session_errors_20261203.out); the program-side keys and errors:
[cmd_progenv_20261203.out](../../evidence/cmd_progenv_20261203.out), probe [progenv.asm](../../probes/dos/progenv.asm),
which names the function each mode calls). The lab notes:
[phase0-surface.md](../phase0-surface.md) "Contract C".

## Specification

### In short: what a program may rely on

| rely on | do not rely on |
| --- | --- |
| `$0005` for every DOS call, function in C `[P]` | a fixed address for anything of MSX-DOS's own: take the top of memory from `($0006)` -- it is `$D606` after a plain boot, lower when a cartridge or a program claims RAM |
| `($0006)` as the top of its memory, `$0100` as its load and entry address `[P]` | the register values at entry other than SP's `$0000` on top: they are measured, not published |
| the FCBs at `$005C` / `$006C` and the tail at `$0080` `[P]` | the tail at `$0080` after the first disk call: `$0080` is also the default DMA, so copy the tail first |
| RET (with the stack it was given) or function 00h to end `[P]` | memory above `($0006)`, and the cells MSX-DOS keeps there |
| the MSX slot routines in page 0 (`$000C`, `$0014`, `$001C`, `$0024`, `$0030`) `[P]` | interrupts after a slot routine: RDSLT, WRSLT and ENASLT returned with them off, CALSLT and CALLF as the called routine left them (below: off after a routine of ours, on after the BIOS's CHSNS); enable them again if needed. Registers other than the published results: RDSLT / WRSLT may change AF, BC, DE, ENASLT all; zerobas-dos leaves other values in them than Microsoft's MSXDOS.SYS (not supported, [rom-surface.md](rom-surface.md), the page-0 CALSLT / CALLF row) |
| functions 00h-30h as published in the MSX2 Technical Handbook `[P]` | the answers to functions past 30h, or to the unpublished disk-ROM entries |
| its own memory, `$0100` up to `($0006)` (it may overwrite COMMAND.COM's part; COMMAND.COM loads itself again) `[P]` | code that COMMAND.COM or page 0 hold at any address other than the published entries: what lies there differs between Microsoft's files and zerobas-dos. Corpus programs that jump into COMMAND.COM's part (`$C500`, `$D3CB`, ...) or call `$0008` (BASIC's RST 08h) before any DOS call behave differently under the two -- not supported ([m4_c500_20261217.out](../../evidence/m4_c500_20261217.out); the sweep counts them apart, D-P0CORPUS) |


### Memory and entry

| item | value | |
| --- | --- | --- |
| `$0000`-`$00FF` | the system scratch area, used "for exchanging data with other programs" | `[P 1.3]` |
| `$0000` | the warm boot: a jump there returns to COMMAND.COM | `[P 4]` `[M]` |
| `$0005` | the BDOS entry, function in C | `[P 4]` |
| `($0006)` | the TPA's end; MSXDOS.SYS lies above it. `$D606` on all three machines after a plain boot. **Not fixed: MSXDOS.SYS places itself below the disk ROM's RAM.** After a corpus program (a memory manager, NMS 8250) lowered the disk ROM's RAM and went through BASIC's CALL SYSTEM, `$4030` answered `$D7D8` (under ours, the same moment) and Microsoft's start called `$50A9` with HL = `$D106`, DE = `$D780` -- `$500` lower than its `$D606` / `$DC80` -- and COMMAND.COM ran `$500` lower too (SP `$D029`, IY `$D75B`, its BUFIN buffer `$CE56`); the move is whole pages (`$D7D8` alone would allow `$4A8`). BASIC's `CLEAR` (HIMEM `$DC00`, `$D800`, `$C000`) does not move it ([m4_reloc_20261216.out](../../evidence/m4_reloc_20261216.out)). zerobas measured the disk ROMs moving the `$4030` value (`$F34B`) down by exactly N when a cartridge claims N bytes before them, so a plain boot on a machine with such a cartridge moves it too `[A]` (not measured at boot: see the rule next). **The rule, measured at power-on with a cartridge of ours claiming N = 0-473 bytes before the disk ROM, on the CF-3300 and the NMS 8250:** MSXDOS.SYS's end is the highest `$xx80` not above `$4030`'s answer, at most `$DC80`; its base and COMMAND.COM (stack, buffer) move down by the same whole pages: an answer of `$DC80` keeps `$D606`, `$DC7F`-`$DB80` gives `$D506`, `$DB7F` gives `$D406` ([m4_claim_20261216.out](../../evidence/m4_claim_20261216.out)); a claim of 143 bytes or more on the CF-3300 already moves it; on the NMS 8250, 137 keeps it and 142 moves it (138, from its floor `$DD09` less N, was not run itself). On the CF-3300 the start's `$50A9` was not caught, so its base's move is read from COMMAND.COM's stack and buffer and from `($0006)` at `A>` ([m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)). The VG-8020 + HBD-F1 was not run `[A]`. **zerobas-dos does the same**, by the same rule, down to 25 pages (Microsoft's: 27); past that, its start stops with "not enough memory" ([m4_kmax_20261216.out](../../evidence/m4_kmax_20261216.out)). Writing the disk ROM's cell `$F34B` directly does not: BASIC and CALL SYSTEM build it again ([m4_floor_20261216.out](../../evidence/m4_floor_20261216.out)). A program should take the top of its memory from `($0006)`, never assume `$D606` | `[P 1.3]` `[M]` [M [m4_mm_20261216.out](../../evidence/m4_mm_20261216.out)] |
| `$005C`, `$006C` | the first two parameters as FCBs (drive, name, extension) | `[P 2.4]` `[M]` |
| `$0080` | the command tail `[M]`; the default DMA `[P 2.4]` `[M]` (a program's SFIRST with no SETDTA writes there, also after a program that moved it: [blockers_20261214.out](../../evidence/blockers_20261214.out)) | |
| `$0100` | load and call address | `[P 2.4]` `[M]` |
| registers at entry | AF = `$0044`, BC = `$581A`, DE = `$0080`, HL = `$5800` under COMMAND.COM 1.11 (the last SETDTA's HL = B, A; 1.08: `$0000`, ours until 2026-12-20: [bregs_20261220.out](../../evidence/bregs_20261220.out)), IX = `$F195` / `$F196` / `$F197` (drive A's DPB address on each ROM, as ALLOC returns it: [rom-surface.md](rom-surface.md)), IY = `$DA40`; the same when the program runs from a batch file (all three; [args_20261203.out](../../evidence/args_20261203.out)). With MSX-DOS one or two pages down, IY at COMMAND.COM's warm entry is `$D940` / `$D840` ([m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)): it moves with `($0006)`. A program's own entry registers there: IY = `$D940` / `$D840` and SP = `$D429` / `$D329` (both with `($0006)`), IX = drive A's DPB, which moves with the disk ROM's RAM (NMS 8250 `$F0CF` / `$EFBE`, CF-3300 `$F0CD` / `$EFBC`); AF, BC, DE, HL as above; ours the same ([review_measure_20261219.out](../../evidence/review_measure_20261219.out)). One program (ARGS.COM) run from `A>`: other sizes, a run from `B>` or after `DIR B:` (drive A's DPB, or the current drive's?) not tried `[A]`. **Corpus programs take another path when AF or IY differ** (a corpus program parted from Microsoft's before any call or outside read: [m4_trace_20261217.out](../../evidence/m4_trace_20261217.out)); zerobas-dos gives the same registers since 2026-12-17 (before: AF = `$0108`, IY = `$DC5B`; [m4_entry_20261217.out](../../evidence/m4_entry_20261217.out)). I = 00 and interrupts on, under both. The alternate set is what the ROM left: the same under both for the first program after boot; after a program, Microsoft's holds fresh values again, ours what that program left there (not published, not matched; [m4_alt_20261217.out](../../evidence/m4_alt_20261217.out)) | `[M]` |
| SP | `$D529`, with `$0000` on top: a RET goes to the warm boot. (with MSX-DOS `$500` lower, `$D029` is where COMMAND.COM's own SP stood at its SELDSK / CURDRV calls, [m4_mm_20261216.out](../../evidence/m4_mm_20261216.out); a program's entry SP there was not recorded `[A]`) | `[M]` |
| interrupts, slots | on; port A8h = FFh (slot 3 in all four pages). The secondary-slot column (pg0 reads `$FFFF` without checking EXPTBL) reads 00 (CF-3300: all in 3-0) and AAh (NMS 8250: all in 3-2), where slot 3 is expanded; on the HBD-F1 slot 3 is **not expanded** (bootin's EXPTBL check), so its 0Fh is RAM contents, not a slot register | `[M]` [M [bootin_now_20261214.out](../../evidence/bootin_now_20261214.out)] |

**After a previous program** (it moved the DMA to `$9000`, wrote its own bytes into `$0003`-`$0007`, and ended by RET
or by function 00h): `$0005`-`$0007` and `$0000`-`$0002` are back as before, **`$0003`-`$0004` still hold its bytes**,
the DMA is `$0080` again (with drive A current), the current drive is 00 (it was 00 before). The same on the three
machines [M [blockers_20261214.out](../../evidence/blockers_20261214.out); probe [warm.asm](../../probes/dos/warm.asm) + [runs/blockers.sh](../../probes/dos/runs/blockers.sh)]. How to read the
probe's check line `M+ ===xx===`: per byte of `$0000`-`$0007`, `=` equal to the copy taken at the program's start,
`x` still the program's own byte, `?` neither; WARM F took its copy after WARM S, when `$0003`-`$0004` already held
the program's bytes, so its `========` also means they survived. **After a program's SELDSK B** the prompt is `B>`
and the next program's CURDRV is 01: the drive is kept -- measured on the NMS 8255 only (the two-drive machine),
where the DMA column after B: did not show the `$0080` write (`D=01 FF`): the DMA reset with B: current is not
measured `[A]`.

**Registers after a function** ([bregs_20261220.out](../../evidence/bregs_20261220.out), probe
[bregs.asm](../../probes/dos/bregs.asm) + [runs/bregs.sh](../../probes/dos/runs/bregs.sh); markers in every register
not an input): the published results (A, and HL where published, e.g. RDBLK's count) are the same under both pairs.
Beyond them, **after an FCB function** Microsoft's MSXDOS.SYS gives BC = `$0000`, H = 00 and L = A (HL = B, A while
the ROM's `$F306` is still set, B being 0 then; rom-surface.md) and DE = the caller's FCB + n -- n = 32 (FOPEN,
FCLOSE, FDEL, FMAKE, FREN), 33 (RDSEQ, WRSEQ), 36 (RDRND, WRRND, FSIZE, SETRND), 37 (RDBLK, WRBLK), 15 (SFIRST,
SNEXT) -- on the CF-3300 and the NMS 8250 alike: what its copy of the FCB back to the caller leaves. **IX and IY after
an FCB function are the disk ROM's under either pair** (Microsoft's: `$F195` on the CF-3300, `$F197` on the NMS 8250,
`$DA40` on C-BIOS with zerobas's disk ROM), so no program can rely on them. zerobas-dos gives BC and HL as
Microsoft's since 2026-12-20 (before: what the disk ROM left, so they differed between disk ROMs -- zerobas's report)
and DE = the FCB + 37 for every FCB function: matching n per function costs code the resident part has no room for
(Joost 2026-12-20: not supported, as the slot routines' registers). The console and system functions agree but for
F where the ROM sets it. A handler that sets no A gives back what MSXDOS.SYS entered it with: Microsoft's and ours `$0044` (SETDTA; ours since 2026-12-20, before 01h / F 08h, which Microsoft's COMMAND.COM then handed a program as its entry AF), Microsoft's own per-function A for an FCB function (SETRND: 25h on the CF-3300; ours 00h, not matched) ([regs101_20261220.out](../../evidence/regs101_20261220.out)).

Only the stack's top word and `($0006)` are things a program should rely on. The other registers are what Microsoft's
pair leaves: recorded so our pair can match them where it costs nothing, and not compared by the acceptance test
unless the corpus scan finds a program that reads them (the dependency test of [spec-plan.md](../spec-plan.md)) `[A]`.

A program may move its stack into page 0: interrupts keep working there. A stand-in COMMAND.COM of ours with its
stack at `$0285` printed its report to the end, with interrupts on, under Microsoft's MSXDOS.SYS on the CF-3300, the
VG-8020 + HBD-F1 and the NMS 8250 [M [m1_fake_20261215.out](../../evidence/m1_fake_20261215.out)]. (The BIOS's
`$0038` handler switches page 0 to the main ROM; MSXDOS.SYS's `$0038` has to keep the stack out of its way, see
[build-design.md](../build-design.md) 3.3.)

### The FCBs and the tail

| item | value | |
| --- | --- | --- |
| FCB names | upper-cased, cut to 8.3; `*` fills the rest of the field with `?`; `.EXT` alone gives a blank name with that extension; `A:` alone gives drive 1 and a blank name (bytes +12..+35 of the parsed FCBs are captured but not reported `[A]`) | `[M]` |
| FCB drive byte | 0 none, 1 `A:`, 2 `B:` (the second logical drive; every machine measured has two logical drives), FFh for `C:` and `x:`. "Above the logical drive count", "above B:" and "a lower-case letter is never a drive" are not separated `[A]` | `[M]` |
| separators between arguments | space, `,`, `;`, `=`, `+`; `/` takes the next character with it (`/SW` gives `W`); `"` as the first argument gives both FCBs blank (a `"` later on not tried `[A]`) | `[M]` |
| inside a name | `<`, `>`, `|`, `:` (when not a drive) stay part of it; a second dot ends the extension (`1.2.3` → `1` . `2`; it was the last argument, so whether `.3` is skipped or starts the next item is not separated `[A]`) | `[M]` |
| the tail at `$0080` | a length byte, the text after the command's name exactly as typed (case and spaces kept), then CR | `[M]` |
| the command's name | `A:ARGS`, ` ARGS` (a leading space) and `args` (lower case) all run ARGS | `[M]` |
| the name's end | `,` and `/` end it and stay in the tail (`ARGS,comma` → tail `,comma;semi=eq`; `ARGS/SW` → `/SW /X Y`); after an invalid drive (`C:Z`) the name is still parsed (FFh, `Z`) | [M [args_20261203.out](../../evidence/args_20261203.out)] |
| device names | `ARGS NUL CON` gives plain FCB names: no special treatment in the parse | [M [args_20261203.out](../../evidence/args_20261203.out)] |
| inside a batch file | `%0`-`%9` are replaced before the parse: `ARGS %1 %2 %0` run as `ARGB one two` gives the tail ` one two ARGB`; run as `ARGB` alone, the absent `%1` / `%2` become empty (tail `   ARGB`) (`ARGB one two` on the HBD-F1 and NMS 8250 -- on the CF-3300 that row did not run; `ARGB` alone on all three) | `[M]` |

### Page 0's slot routines

Each called on the program's own memory; A, F, the interrupts and port A8h the same on the three machines `[M pg0]`. Every
call but the last passed the slot that pages 0, 2 and 3 share (RAM, slot 3 or 3-x) for memory already mapped there --
RDSLT, WRSLT and ENASLT in page 2 (`$B0Fx`), CALSLT and CALLF routines at `$01xx` -- so a routine that ignored its slot
argument would give the same results: switching to another slot is not measured `[A]`. Interrupts "off" is the
routine's own exit state for RDSLT, WRSLT and ENASLT (no code of ours runs); for CALSLT and CALLF it may be what our
called routine leaves (it ends without EI) `[A]`; CHSNS comes back with them on. zerobas-dos gives the same column
since 2026-12-19: its CALSLT and CALLF return with the interrupts as the routine left them (before, always off -- a
program waiting on JIFFY after a CALSLT of the BIOS hung, D-CALSLTEI) [M [calsltei_20261219.out](../../evidence/calsltei_20261219.out)]:

| entry | the call | result | interrupts after |
| --- | --- | --- | --- |
| `$000C` RDSLT | page 3's slot, a byte of ours | the byte | off |
| `$0014` WRSLT | page 3's slot, E = A5h | written | off |
| `$001C` CALSLT | IY high = page 3's slot, IX = a routine of ours | it ran | off |
| `$0030` CALLF | RST 30h + slot + address | it ran | off |
| `$0024` ENASLT | page 3's slot into page 2 (H = 80h) | page 2 still answers | off |
| `$001C` CALSLT | the main ROM (EXPTBL), IX = `$009C` CHSNS | Z set: no key | on |

`$0038` passes interrupts to the BIOS: the de-facto calls recorded every interrupt reaching the BIOS's `$0038`
`[M bdosmap]`. The entries are the BIOS's published ones (MSX2 TH appendix 1) `[P]`; the Handbook's chapter 3 does not
list them for MSX-DOS `[P]`.

### `$0005`

The published functions are those of the Handbook's §4 `[P]`; zerobas's BDOS pages measure each one's behaviour through
the disk ROM. Under MSX-DOS:

| item | value | |
| --- | --- | --- |
| VERSION (0Ch) | HL = `$0022` (A = 22h, BC = `$000C`; DE = 0 through `$0005`, `$0300` through `$F37D`; the probe set only E, so D may be its own -- see Open). The flags are not part of the answer: Microsoft's MSXDOS.SYS returns F = 44h, ours A8h (the CF-3300 and the NMS 8250); **not matched, by decision (Joost, 2026-12-18)** -- the published interface gives no flags for VERSION, and the resident code has no byte to spare ([m4_fn6f_20261218.out](../../evidence/m4_fn6f_20261218.out)) | `[P 4]` [M [cmd_progenv1_20261203.out](../../evidence/cmd_progenv1_20261203.out)] |
| HL for a byte result | **HL = B, A** (H = B, L = A) for every function whose ROM handler leaves the flag cell `$F306` set: VERSION `$0022`, CURDRV `$C400`, CONST `$3C00` on the NMS 8250, the same through `$0005` and `$F37D`; GDATE, GTIME and ALLOC return their own HL. A CP/M-style program reading L gets A ([rom-surface.md](rom-surface.md)) | [M [m1_regs_20261215.out](../../evidence/m1_regs_20261215.out)] |
| function 00h | the warm boot: back at `A>` with no banner | `[P 4]` [M [blockers_20261214.out](../../evidence/blockers_20261214.out), WARM F] |
| BUFIN (0Ah) | **the template is the caller's own buffer** ([buftpl.asm](../../probes/dos/buftpl.asm): five calls, buffers A `$8000` and B `$8100`): called again with the same buffer, the copy-all key (1Fh in the probe) gives the line typed into it before; a fresh buffer (count 0) gives nothing, also on the first call after COMMAND.COM read `BUFTPL`; COMMAND.COM's template is unchanged afterwards. Whether the length comes from the count byte or the CR is not separated `[A]` | [M [buftpl_20261214.out](../../evidence/buftpl_20261214.out)] |
| FCB functions | the ROM works on a copy of the FCB at `$DA40` ([rom-surface.md](rom-surface.md)); **afterwards the caller's FCB is byte for byte what the ROM leaves when it works on the caller's FCB itself** (through `$F37D`), for FOPEN, RDSEQ, SETRND, RDRND, FSIZE, RDBLK, FCLOSE, FMAKE, WRSEQ, WRBLK, FREN, FDEL, in the patterned bytes +13..+36 (+0..+12 and +37 on were not patterned `[A]`). So the copy goes back whole, presumably 37 bytes; a copy-back of only the changed bytes would give the same results `[A]`. SFIRST, SNEXT, WRRND and WRZER not measured `[A]` | [M [fcbcopy_20261203.out](../../evidence/fcbcopy_20261203.out)] |
| SFIRST (11h) / SNEXT, which entries | **bit 7 of the FCB's drive byte** (`80h` + the drive) returns every entry: the volume label (28h), hidden (02h) and system (04h) files too, in directory order; without it those three are passed over and plain, read-only (01h) and archive (20h) files are returned. Microsoft's DIR searches with it (its FCB recorded at the call, ruling 2026-12-16), its other commands without | [M [m2_sfattr_20261216.out](../../evidence/m2_sfattr_20261216.out), [m2_volfcb_20261216.out](../../evidence/m2_volfcb_20261216.out)] |
| SFIRST (11h) / SNEXT, the DMA | **the drive byte, then the 32-byte directory entry**: name +1..+11; **+12 is 00h and the attribute is at +13**, +14 00h, +15 01h for a file and 00h for the volume label -- not the disk's bytes 11-14 (2026-12-16, [m2_sfattr_20261216.out](../../evidence/m2_sfattr_20261216.out): each entry's 33 bytes, the DMA filled with EEh before; this row said "attribute +12" before, read from a file whose attribute was 0); +16..+22 as on the disk, time +23, date +25, first cluster +27, size +29..+32; 33 bytes written, the rest of the DMA untouched (our file SFDUMP.DAT on the NMS 8250, stamped 12-01-26 10:00:20, and on the CF-3300) | [M [m2_sfdump_20261215.out](../../evidence/m2_sfdump_20261215.out)] |
| the other FCB functions on hidden, system and read-only files | **with drive byte 0 a hidden (02h) or system (04h) file is not there**: FOPEN returns FFh, FREN FFh and nothing renamed, FDEL FFh and the file stays; FMAKE makes a second entry of the same name beside it, the hidden one untouched -- and COMMAND.COM's COPY onto a system file's name, REN and TYPE do the same (REN renames the visible one; TYPE after it: File not found). **With 80h or 81h** FOPEN opens it and FDEL deletes it. **Read-only (01h) stops nothing**: FOPEN, WRSEQ, FREN, FDEL succeed; FMAKE and COPY over a read-only file leave attribute 00h. **FMAKE over an existing file frees its clusters** (4001 bytes: 4 back), COPY onto one too (4 back, 1 used). The same on the CF-3300, the VG-8020 + HBD-F1, the NMS 8250 and 8255; ours agrees (`cmd_attrs`, our program [fcbt.asm](../../probes/dos/runs/fcbt.asm), written by [attrs.sh](../../probes/dos/runs/attrs.sh)) | [M [cmd_attrs_20261218.out](../../evidence/cmd_attrs_20261218.out)] |
| a refused DEL, then a write | **the file survives**: DEL of a 4-cluster file on a write-protected disk, answered Abort, the protection then off (the disk out and in), another file written: the first reads back whole on all four references; so too after COPY over it, refused and answered Abort, on the same disk ([cmd_wpdel2_20261218.out](../../evidence/cmd_wpdel2_20261218.out)). The VG-8020 + HBD-F1 counts the file's clusters free between the Abort and the disk change, the others do not; none writes the FAT at the warm start. Ours agrees (`cmd_wpdel`) | [M [cmd_wpdel_20261218.out](../../evidence/cmd_wpdel_20261218.out)] |
| SNEXT (12h) | **works from the FCB the caller passes** (the one SFIRST was given), like the other FCB functions: COMMAND.COM's COPY calls SFIRST with `$005C`, then FOPEN with its own FCB at `$D403`, then SNEXT with `$005C` again. An MSXDOS.SYS that hands the ROM its last FCB copy instead (SFIRST's, as ours first did) hands it FOPEN's, and `COPY T*.TXT *.BAK` copied one file; with the caller's FCB copied in and out, cmd_copy agrees with the references but for time stamps ([build-design.md](../build-design.md) 3.3) | [M [m1_snext_20261215.out](../../evidence/m1_snext_20261215.out) (the calls, our code traced), [m1_recorded_20261215.out](../../evidence/m1_recorded_20261215.out)] |
| absolute sectors (2Fh / 30h) | work with a buffer at `$8000` (page 2); other pages through `$0005` not tried here (through `$F37D`: [rom-surface.md](rom-surface.md) route 1) | [M [phase0-f37d.md](../phase0-f37d.md) rule 7] |
| a function past the table (31h-FFh) | **A = 00h, B = 00h, F = 44h; DE and HL as the caller left them** -- 31h, the MSX-DOS 2 functions 6Bh, 6Ch, 6Fh, and FFh, entered with A = 5Ah, B = 11h, DE = `$2233`, HL = `$4455`, the same on the CF-3300 and the NMS 8250, with the stack in the TPA or at `$DB95` (a corpus memory manager calls 6Bh / 6Ch to find MSX-DOS 2 and keeps its stack there) | [M [m4_fn6b_20261216.out](../../evidence/m4_fn6b_20261216.out); program [m4_fn6b.asm](../../probes/dos/runs/m4_fn6b.asm)] |

### What each FCB function writes in the FCB

Measured through `$0005` on one FCB, the calls one after another: FOPEN, FMAKE and FDEL start from a pattern in
+13..+36, the others from the previous call's result plus their own set-up, and "changed" is against the FCB after
that set-up (so a byte the set-up overwrites, as FREN's new name at +16..+27, or rewrites with the same value, as
RDBLK / WRBLK's +34..+36, is not tested); +37..+39 held sentinels and never changed, so no call writes past +36; the same through `$F37D`; the same on the three machines (the NMS 8250's clock aside, which
stamps +22) [M [fcbcopy_20261203.out](../../evidence/fcbcopy_20261203.out); probe [fcbcopy.asm](../../probes/dos/fcbcopy.asm) +
[fcbcopy_probe.py](../../probes/dos/fcbcopy_probe.py)]. **RDSEQ and RDRND returned A = 01h (no data) on every path and
machine**: the probe's FCB had +32 = E0h (current record 224) from its pattern, past the 104-byte file's end, so
their row is what a read past the end writes; a successful read is not measured `[A]`:

| function | FCB bytes it changed |
| --- | --- |
| FOPEN (0Fh), FMAKE (16h) | +14..+31 (record size, file size, date, time, device, directory place, clusters) |
| RDSEQ (14h), RDRND (21h), both failing (A = 01h) | +32 (current record) |
| SETRND (24h) | +33..+35 (random record) |
| RDBLK (27h), one record | +33 (random record moved on) |
| WRSEQ (15h) | +16, +17, +24, +26..+30, +32 |
| WRBLK (26h), one record | +28, +30, +33 |
| FSIZE (23h), FCLOSE (10h), FREN (17h), FDEL (13h) | nothing (FSIZE: the random record presumably already held the size -- the output shows changes only, not values `[A]`) |

**A device opened by FCB:** FOPEN of `CON` (drive 0, `CON        `) succeeds with A = 00h on the CF-3300, the FCB's date
field holding the current date (`21 08`: 1984-01-01) and its time 0; an RDBLK of three one-byte records from it then
echoes the keys typed and returns after the CR with A = 00h, HL = 3 and the three characters [M
[m3_con_20261216.out](../../evidence/m3_con_20261216.out); program [m3_con.asm](../../probes/dos/runs/m3_con.asm)].
This is the disk ROM's, not MSXDOS.SYS's: zerobas's disk ROM answers FOPEN `CON` with A = FFh (a difference reported to
zerobas), so COPY to `CON` / `NUL` writes disk files there. Other device names, and WRBLK to `CON`, are not measured
`[A]`.

A after SETRND differs between the two paths (25h through `$0005`, 12h through `$F37D`): SETRND publishes no A `[P 4]`.
Ours gives 00h through `$0005`: Microsoft's enters each FCB function with an A of its own, ours with 0 (not matched,
[regs101_20261220.out](../../evidence/regs101_20261220.out)).

### Keys and disk errors

| situation | what happens | |
| --- | --- | --- |
| Ctrl-C at console input | "system reset" in the Handbook; measured: the warm boot, back at `A>` (next row) | `[P 4, function 0Ah]` |
| Ctrl-C at a program's CONIN (01h), BUFIN (0Ah) or input 08h | `^C`, the program ends, back at `A>`. The way back: the disk ROM follows the pointer in `$F325`-`$F326`, which MSXDOS.SYS sets at its start, into MSXDOS.SYS's Ctrl-C handler ([rom-surface.md](rom-surface.md)) | [M [cmd_progenv_20261203.out](../../evidence/cmd_progenv_20261203.out), [ctlc_path_20261214.out](../../evidence/ctlc_path_20261214.out)] |
| Ctrl-C at DIRIO (06h, E = FFh) or raw input 07h | returned as 03h; the program goes on | `[M]` |
| Ctrl-C typed while a program prints with CONOUT (02h) | output stops with `^C` (it goes on after the key on all three: about 20 more characters on the CF-3300 and the NMS 8250, 33 on the HBD-F1, counted from the last screen before the key -- "at once" and "at the next check" not separated `[A]`); the program ends | `[M]` |
| Ctrl-C during COMMAND.COM's DIR | `^C`, the listing stops, back at the prompt | `[M]` |
| Ctrl-S | output stops; a key resumes it (measured on COMMAND.COM's DIR with `x`, on the HBD-F1 and the NMS 8250 -- on the CF-3300 Ctrl-S came before the first line; the `x` does not appear at the next `A>`, so it is presumably swallowed `[A]`; a program's CONOUT not measured `[A]`) | `[P 4]` `[M]` |
| Ctrl-P / Ctrl-N | printer echo on / off `[P 4]`. With no printer ready, Ctrl-P stops the output and Ctrl-N does not resume it: the session stays frozen; CTRL+STOP ends a printer wait ([COPY.md](../command/COPY.md)). `$F23B` = 01 written makes output wait for a printer ([shell.md](shell.md)) | `[M]` |
| a read with no disk | "Not ready error reading drive A" / "Abort, Retry, Ignore?" -- printed by MSXDOS.SYS's disk-error handler, which the ROM calls through `$F323`; the answer goes back to the ROM as C = 0 / 1 / 2 ([rom-surface.md](rom-surface.md)) | `[P 2.1]` `[M]` [M [abort_20261214.out](../../evidence/abort_20261214.out)] |
| R | retries: the same prompt while the disk is out; goes on once it is back | `[M]` |
| I | ignores this sector; the next read gives the prompt again. In that run the keys typed next were taken as answers, and the end differs per machine (a listing, "File not found", "Bad command"): what follows I is not measured cleanly `[A]` | `[M]` |
| A | ends the command: back at `A>` | `[M]` |
| a program's read, answered R | asked again while the disk is out; with the disk back, R goes on and the program gets A = 00h (CF-3300, NMS 8250; on the HBD-F1 the keys meant for this test went to the previous test's prompt, so it has only FOPEN's R with the disk back, A = 00h) | [M [cmd_progenv_20261203.out](../../evidence/cmd_progenv_20261203.out)] |
| A program's own RDABS (2Fh) or FOPEN (0Fh) meets "Not ready" | **A ends the program** (it never gets control back); **I returns to it with A = FFh** -- RDABS on all three, FOPEN on the CF-3300 and the NMS 8250; on the HBD-F1 FOPEN's I brought the prompt again, and it ended with A = 00h after P and R `[A]` | [M [cmd_progenv_20261203.out](../../evidence/cmd_progenv_20261203.out)] |
| a, r, i in lower case | the same as A, R, I: r retries, i ignores, a aborts (COPY onto a write-protected disk, all four; ours too) | [M [cmd_wplower.json](../../tests/recorded/cmd_wplower.json), [review_measure_20261219.out](../../evidence/review_measure_20261219.out)] |
| a key other than A / R / I | echoed, and the question asked again without the error line (HBD-F1, `P`) | [M [cmd_progenv_20261203.out](../../evidence/cmd_progenv_20261203.out)] |
| keys typed before the prompt | the CF-3300 took an R typed ahead; the HBD-F1 and the NMS 8250 dropped it | [M [cmd_open_wp_20261203.out](../../evidence/cmd_open_wp_20261203.out)] |
| a write to a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; R asks again (CF-3300; elsewhere the typed-ahead R was dropped); I: the question comes again (the same write or the next, not separated `[A]`); A ends the command -- COPY answered R, I, then A asks once more after the A (cmd_open_wp; DEL answered A asks once). Answered A at once -- a program's FMAKE, a FOPEN + RDBLK + FMAKE, COMMAND.COM's own COPY -- it asks once, and each warm boot -- a RET and an Abort alike -- starts with `$50A9` (HL = `$D606`); an MSXDOS.SYS without that call does not ask the second time | [M [cmd_open_wp_20261203.out](../../evidence/cmd_open_wp_20261203.out), [m1_wp_20261215.out](../../evidence/m1_wp_20261215.out)] |
| a Ctrl-C typed while the disk ROM still reads a file (TYPE, before its first line) | lost or taken by chance, under Microsoft's MSXDOS.SYS too: on the CF-3300 lost at 1.1, 1.3, 1.9 s after `TYPE`, taken at 1.5, 1.7, 2.1 s; once the file is being typed it is taken | [M [m1_ctrlc_w_20261215.out](../../evidence/m1_ctrlc_w_20261215.out)] |

## Open

- HL = B, A and `$F306` = 01h for every function, on all three ROMs (measured for a few functions, mostly on the NMS 8250) `[A]`.
- The function numbers past the table between 31h and FEh other than those tried (31h, 6Bh, 6Ch, 6Fh): a full sweep `[A]`.
- IX at a program's entry: drive A's DPB, or whatever the last ROM call left (a run after `DIR B:` would separate them) `[A]`.
- The relocation rule (MSX-DOS moving down with a cartridge's claim) on the VG-8020 + HBD-F1 `[A]`.
- A slot routine switching to another slot `[A]`.
- I on a write: the same write or the next `[A]`.
- The CP/M BIOS jump table (published as existing, "not normally used") `[P]`: none until a program needs one
  ([build-design.md](../build-design.md) 7b).
- Parser cases not tried: `"` after the first argument, `A,,B`, tab, `[` `]` and control characters, `1.2.3 X`,
  `A/BC`, lower-case `a:`, `ARGS.COM X`, a tail over 127 characters and the bytes after its CR; batch `%%`, `%x` `[A]`.
- The entry registers after a program that aborted, after a disk-error abort, after BASIC `[A]`.
- Ctrl-C during DIRIO output or STROUT, while a program polls CONST, at the disk-error prompt; the STOP key during a
  program's I/O; an ordinary key typed during CONOUT (swallowed or kept) `[A]`.
- Disk errors on drive B, other than "Not ready" / "Write protect", and in functions other than RDABS / FOPEN `[A]`.
- Ctrl-P echo after a program that switched it on `[A]`.
- A .COM larger than the TPA `[A]`.
- FCB bytes +12..+35 after the parse; SFIRST / WRRND / WRZER copy-back (SNEXT's: measured, above); successful RDSEQ / RDRND; multi-record
  RDBLK / WRBLK; error returns `[A]`.
- VERSION's DE: the probe set only E, and D held 00h (from the entry DE) before the `$0005` call and the high byte of
  its CR LF text (`$03xx`) before the `$F37D` one, so "DE comes back as passed" predicts both values; a call with
  DE = `$1234` would settle it `[A]`.
- BUFIN's template: "the caller's buffer" and "the last line, kept with the buffer's address" fit all five calls
  (buffer A, B, A); a buffer pre-filled by the program, never typed into, would separate them `[A]`.
- I on FOPEN: A = FFh fits "Ignore makes the function fail" and "the ignored sector reads as not found" `[A]`.
- Ctrl-C after characters typed into BUFIN; the drive kept after SELDSK on the one-drive machines `[A]`.
- The command name's end: `;`, `=`, `+`, `.` directly after the name `[A]`.
- More parser cases: `A+B`, `A=B`, `A,B` inside a word, `A*B.C`, `%0` from a lower-case batch name `[A]`.
- Which programs need more than this surface (D-P0CORPUS) `[A]`.

## Related

[rom-surface.md](rom-surface.md), [shell.md](shell.md) (what happens after the program ends),
[command-line.md](../command/command-line.md) (the line the user types), [README.md](README.md).
