<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSXDOS.SYS and COMMAND.COM — loading, checking, reloading the shell (contract D)

How MSXDOS.SYS and COMMAND.COM find each other in memory, and when COMMAND.COM is read from the disk again. For people who write either of the two.

## Summary

MSXDOS.SYS loads COMMAND.COM at `$0100` like any program. COMMAND.COM then **registers its resident part** with
MSXDOS.SYS: three words in MSXDOS.SYS's memory give the start, the length in words, and the 16-bit sum of those words.
After every external program (its RET to `$0000`, or function 00h) MSXDOS.SYS sums that area again. If the sum
matches, it jumps to the registered start; if not, it reloads COMMAND.COM from disk and enters it at `$0100`, asking
for the DOS disk if the file is not there. COMMAND.COM keeps its batch-file state in MSXDOS.SYS's memory too, so a
batch file survives the programs it runs.

The two files talk only through `$0005`, these cells, and the warm boot. COMMAND.COM's own direct ROM calls are the two
handovers, BASIC (`$4022`) and FORMAT (`$4025`) ([rom-surface.md](rom-surface.md)); no other was seen in the commands
traced with ROM calls logged (start, the date prompt, TINY, DIR, CLOBBER: commandcom; BASIC and FORMAT: handover) `[M]`;
REM and a batch file ran in cells3, which does not log ROM calls `[A]`. These runs had `($0006)` =
`$D606`; that the cells move with `($0006)` was measured later, with a cartridge claiming RAM (below, [m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)) `[M]`.

## Sources

Published: MSX2 Technical Handbook ch.3 §1.3, §2.1 `[P]`. Measured on the National
CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250 (the reload drive also on the NMS 8255) under Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08.
Their calls on each other and the addresses of the cells one uses in the other's memory are recorded by ruling
2026-12-03; a cell's meaning comes only from its effect when our own bytes are written into it, never from a value
Microsoft's code put there ([commandcom_CF_20261203.out](../../evidence/commandcom_CF_20261203.out),
[commandcom_HBM2_20261203.out](../../evidence/commandcom_HBM2_20261203.out),
[cells_CF_20261203.out](../../evidence/cells_CF_20261203.out), [cells_HBM2_20261203.out](../../evidence/cells_HBM2_20261203.out),
[cells3_CF_20261203.out](../../evidence/cells3_CF_20261203.out),
[regshell_words_CF_20261203.out](../../evidence/regshell_words_CF_20261203.out),
[regshell_words2_CF_20261203.out](../../evidence/regshell_words2_CF_20261203.out),
[session_reload_20261203.out](../../evidence/session_reload_20261203.out); probes
[commandcom_probe.py](../../probes/dos/commandcom_probe.py), [regshell.asm](../../probes/dos/regshell.asm)). The lab
notes: [phase0-surface.md](../phase0-surface.md) "Contract D".

## Specification

### The checksum registration

**Every address in this page is for MSX-DOS at `($0006)` = `$D606`; all of them move with it.** When the disk ROM's RAM starts lower, MSXDOS.SYS sits whole pages lower ([program-environment.md](program-environment.md)), and COMMAND.COM 1.08 follows by the same pages: its cells (`$D613`-`$D6D4` become `$D513`-, `$D413`-), its resident part and the warm boot's entry into it (`$C300` becomes `$C200`, `$C100`), its entry SP (`$DC00` becomes `$DB00`, `$DA00`) and everything it and MSXDOS.SYS read or write above the TPA -- the same, shifted back, as unmoved, on the NMS 8250 and the CF-3300 [M [m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)]. So each is `($0006)` + a fixed offset (`$D613` = `($0006)` + `$0D`). IX at a program's entry (drive A's DPB) moves with the disk ROM's RAM, by the N bytes claimed, not with `($0006)`'s whole pages.

| cell (MSXDOS.SYS's memory) | meaning | the experiment | |
| --- | --- | --- | --- |
| `$D613`-`$D614` | start of the checked area; also **where MSXDOS.SYS re-enters** after a passing check (`$C300` for COMMAND.COM 1.08) | `$C400` written: MSXDOS.SYS sums `$C400`-`$D445` instead and, mismatching, reloads | `[M cells]` |
| `$D615`-`$D616` | length **in words** (`$0823` for 1.08: `$C300`-`$D345`) | a block of ours registered with 7 → 14 bytes read (`$B000`-`$B00D`); a length of `$C400` words written (with start 0): the watched TPA is read, `$0100`-`$3FFF` and `$8000`-`$D605` (wrapping); page 1 did not show RAM during the check, so what the sum reads in `$4000`-`$7FFF` is not known, and reads above the top are not watched `[A]`. **Length 0** (start 0, sum 0, cells X2): the whole TPA is read and COMMAND.COM reloaded -- 0 is not an empty area that passes | `[M regshell_words, cells]` |
| `$D617`-`$D618` | the **16-bit sum of the little-endian words** | the right sum over our own block (`$359F`): our block runs; a byte sum and three other candidates: rejected (the reload at `$0100` logged for the byte sum; for the others only that our block did not run). **The whole word is compared**: `$35A0` (low byte off) and `$369F` (high byte off) both reload [M [reg_bytes_20261214.out](../../evidence/reg_bytes_20261214.out)] | `[M regshell_words, regshell_words2]` |

COMMAND.COM writes these three words at its start and again after every reload `[M commandcom]`.

### The warm path

| step | what happens | |
| --- | --- | --- |
| a program ends: RET (to the `$0000` left on its stack) or function 00h | control reaches MSXDOS.SYS's warm boot | `[P 1.3]` `[M]` |
| the warm boot's writes | **every time, passing or failing: reads `$D613`-`$D618`, rewrites `$0000`-`$0002` and `$0005`-`$0007`**; it does not write `$0003`-`$0004` (a program's bytes there survive), `$D619`-`$D658` or `$F323`-`$F326`; with the watch widened to all of page 0 below the FCBs and to `$D6FF`, its code writes **no byte of `$0000`-`$005B` but `$0000`-`$0002` and `$0005`-`$0007`**, at its start and at every warm boot, and none of `$D619`-`$D6FF` after its start (TINY, CLOBBER; [m1_p0w_20261215.out](../../evidence/m1_p0w_20261215.out)). MSXDOS.SYS's start writes all of `$D613`-`$D658` and `$F323`-`$F326` (with the watch widened to `$D6FF`, all of `$D613`-`$D6FF`: [m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out)); outside its start and warm boot its own code touches these cells only as an FCB copy (`$D62F`-`$D64E`, read and written at COMMAND.COM's start: presumably a `$0005` call with its batch FCB there `[A]`; in a later phase, all 37 bytes `$D62F`-`$D653`: [m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out) "after"). By address only, on the three machines | [M [kcells_20261214.out](../../evidence/kcells_20261214.out), [blockers_20261214.out](../../evidence/blockers_20261214.out)] |
| the check | MSXDOS.SYS sums the registered area (for 1.08 it reads `$C300`-`$D345`) | `[P 1.3]` `[M]` |
| passing | MSXDOS.SYS enters the registered start with **HL = that start, SP = `$DC00`, AF = `$0042`, BC = 0, DE = the sum** (our block at `$B000`: DE = `$359F`; COMMAND.COM at `$C300`: DE = its sum), IX = `$F1AA` / `$F1AB` / `$F1AC` (the values `$50A9` returns as drive B's DPB), IY = `$DA40`. **IY here is not contract** (Joost, 2026-12-19): `$DA40` is where Microsoft's MSXDOS.SYS keeps its FCB copy, ours leaves IY = `$DC5B`, its own copy; Microsoft's COMMAND.COM on our MSXDOS.SYS passes every recorded script with that, and no program sees this entry. **How it gets there differs by case**: COMMAND.COM's `$C300` is entered with SP `$DC00` already before the move (a jump: HL holds the start), on all three machines; our block's `$B000` with SP `$DBFE` before and `$DC00` after (a RET, the start on the stack), on the CF-3300. **The registered length decides it** (CF-3300): blocks of 7 to 10 words are entered by a RET, blocks of 11 words or more (`$0B-$0010`, `$0020`, `$0040`, `$0080`, `$00FF`, `$0100`, `$0823`) by a jump -- at `$B000`, `$C300` or `$8000`, with the sum `$359F` or `$82AB`, padded with E5h or 00h alike; no interrupt is taken in the last 12 steps before either entry (IFF stays 0 until the entered code). Why 10 / 11 words is not known, nor whether the other machines split at the same length `[A]`; to the entered code the two differ only in the word at `$DBFE` (the start after the RET), which COMMAND.COM overwrites itself. What runs after our block (garbage, a second entry) is our probe block's own doing, not MSXDOS.SYS's | [M [entry_how_20261214.out](../../evidence/entry_how_20261214.out) (the code class and SP before each entry, no PC); the length: [entry_jr_20261214.out](../../evidence/entry_jr_20261214.out) (address, sum, padding), [entry_int_20261214.out](../../evidence/entry_int_20261214.out) (9-16 words and up, the last 12 steps: class, SP, IFF); [reg_bytes_20261214.out](../../evidence/reg_bytes_20261214.out), cells3, cells4] |
| failing | COMMAND.COM is loaded again and entered at `$0100` with **BC = HL = its size in bytes**, SP = `$DC00` (**a shell must set its own stack before its first `$0005` call**: our M0 stub, which kept SP = `$DC00`, never came back from its STROUT under Microsoft's MSXDOS.SYS and was entered at `$0100` again every 13 s, no reload; with SP = `$C000` first, STROUT returned and CONIN answered keys, on the CF-3300 [M [m2_stub_20261215.out](../../evidence/m2_stub_20261215.out)]; how the return is lost, and how Microsoft's COMMAND.COM, which uses one word below `$DC00`, stays clear of it, not measured `[A]`); also AF = `$0100`, DE = 0, IX = `$F195` / `$F196` / `$F197` (the values ALLOC returns as drive A's DPB; not compared with the DPB table, and with `B>` current not recorded `[A]`), IY = `$DC5B` (which of these COMMAND.COM reads is not measured `[A]`). **The whole file is loaded, whatever its size**: stand-in COMMAND.COMs of ours of 3,000, 8,000 and 20,000 bytes (none a multiple of 128) arrived whole, with BC = HL = `$0BB8` / `$1F40` / `$4E20` and none of the 2,048 bytes after the end written [M [blockers_20261214.out](../../evidence/blockers_20261214.out)]. COMMAND.COM's **first** entry, at power-on, has the same registers [M [kcells_20261214.out](../../evidence/kcells_20261214.out)] | `[M regshell_words2, cells3, cells4]` |
| other exits | Ctrl-C at a program's CONIN ends at `A>` ([program-environment.md](program-environment.md); warm.asm J: Ctrl-C through the `$F325` word, back at `A>` on all three, "K" puts an address straight in `$F325`, the wrong form: hangs on the CF-3300 -- [blockers_20261214.out](../../evidence/blockers_20261214.out)); Abort on a disk error ends at `A>` ([rom-surface.md](rom-surface.md)); function 00h measured with COMMAND.COM intact (warm.asm F). Which path these take inside MSXDOS.SYS (the check, then RET or reload), Ctrl-STOP and a direct `JP $0000`: not traced | `[M]` `[A]` |
| Ctrl-C while a batch file runs | **MSXDOS.SYS's Ctrl-C handler asks, not COMMAND.COM**: "^C" where the cursor is, then on a new row `Terminate batch file (Y/N)? `; no COMMAND.COM code runs between the Ctrl-C and the answer, only MSXDOS.SYS's own code reads `$D619` (and still asks with COMMAND.COM renamed away: not a reload). The key is echoed and the row ended; **Y or y**: `$D619` written (00h by effect: the batch ends), then the warm boot to the registered start; **N or n**: nothing written, the warm boot, the batch goes on at its next line; any other key: echoed, the question again on the next row. The registers at the re-entry are those of any warm boot (AF = `$0042`, SP = `$DC00`, ...). With no batch running, "^C" and the warm boot | [M [m1_brkreg_20261215.out](../../evidence/m1_brkreg_20261215.out), [m1_batcharea_20261215.out](../../evidence/m1_batcharea_20261215.out) ctrlc-y] |
| which drive the reload reads | **the default drive**. With two drives (NMS 8255) and `B>` current, `A:CLOBBER` is followed by "Insert DOS disk in default drive" while B's disk has no COMMAND.COM; once a DOS disk is in B, a key reloads it and `B>` returns [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)]. On a one-drive machine, with `B>` current, `A:CLOBBER` (run from A:) is followed by "Insert diskette for drive B:", then the reload and `B>`; `A:TINY`, which leaves COMMAND.COM intact, asks for no disk | [M [cmd_reload_drive_20261203.out](../../evidence/cmd_reload_drive_20261203.out)] |
| no COMMAND.COM on the disk | "Insert DOS disk in default drive" / "and strike any key when ready"; a key with it still missing asks again (HBD-F1, NMS 8250; on the CF-3300 the key came while the prompt was printing); with it present, a key reloads it and returns to `A>` | `[P 1.3]` `[M session_reload]` |

The Handbook's prompt reads "INSERT A DISKETTE"; the wording is free, the keys and the result are not (ruling
2026-12-02) `[P]`.

### The other cells

| cell | meaning | | |
| --- | --- | --- | --- |
| `$D619` | **a batch file is running**: FFh written makes the next prompt "Insert disk with batch file / and strike any key when ready"; with no batch file there, a key gives `A>` and the next keys bring the prompt back (MSXDOS.SYS reads `$D619` in its start phase on the NMS 8250, at the first command read on the CF-3300 and the HBD-F1 [M [kcells_20261214.out](../../evidence/kcells_20261214.out)]; cells X6; "the prompt repeats" and "the batch file is retried at the next line read" not separated `[A]`). Other non-zero values, and what COMMAND.COM writes when a batch ends, are not measured `[A]` | read every command | `[M cells]` |
| `$D61A` | **COMMAND.COM's warm flag**: written non-zero at its first start; when MSXDOS.SYS reloads it (entry at `$0100`) and the cell reads 00h, COMMAND.COM starts as at power-on -- banner, date prompt -- instead of going straight to the prompt. 00h written before TINY: TINY and DIR re-enter normally, the reload after CLOBBER shows "COMMAND version 1.08" and the date prompt; 01h / FFh: no change. Measured on the CF-3300 (no clock) only | read at COMMAND.COM's start and at a reload | [M [cells4_20261203.out](../../evidence/cells4_20261203.out); 01h: [cells3_CF_20261203.out](../../evidence/cells3_CF_20261203.out) D2; FFh: [cells_CF_20261203.out](../../evidence/cells_CF_20261203.out) X7] |
| `$D61B`-`$D6D4` | the running batch file's state, **up to `$D6D4`**: COMMAND.COM's own code writes `$D61B`-`$D664` for a batch started with short arguments and up to `$D6D4` for a full command line (155 characters; `P2` and 200 Q's, past the line's limit: the same `$D6D4`, the highest), on the NMS 8250 [M [m1_batcharea_20261215.out](../../evidence/m1_batcharea_20261215.out)]; MSXDOS.SYS must keep its own code out of it (ours ran from `$D659` and a long batch line overwrote it: cmd_batch hung on the NMS 8250 / 8255); `$D61B`-`$D658` all written when a batch starts; `$D62F`-`$D63B` also written at COMMAND.COM's cold start; `$D63D`-`$D63E` rewritten on every batch line (presumably the line position, below; not separated) | | `[M cells3]` |
| `$D62F`-`$D63B` | **the running batch file's FCB**: drive byte 00 + `TEST    BAT` + 00 written there with `$D619` = FFh, then `REM`: a line of TEST.BAT runs (at the position `$D63D`-`$D63E` held, which the probe did not set; COMMAND.COM writes it during a batch). It is not the reload's file name (`TINY    COM` written there, CLOBBER still reloads COMMAND.COM: [cells_CF_20261203.out](../../evidence/cells_CF_20261203.out) X1). Another drive byte not tried `[A]` | | `[M cells3]` |
| `$DBFE`-`$DBFF` | besides the cells above (`$D613`-`$D6D4`) and `$F23B`, the only bytes above the TPA COMMAND.COM's own code writes -- written at its start and at the reload, the phases traced being start, date, TINY, DIR, CLOBBER and the batch runs of [m1_batcharea_20261215.out](../../evidence/m1_batcharea_20261215.out): one word below the `$DC00` it is entered with -- COMMAND.COM needs no more of MSXDOS.SYS's memory for its stack | | `[M cells3, commandcom]` |

Disk-ROM work-area cells COMMAND.COM uses `[M commandcom, cells3]`:

| cell | meaning | |
| --- | --- | --- |
| `$F23B` | printer echo (Ctrl-P, presumably: no case typed Ctrl-P `[A]`): 01 written, output stops at `A>D` waiting for a printer (CF-3300 only, [cells_CF_20261203.out](../../evidence/cells_CF_20261203.out) X8); read and written every command | `[M]` |
| `$F30E` | the date format: 0 YY-MM-DD, 1 MM-DD-YY, 2 DD-MM-YY (DIR, DATE; [DATE.md](../command/DATE.md)) | `[M]` |
| `$F340` | **MSX-DOS's warm flag, between the disk ROM and MSXDOS.SYS** (not COMMAND.COM's): MSXDOS.SYS's start reads and writes it at power-on and when BASIC's CALL SYSTEM starts it again; the BASIC entry `$4022` writes it. Non-zero at the start: a warm start (no banner; COMMAND.COM's cells kept, COMMAND.COM loaded again and entered at `$0100`: [handover_20261214.out](../../evidence/handover_20261214.out)). Left alone by MSXDOS.SYS, the ROM's BASIC start asks the date (CF-3300) and CALL SYSTEM is "Illegal function call" (NMS 8250) ([BASIC.md](../command/BASIC.md)) | [M [m1_f346_20261215.out](../../evidence/m1_f346_20261215.out), [m1_basic_20261215.out](../../evidence/m1_basic_20261215.out)] |
| `$F338` | **the clock flag**: non-zero, COMMAND.COM skips the cold-start date prompt -- 01h only was written ("non-zero", "bit 0", "01h" not separated `[A]`); 01h on the CF-3300 (no clock) skips it too. The NMS 8250 (clock) with 00h written at COMMAND.COM's start asks the date and shows `Sun  1-01-1984` (that the clock held another date was not recorded); 00h on the CF-3300 changes nothing | [M [cells3_CF_20261203.out](../../evidence/cells3_CF_20261203.out) F4, [cells4_20261203.out](../../evidence/cells4_20261203.out)] |

Published cells it reads: `$0007`, `$005C`-`$005D`, `$0081`; `$F3B0` LINLEN (in the DIR and later phases on all three; in the start phase on the CF-3300 only), `$F3DD` CSRX `[M]` `[P MSX2 TH appendix 4]`.
DIR's layout follows the screen width ([DIR.md](../command/DIR.md)); that it follows LINLEN (a poke of `$F3B0`) is not measured `[A]`. It writes `$005C`-`$007C` and
`$0080`-`$0081` for every command line, internal commands included `[M]` `[P 2.4]`.

### Cold start

| item | | |
| --- | --- | --- |
| MSXDOS.SYS prints the banner ("MSX-DOS version 1.03", "Copyright 1984 by Microsoft") before COMMAND.COM starts | 53 calls of the ROM's DIRIO: a CR LF first, then the two lines with theirs (the stream of every reference, 2026-12-15: `{0D}{0A}MSX-DOS version 1.03{0D}{0A}...`) | [M [msxstart_CF_20261203.out](../../evidence/msxstart_CF_20261203.out)] `[M tests/recorded/ stream]` |
| COMMAND.COM prints "COMMAND version 1.11" (1.08 before D-CMD111) | | `[M]` |
| AUTOEXEC.BAT on the disk: run as a batch file, in place of the date prompt | first boot only; `%0` is empty in it ([batch.md](../command/batch.md)) | `[P 1.3]` [M [cmd_autoexec.json](../../tests/recorded/cmd_autoexec.json)] |
| no AUTOEXEC.BAT: the date prompt unless `$F338` is non-zero (the NMS 8250, which has a clock) | | `[M]` |
| COMMAND.COM missing at power-on; which drive the first load reads | not measured | `[A]` |

### Mixing the two

- **Microsoft's COMMAND.COM on our MSXDOS.SYS** needs `$0005`; the cells `$D613`-`$D6D4` and `$DBFE`-`$DBFF` left to
  it (their meanings as far as measured above), with `$D619` not FFh (00h is what our runs gave it) and `$D61A` = 00h when it first starts (FFh in
  `$D619` gives the batch prompt; what Microsoft's MSXDOS.SYS puts there is not measured `[A]`); the warm path (check,
  enter the registered start, or reload and enter `$0100` with the registers above -- BC = HL = the length is what it
  gets, whether it needs it is not measured `[A]`); and the disk ROM's `$F23B`, `$F30E`, `$F338` as the ROM keeps them
  `[M]`.
- **Our COMMAND.COM on Microsoft's MSXDOS.SYS** registers its own resident area at `$D613`-`$D618`: `$C300` and the shell's length in words (2154, `$C300`-`$D3D3`, in release 1.1), so entered by a jump ([command.asm](../../src/command/command.asm) `register`; the probe's block at `$B000`, 7 words, is the RET-entry case above; a block in page 1, reaching `$D606` or wrapping is not tried `[A]`), does not
  write `$D619`-`$D6D4` except as its own batch state (whether Microsoft's MSXDOS.SYS itself uses them is not
  measured `[A]`), and expects the reload at `$0100` `[M regshell]`.

### Around a command line: what COMMAND.COM prints and calls [M [m2_shellcalls_20261215.out](../../evidence/m2_shellcalls_20261215.out)]

Microsoft's COMMAND.COM on the CF-3300, each `$0005` call with the characters the console printed between them
(the BIOS's CHPUT entry, with the cursor before each control character); the same calls in every recorded script on
the four references (`calls` in [tests/recorded/](../../tests/recorded/), 2026-12-15; recorded again with
**COMMAND.COM 1.11** on 2026-12-19, D-CMD111 -- where 1.11 differs from 1.08, the item says so;
[cmd111_20261219.out](../../evidence/cmd111_20261219.out)):

1. **After BUFIN** returns (it echoes the CR): CONOUT LF.
2. **The cursor:** 1.11 turns it off once, at the prompt after a (re)start -- `ESC x 5` by three DIRIO calls (06h)
   -- and on before a program -- `ESC y 5`, the same way. (1.08: STROUT of `ESC x5` CR before every internal
   command, and of `ESC y5` CR before a program.)
3. **A command's last line has no CR LF:** `File not found`, `Rename error`, `Invalid drive specification`, DIR's
   `bytes free`, COPY's `files copied`, `Bad command or file name` end at the cursor; the next prompt ends them.
   (1.08: `Bad command or file name` had its own CR LF, so an empty row followed it.)
4. **The prompt:** CR LF **only when the command printed something** (TYPE and FORMAT always: `TYPE NUL` too), CURDRV, the
   drive letter and `>`, BUFIN. So a command that prints nothing (ERASE, REN, VERIFY ON, a time set) leaves no
   empty row. After an **empty line**: LF after BUFIN, then the prompt on the next row (the calls: `0A 02 19 02*2
   0A`). The same for a line whose command name starts with a control character (`^B`, or `^A` from a batch file):
   no search, no message; a control character also ends a parameter, so `DIR^AT1.TXT` lists every file
   [M [m3_ctlname_20261216.out](../../evidence/m3_ctlname_20261216.out)]. **After a (re)start** -- the cold start,
   a program's end, a Ctrl-C, an Abort -- SELDSK with E = FFh first -- no drive is selected; it answers the number
   of drives in A, 2 on the one- and the two-drive machines alike ([M
   [m2_seldsk_20261215.out](../../evidence/m2_seldsk_20261215.out)]) -- then CR LF always and the cursor off (item
   2): after the cold start's date prompt an empty row before the first `A>`. (1.08: SELDSK FFh and CR LF before
   **every** prompt, so a command that printed nothing left one empty row.)
5. **A drive named** is checked against that count, with no call (no LOGIN): `B:` alone is SELDSK with E = 1 and
   nothing more; a drive at or above the count -- `C:`, `H:`, `C:PROG`, `DIR C:`, `TYPE C:X`, `DEL C:X`, `REN C:X Y`,
   any name of a COPY -- is `Invalid drive specification`, before any file is touched (COPY: then its count, `0 files
   copied`, on the next row -- 1.08: on the same row; REN's second name is not checked: `REN X C:Y` is a Rename error). Recorded: cmd_drive
   on the four references. (1.08 also printed a stale `Write error` after COPY's; 1.11 does not.)
6. **A program** (`FN0`): SETDTA, SFIRST of `FN0.???` (the first `.COM` or `.BAT` in the directory wins, others
   passed with SNEXT; none: `Bad command or file name`; [command-line.md](../command/command-line.md)), FOPEN, then
   the cursor on (item 2), then SETDTA to `$0100`, **one** random block read (27h), SETDTA `$0080`, and the program
   runs. A `.BAT` goes straight to its first line: no cursor change, no CR LF.
7. **DIR** sets the DMA again before every SNEXT, and calls SNEXT only for a name with wildcards; DIR /W prints each
   entry after the SNEXT that finds the next one (16 characters for the left one, 12 and CR LF for the right one).
   1.11 ends every row with CR LF: after a row that filled the line and wrapped by itself, the cursor up first --
   `ESC A` by two DIRIO calls (the CF-3300's 29-character rows). (1.08: no CR LF after such a row.)
8. **TYPE** sets the DMA, then FOPEN (with no name too: it fails, `File not found`), then reads.
9. **The cold start:** COMMAND.COM's banner is CR LF, `COMMAND version 1.11`, CR LF (one STROUT; 1.08's had a second
   CR LF); then an FOPEN (AUTOEXEC.BAT: when it opens, it runs as a batch file in place of the date prompt;
   [batch.md](../command/batch.md) for how a batch line is read); then the date prompt -- `Current date is ` by
   STROUT, the date by CONOUT, CR LF `Enter new date: ` by STROUT, BUFIN, LF (1.08: CR LF) -- or, with a clock,
   straight to the prompt.

The screens can not show item 4's empty rows (the screen reader keeps no empty row:
[absbuf_probe.py](../../probes/dos/absbuf_probe.py) `screen_text`) nor items 2 and 6; since 2026-12-15 every answer
records the console stream, and the comparator judges it exactly ([dev-workflow.md](../dev-workflow.md)). Our
COMMAND.COM does all of the above since 2026-12-15 (item 9's FOPEN and batch files since 2026-12-16; 1.11's forms since 2026-12-19); the bare DIR's search agrees since
2026-12-16 ([m2_volume_judge_20261216.out](../../evidence/m2_volume_judge_20261216.out)):

- (Closed 2026-12-16.) **A bare DIR on the test disk** called SFIRST, then SNEXT, before its first name; ours did not:
  Microsoft's DIR searches with bit 7 of the FCB's drive byte, which returns the volume label too, and passes over
  it ([DIR.md](../command/DIR.md)). Found by elimination -- not the registers, the DMA, a SELDSK before, an
  extended FCB, nor the FCB parsed for a program (m2_sfall, m2_sfvol, m2_volume to m2_volume5) -- and then by its
  FCB recorded at the call (ruling 2026-12-16, m2_volfcb); ours does the same since.

## Open

- The batch block's layout beyond the FCB; `$D61A` = 00h during a batch file (that run's keys were mistimed) `[A]`.
- Who sets `$F338` (the disk ROM at its start, from the clock's presence?) `[A]`; `$D61A` = 00h at power-on comes from
  MSXDOS.SYS's start, which writes all of `$D613`-`$D658` ([kcells_20261214.out](../../evidence/kcells_20261214.out)),
  the value known by effect only; whether AUTOEXEC.BAT also follows `$D61A` `[A]`.
- The values MSXDOS.SYS's start writes into `$D613`-`$D658` (by effect: `$D61A` reads 00h, since COMMAND.COM starts
  cold, and `$D619` is not FFh; the rest not needed while COMMAND.COM writes them before use) `[A]`.
- Whether the warm boot does a disk reset `[A]`. The DMA after a program is back at `$0080` on the references
  ([program-environment.md](program-environment.md)); which half does it in Microsoft's pair is not measured.
  **Ours: the warm boot resets it** (SETDMA `$0080`, a design choice, Joost 2026-12-19), so the result is the same
  whichever COMMAND.COM runs; our COMMAND.COM also sets the DMA before each search and relies on no reset.
- Which entry registers COMMAND.COM reads (BC, HL, DE, A, IX, IY, the flags, the word at `$DBFE`) `[A]`; why the
  passing entry is a RET for a registered area of up to 10 words and a jump from 11 words (CF-3300; the other
  machines not run) -- the entered registers are the same either way, so our MSXDOS.SYS jumps always `[A]`.
- Keys typed during a reload (one seemed lost on the CF-3300: `DIR` read as `IR`); a disk error, an oversized or wrong
  COMMAND.COM, and Ctrl-C / Ctrl-STOP at the "Insert DOS disk" prompt `[A]`.
- Function 00h with the check failing `[A]`.
- `$F338` values other than 01h; whether a reload with `$D61A` = 00h asks the date on a machine with a clock `[A]`.
- What COMMAND.COM writes to `$D619` when a batch ends `[A]`.
- The path inside MSXDOS.SYS from Ctrl-C and Abort (both measured to end at `A>`), Ctrl-STOP `[A]`.
- `$D61A`: "non-zero" vs "bit 0 set" (01h and FFh both have bit 0); `$F30E` values 3 and up; whether the `$0080`
  write covers a long tail (traced only for commands with no tail); Ctrl-P / Ctrl-N toggling `$F23B` `[A]`.
- Direct ROM calls by the commands not traced (the other internal commands, batch, REM) `[A]`.
- Who prints "Insert DOS disk in default drive" (MSXDOS.SYS, presumably) `[A]`.
- An odd registered start, or a registered area overlapping `$D613`-`$D618` or `$DBFE`; a 0-byte COMMAND.COM `[A]`.
- A reload in the middle of a batch file; leaving the "Insert disk with batch file" loop `[A]`.
- `$D619` values other than FFh `[A]`.
- Who prints the one-drive "Insert diskette for drive B:" prompt on a reload (the disk ROM's swap prompt, presumably) `[A]`.
- `$F23B`: what COMMAND.COM writes there every command `[A]`.

## Related

[boot-in.md](boot-in.md), [program-environment.md](program-environment.md), [batch.md](../command/batch.md),
[README.md](README.md).
