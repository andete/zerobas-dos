<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 1 — how our MSXDOS.SYS and COMMAND.COM are built

The design of the two MSX-DOS 1 files, for people who read or change the code. MSX-DOS 2 has its own pages: [MSXDOS2.SYS](dos2-build.md),
[COMMAND2.COM](command2-build.md) and [the tools](tools2-build.md).

> The decisions in section 7 are Joost's (2026-12-14). The specification is the pages in [interface/](interface/README.md)
> and [command/](command/README.md); this document turns their measurements into decisions for the code, names the
> milestones, and ends with the choices that are Joost's. Every fact here is cited on those pages; nothing comes from
> Microsoft's code, which we have never read.

## 1. What binds the design

- **The rulings** ([spec-plan.md](spec-plan.md)): input and effects exact, information exact in content, presentation
  free; MSX-DOS 1.03 / COMMAND 1.11 reported by function 0Ch and the banners (1.08 until 2026-12-19, D-CMD111); MSX1 and MSX2; **the swap matrix** --
  our MSXDOS.SYS must run Microsoft's COMMAND.COM and our COMMAND.COM must run on Microsoft's MSXDOS.SYS; **`$0006` never
  lower than the reference's** (`$D606` on every machine measured), so our resident part fits in `$D606`-`$DC80`
  (`$067A` bytes); contract B: the de-facto disk-ROM entries Microsoft's MSXDOS.SYS itself calls.
- **The clean room:** no Microsoft byte in the sources, the build or the disks we ship; our own wording, our own
  banner text (the version numbers are information, the copyright line is not to be copied).
- **The test:** the recorded reference answers and the comparator ([dev-workflow.md](dev-workflow.md), "Test
  strategy"); every milestone is scored on the four references; M1-M3 then also in CI on C-BIOS 0.35's disk machine (0.34 until 2026-12-20) (M4, the corpus
  test, runs locally only: the corpus is not in the repo).

## 2. Sources and build

- **Toolchain:** pasmo (as zerobas), Python for the tools; no other assembler or linker.
- **Layout:** `src/msxdos/*.asm` → `build/MSXDOS.SYS`; `src/command/*.asm` → `build/COMMAND.COM`; a `make dos` target;
  `make check` keeps its static checks. Shared equates (the cell addresses, the de-facto entries, published BIOS and
  work-area cells) in `src/inc/`, each with the page that measured it in a comment.
- **Relocation** (D-M4RELOC): MSX-DOS sits k whole pages below `$D606` when the disk ROM's RAM starts below `$DC80`,
  as Microsoft's ([program-environment.md](interface/program-environment.md)). Every address of ours is written as its
  value at `$D606` less `SHIFT` (the two `.inc` files); [reloc.py](../tools/reloc.py) assembles each file again one and
  two pages lower, fails unless every byte that differs is one lower per page (the high byte of an address of ours:
  a negated address, say, fails the build), and puts those bytes' offsets at the file's end. The file's first code
  ([reloc.inc](../src/inc/reloc.inc)) makes them k lower in the file as loaded, before anything else -- MSXDOS.SYS
  with k from `$4030`'s answer (3.2), COMMAND.COM with k from `($0006)` (4).
- **Disks:** the probes start from a copy of a boot disk (Microsoft's, or zerobas's formatted base for C-BIOS) -- [make_dos_boot_disk.py](../tools/make_dos_boot_disk.py), copied from zerobas, is not used;
  the session probe has `--subject DIR`, which puts our MSXDOS.SYS / COMMAND.COM on the session's disk copy in
  place of Microsoft's (the comparator excepts those two files from the effects).

## 3. MSXDOS.SYS

### 3.1 Memory

| range | what | why |
| --- | --- | --- |
| `$0000`-`$00FF` | page 0: `JP` warm boot at `$0000`; `JP $D606` at `$0005`; the slot routines at the published addresses (RDSLT `$000C`, WRSLT `$0014`, CALSLT `$001C`, ENASLT `$0024`, CALLF `$0030`) and `$0038` handing interrupts to the BIOS, our secondary-slot switcher at `$0040`; the FCBs / DMA area untouched. **Installed once, by the start**; the warm boot rewrites only `$0000`-`$0002` and `$0005`-`$0007`, as Microsoft's does (its code writes no other byte of `$0000`-`$005B`, at its start or after, [m1_p0w_20261215.out](../evidence/m1_p0w_20261215.out); nothing else wrote ours through session_ctrl's breaks, [m1_ctrlc_20261215.out](../evidence/m1_ctrlc_20261215.out) P0) | [program-environment.md](interface/program-environment.md); the ROM's `$F368` / `$F36B` call page-0 ENASLT, its file functions CALSLT ([rom-surface.md](interface/rom-surface.md)) |
| `$0100`- | the TPA | |
| `$D606` | the BDOS entry: the `$0005` target, then our second jump (`r_wboot`) | `($0006)` = `$D606`. Room for at most four 3-byte jumps below COMMAND.COM's cells at `$D613`: the corpus program read as "walking a 27-entry table" reads memory at a 3-byte stride across those cells -- not a table (2026-12-16). **Every address in this table is for MSX-DOS at `$D606`; all move down by k whole pages together** when the disk ROM's RAM starts below `$DC80`, as Microsoft's MSXDOS.SYS and COMMAND.COM do (2, 3.2; [program-environment.md](interface/program-environment.md)) |
| `$D613`-`$D6D4` | **fixed cells for COMMAND.COM**: checksum start / length in words / sum (`$D613`-`$D618`), batch running (`$D619`), warm flag (`$D61A`), the batch state with its FCB at `$D62F`, **reaching `$D6D4` for a full command line** | [shell.md](interface/shell.md): Microsoft's COMMAND.COM writes and reads exactly these; its batch state was taken to end at `$D658` until a long batch line overwrote our code there [m1_batcharea_20261215.out](../evidence/m1_batcharea_20261215.out) |
| the rest of `$D6D5`-`$DBFD` | the dispatcher, the warm-boot / reload code, the two handlers, then **the page-0 slot routines at the top** (they switch page 2, so they must stay in page 3 when MSX-DOS moves down: below them, nothing switches page 2) -- built (2026-12-16): the code ends at `$DB30` since 2026-12-20 ([D-BDOSREGS](../todo/done/D-BDOSREGS.md); `$DB32` on 2026-12-19: D-CALSLTEI's 10 bytes paid for by 12 freed in the warm boot, the print loop, the slot routines and the interrupt entry, [calsltei_20261219.out](../evidence/calsltei_20261219.out); 12 freed on 2026-12-18, [resident_slim_20261218.out](../evidence/resident_slim_20261218.out); the code from `$D6D5`); the build fails past `$DB34` (CODEEND, [msxdos.inc](../src/inc/msxdos.inc)), which leaves `$DB34`-`$DBFF` to the stack: measured to reach `$DB48` at most, 20 bytes to spare ([stack_depth_more_20261215.out](../evidence/stack_depth_more_20261215.out); the earlier runs, with less code: [stack_depth_wp_20261215.out](../evidence/stack_depth_wp_20261215.out), [stack_depth_s4_20261215.out](../evidence/stack_depth_s4_20261215.out), [stack_depth_20261215.out](../evidence/stack_depth_20261215.out)) | ours to place; Joost (2026-12-15): compact, stay below `$DC80`; and again when the batch area grew to `$D6D4`: compact by the ~120 bytes, neither `$DC80`-`$DCFF` nor a smaller stack |
| `$DBFE`-`$DBFF` | **left free**: the one word of COMMAND.COM's stack below the `$DC00` it is entered with (all it writes above the TPA) | [shell.md](interface/shell.md) |
| `$DC00`-`$DC7F` | our variables (`$DC00`-`$DC17`), the disk-error handler's long texts (`$DC18`-`$DC5A`, [restext.asm](../src/msxdos/restext.asm), copied there at the start: they are not in the reload's way), then `$DC5B`-`$DC7F` **one FCB for two uses**: the FCB COMMAND.COM is loaded with (IY at its entry), and the copy the ROM works on in every FCB function (Microsoft's copy lies at `$DA40`, inside its code; the load's own FOPEN / RDBLK copy it onto itself) | spare: nothing else writes there; inside the budget |
| `$DC80` up | not ours: below the disk ROM's floor (`$4030` returns `$DD08`-`$DD0E`) is slack, then the disk ROM's RAM. `$DC80` is the DE Microsoft's code passes to `$50A9`, presumably its own end; the hard limit is `$4030`'s HL | [rom-surface.md](interface/rom-surface.md) |

### 3.2 Start (entered at `$0100` by any boot sector)

1. `DI`; **set our own stack at once**, a temporary one at the file's end (`$DC00` may be the disk ROM's RAM) -- SP,
   IX and IY depend on the boot sector (Microsoft's and zerobas FORMAT's differ) and are never used; keep BC (= HL =
   our length) ([boot-in.md](interface/boot-in.md)).
2. **Place ourselves:** call `$4030` (HL = the bottom of the disk ROM's RAM); our end goes at the highest `$xx80` not
   above it, at most `$DC80` -- k pages below `$D606`, Microsoft's rule [m4_claim_20261216.out](../evidence/m4_claim_20261216.out).
   k > 0: the relocation table (2) patched first. More than KMAX: "not enough memory" through the main ROM's CHPUT,
   page 0 switched to EXPTBL's slot by a stub copied to page 2 (published facts only; the disk ROM's `$F37D` printed
   nothing there; shown on an expanded slot 0 too, the FS-A1WSX), nothing
   of ours placed, stop. KMAX is the build's: the most pages before our slot routines -- the top of our code, the
   one part that must stay in page 3, as it switches page 2 -- would leave it: 25. Microsoft's runs 26 and 27 pages
   down; from 28 neither machine boots MSX-DOS at all [m4_kmax_20261216.out](../evidence/m4_kmax_20261216.out).
   **A known limit (2026-12-18):** ours stops at 26 and 27 pages, which only a cartridge claiming about 6.6-6.9 KB before
   the disk ROM reaches (none known; the corpus memory manager moves 5). Reaching 26 would mean moving what runs before
   any switch below the page-3 part; it was tried and not kept (D-M4RELOC).
   Then our stack at `$DC00` (moved), and
   the resident part copied to `$D606` (moved); it ends below `$DC80` (build time).
3. **`$F340`**, read at the very start, right after the stack (the disk ROM's warm flag: 0 after its cold start, non-zero when BASIC's CALL SYSTEM starts us
   again) and **write it non-zero** (01h, ours: the ROM's BASIC start and CALL SYSTEM go by it, [BASIC.md](command/BASIC.md));
   the resident part is copied around COMMAND.COM's cells. **Warm** (it was non-zero): page 0, the two handler
   pointers, then COMMAND.COM loaded again and entered at `$0100` (3.5), as Microsoft's does after CALL SYSTEM
   ([rom-surface.md](interface/rom-surface.md)) -- no banner, the cells as COMMAND.COM left them, its warm flag
   too, so it starts without the date prompt (entering the resident part instead put the prompt up seconds early: cmd_basic) -- also when MSX-DOS moved since (`($0007)` at the start differs, within KMAX pages): COMMAND.COM's cells are copied from the old place first, before the resident part covers it, so COMMAND.COM comes back warm as Microsoft's does after a corpus memory manager moved it `$500` [m4_mmafter_20261216.out](../evidence/m4_mmafter_20261216.out). **Cold:** page 1 to RAM; install page 0 (3.1); **write all of `$D613`-`$D6D4`** (Microsoft's start writes every byte of
   `$D613`-`$D658`, measured by address [kcells_20261214.out](../evidence/kcells_20261214.out); ours clears the batch area to its end too): `$D61A` := 0 (cold start, COMMAND.COM's warm flag), `$D619` := 0 (no batch),
   the rest 0 (our choice; values not read); **set `$F323` and `$F325`** to pointers to our disk-error and Ctrl-C
   handler words (Microsoft's start writes both words, and nothing else writes them from power-on on).
4. Print the banner (version 1.03; our own second line).
5. Load COMMAND.COM from the boot drive to `$0100` through the BDOS (FOPEN, RDBLK), then enter it at `$0100` with
   BC = HL = its length, SP = `$DC00` (Microsoft's first entry also has DE = 0, IX = drive A's DPB, IY = `$DC5B`,
   AF = `$0100`: the same as a reload; we match them where it costs nothing); no COMMAND.COM: the reload prompt (3.5).

### 3.3 The BDOS (`$0005`, function in C)

- **Dispatch by the de-facto entries** ([rom-surface.md](interface/rom-surface.md)): `$F368` (page 1 to the disk
  ROM) with the function's entry on the stack, so its `RET` enters the function with the caller's registers; the
  function returns into ours, which calls `$F36B` (page 1 back to RAM). **`$F36B` keeps every register**, AF BC DE HL
  IX IY, on all four references (145 / 147 / 132 / 132 calls [m1_ramp1_20261215.out](../evidence/m1_ramp1_20261215.out)), so nothing is saved around it.
- **FCB functions:** copy the caller's 37-byte FCB to our buffer, hand the ROM the copy, copy all 37 bytes back
  afterwards (measured: the copy goes back whole, [program-environment.md](interface/program-environment.md)). The
  caller's FCB address waits on our stack under the way back, not in a cell: the disk-error handler calls the BDOS
  itself (its texts, its key) in the middle of a function, and a cell would be overwritten. A flag bit in each
  function's table entry marks the FCB functions.
- **Through `$F37D`** (route 1) BUFIN (0Ah; its entry `$50E0` is measured, but Microsoft's hands the ROM an area of its own there, and `$F37D` passes every recorded script) and every function whose de-facto entry was never measured: FDEL (13h), 1Ch-20h, 25h, 29h (03h-05h, 07h and 08h have measured entries, [conmap_20261215.out](../evidence/conmap_20261215.out)); `$F37D` answers as `$0005`. FDEL gets the FCB copy as the other FCB functions do. **SNEXT (12h) gets the caller's FCB copied in and out like the others**: COMMAND.COM's COPY runs SFIRST (DE = `$005C`), FOPEN of its own FCB (`$D403`), the copy, then SNEXT (DE = `$005C`) [m1_snext_20261215.out](../evidence/m1_snext_20261215.out), so handing the ROM "the copy SFIRST left" handed it FOPEN's -- COPY of a wildcard copied one file. With the copy, cmd_copy matches but for three time stamps 2 s early on the NMS 8250 / 8255 (ours runs faster) [m1_recorded_20261215.out](../evidence/m1_recorded_20261215.out).
- **`$0038` works with the stack in page 0.** The main ROM's handler runs with page 0 switched to the ROM, so ours
  moves to our stack (`$DC00`) first whenever SP is below `$4000`: no BDOS call is under way then, and an interrupt
  nested in the ROM's handler finds SP in page 3 and stays put. A program may keep its stack there: blockers.sh's
  stand-in COMMAND.COM runs on a stack at `$0285` and finishes under Microsoft's MSXDOS.SYS; under ours, before this,
  it hung on all three machines a few characters into its report [m1_fake_20261215.out](../evidence/m1_fake_20261215.out).
- **CALLF goes on into CALSLT**, with IX = the address and IY high = the slot; neither is kept, nor need it be:
  Microsoft's CALSLT and CALLF return IX = the address and IY changed (CALLF: IY low = the flags), and the
  alternate registers changed too, which ours keeps [m1_altregs_20261215.out](../evidence/m1_altregs_20261215.out).
- **A page in a subslot of our RAM's own slot.** The secondary-slot register is written through `$FFFF` with page 3
  on the slot's primary, by a switcher of ours in page 0 (`$0040`): page 3 moves, so that code cannot be in page 3.
  But when the slot is a subslot of the slot our RAM is in (on the NMS 8250 RAM is 3-2 and its sub-ROM 3-0; on the CF-3300 RAM is 3-0 -- openMSX's machine files),
  page 3 does not move, and the switcher in page 0 would switch page 0 -- itself -- away when page 0 is the page
  changed; restoring afterwards it is not there at all. So then the write runs in page 3 (`sswx`), and the switcher
  is only called when page 3 must move. And after the call the primary register comes back first, page 0 to our RAM,
  before the secondary register is restored through `$0040`: the other order ran the switcher in the target slot's
  page 0. Before both (2026-12-18), SLT.COM's RDSLT of page 0 in an expanded slot crashed the NMS 8250 and CF-3300 and
  only by chance did not crash the VG-8020 (it came back with interrupts on); Microsoft's reads all of them --
  an MSX2 program calling the NMS 8250's sub-ROM through CALSLT hits the case [m4_p3off_20261218.out](../evidence/m4_p3off_20261218.out).
  On the CF-3300 SLT.COM's group 2 stops Microsoft's pair too, so there it judges nothing.
- **The slot routines keep SLTTBL** (`$FCC5` + the primary slot, MSX2 TH appendix 4) **in step** with every secondary-slot register they write: the BIOS restores from it, and without it the CF-3300 lost page 0 in the middle of a program's STROUT (an interrupt during the BIOS's print) [m1_warm_20261215.out](../evidence/m1_warm_20261215.out). Where RAM and the disk ROM share an expanded slot (CF-3300, NMS 8250 / 8255) it matters; on the HBD-F1 no secondary register changes.
- **FCB functions** are entered with BC = 0; the ROM does not read A there (measured), so ours need not reproduce
  Microsoft's per-function A.
- **`$F306` := 01h before every entry by RET; HL := B, A on the way back while it is still 01h.** The ROM's flag
  cell: left 00h, RDSEQ ended after one record under ours (any program reading a file with RDSEQ; COMMAND.COM's
  TYPE and the reload were not affected), and the caller got the ROM's raw HL for VERSION, CURDRV, CONST where Microsoft's (and `$F37D`) give
  B, A [m1_rdseq_20261215.out](../evidence/m1_rdseq_20261215.out), [m1_regs_20261215.out](../evidence/m1_regs_20261215.out);
  [rom-surface.md](interface/rom-surface.md). `$F37D` (route 1) sets and reads the cell itself.
- **Function 00h** and a program's `RET` to `$0000`: the warm boot (3.4).
- **Ctrl-C:** `$F325`-`$F326` holds **a pointer to a word that holds the handler's address** (measured: a program that
  put its own address straight into `$F325` crashed or misbehaved on all three machines; one that put the address of a
  word holding its routine's address there was entered, [blockers_20261214.out](../evidence/blockers_20261214.out)). The handler is entered by a jump with SP =
  `$DBF8`, all four pages RAM, interrupts off: ours prints "^C" where the cursor is (as Microsoft's: session_ctrl's
  "LIST     ^C", COMMAND.COM's prompt then on a new row) and ends the program as the warm boot does. **It first waits
  until CTRL+STOP is let go** (BREAKX `$00B7` through CALSLT, the main ROM's slot from EXPTBL), **then prints "^C" by
  calling `$535D` with A = 03h** (`$F368`, a direct call, `$F36B`), as Microsoft's handler calls it
  [conmap_20261215.out](../evidence/conmap_20261215.out): the ROM checks CTRL+STOP for every character it prints and
  enters the handler again, so a handler that printed at once while the key was still held went 16 bytes deeper per
  character until the stack ran out (COPY to PRN, a CTRL+STOP at the prompt: cmd_more,
  [m1_more_20261215.out](../evidence/m1_more_20261215.out)). Microsoft's own handler writes nothing in the ROM's RAM
  before `$535D`; whether it also waits is not separated (its record had a typed Ctrl-C, no held key) `[A]`. **With a batch
  running (`$D619` non-zero) it asks first**, as Microsoft's MSXDOS.SYS does (COMMAND.COM is not involved): a new row,
  `Terminate batch file (Y/N)? `, the key echoed and the row ended; Y / y: `$D619` := 0, N / n: nothing, then the warm
  boot either way; another key: the question again ([shell.md](interface/shell.md), [m1_brkreg_20261215.out](../evidence/m1_brkreg_20261215.out)). The printer echo comes from the disk ROM.
- **Disk errors:** `$F323`-`$F324` is a pointer of the same form to our disk-error handler's word. The ROM **calls** the
  handler (SP = `$DBF2`, all pages RAM, interrupts off); **the handler prints** the error line and "Abort, Retry,
  Ignore?" (our wording, decision 7d), reads the key and **returns C = 0 (ignore), 1 (retry) or 2 (abort)**; the ROM
  does the rest (ignore: the function returns an error; retry: the access again; abort: the program ends, back at
  the prompt). **Its input: A = the drive, C = the error code with bit 0 set for a write** (02h "Not ready" read,
  01h "Write protect" write), B = 1; DE / HL carry nothing. Measured here and, first, in zerobas's D-DISKVE
  (2026-11-17), which also found Abort to be a warm boot [diskve_20261214.out](../evidence/diskve_20261214.out),
  [abort_20261214.out](../evidence/abort_20261214.out).
- **The handler's messages**, by C (the drive letter from A; "reading" for an even C, "writing" for an odd one):
  00h/01h `Write protect error`, 02h/03h `Not ready error`, 0Ah `Unsupported media type error` (no question:
  return C = 2), FEh/FFh `Bad FAT, drive d` (no question: return C = 2), every other code `Disk error`. Output: a new
  line, then `<text> reading|writing drive d`, a new line, `Abort, Retry, Ignore? `, the key echoed, a new line; return A = 2, R = 1,
  I = 0. Measured by calling Microsoft's handler with every code [dvecall_20261214.out](../evidence/dvecall_20261214.out); the exact
  layout and the other keys are in [rom-surface.md](interface/rom-surface.md).
- **The code is the disk ROM's, passed through.** A disk whose media byte the ROM refuses reaches the handler as 0Ah
  (HBD-F1, NMS 8250: "Unsupported media type", no question) or 0Ch (CF-3300: "Disk error", asks), with **B = the
  media byte** instead of 1. So the handler must key its line on C alone, treat B as data, and print "Disk error"
  for any code it does not know: a real drive's CRC / seek / record-not-found codes (never seen on an emulated image)
  and other disk ROMs' codes land there [badmedia_20261214.out](../evidence/badmedia_20261214.out). A broken
  cluster chain calls no handler: the file ends early (match the reference's record counts, decision 7e,
  [badfat_20261214.out](../evidence/badfat_20261214.out)). Through DMK raw-track images (probes/dos/dmk.py):
  a bad data CRC is 04h ("Disk error") on all three machines, and Ignore delivers the sector as read; a sector that
  cannot be found is 02h ("Not ready") on the CF-3300 / NMS 8250 and 08h on the HBD-F1
  [dmkerr_20261214.out](../evidence/dmkerr_20261214.out). **DMK images are the test bed for the error paths:**
  our MSXDOS.SYS runs the same cases and must print and return the same.

### 3.4 Warm boot

Reset SP; page 1 RAM; **rewrite `$0000`-`$0002` and `$0005`-`$0007`** -- the bytes Microsoft's warm boot writes
every time (passing or failing check); it leaves `$0003`-`$0004`, the rest of page 0, `$D619`-`$D6D4` and `$F323`-`$F326` alone, and a
program's own bytes in `$0003`-`$0004` survive into the next program [kcells_20261214.out](../evidence/kcells_20261214.out), [blockers_20261214.out](../evidence/blockers_20261214.out); set the DMA to `$0080`
(the next program finds it there after one that moved it: whether MSXDOS.SYS or COMMAND.COM resets it is not
separated, so ours does); keep the current drive (after a program's SELDSK B the prompt is `B>` and the next program's
CURDRV is 01). **Call `$50A9` with HL = `$D606`** (by `$F368`, the entry's RET, then `$F36B`), as Microsoft's warm
boot does every time -- after a program's RET and after a disk error's Abort alike -- before COMMAND.COM runs again
[m1_wp_20261215.out](../evidence/m1_wp_20261215.out); the IX it returns (drive B's DPB) is the IX the passing
check enters with. Without it, COPY on a write-protected disk answered I and then A did not ask a second time where
Microsoft's does (cmd_open_wp; answered A, A alone both ask once): the second question comes from inside `$50A9`, which
writes back what the Ignore left unwritten (rom-surface.md). What `$50A9` does inside the ROM is not examined -- the
call is the interface. The disk-error handler can therefore run during the warm boot (SP `$DBE0`). Read `$D613`-`$D618`, sum the words of the area they register; if the whole
16-bit sum matches `$D617`, enter the registered start with HL = that start, DE = the
sum, BC = 0, AF = `$0042` and SP = `$DC00` (load SP, then `JP (HL)`: Microsoft's jumps when the area is 11 words or more, as COMMAND.COM's is, and RETs for
10 words or fewer, which the entered code cannot tell apart but for the word at `$DBFE`, [shell.md](interface/shell.md)); if not, reload COMMAND.COM (3.5)
and enter it at `$0100` with BC = HL = its length ([shell.md](interface/shell.md)).
The routine sits after an unconditional jump: the Ctrl-C handler falls through into `r_wboot`, and a first build that
put it in between broke every Ctrl-C (cmd_batch, session_ctrl).

### 3.5 Reload

From the **default drive**; **the whole file, any size**: stand-ins of 3,000, 8,000 and 20,000 bytes (none a multiple
of 128) were loaded whole, with BC = HL = the exact size in bytes and nothing written past the end, so our
COMMAND.COM's size is free [blockers_20261214.out](../evidence/blockers_20261214.out). COMMAND.COM missing: our wording of RELOAD_DISK / RELOAD_KEY, a key, try again
([shell.md](interface/shell.md), [messages.md](command/messages.md)). **A key the script types before the prompt is out races it**: session_reload
typed its key about 2 s after CLOBBER, as the prompt began; Microsoft's prints it more slowly and asked once, ours
finished first, took the key, found no COMMAND.COM yet and asked again (dropping buffered keys after the prompt, as
KILBUF does, did not change it). Its script now waits for the prompt (`U:ready`), its answers were recorded again
on the four references, and ours agrees on all four [m1_reload_20261215.out](../evidence/m1_reload_20261215.out).

### 3.6 The CP/M BIOS table

The `JP` at `$0000` is required; no table behind it until a program needs one (decision 7b).

## 4. COMMAND.COM

- **Placement.** Everything of ours -- the shell (CBASE), its variables and stack, COPY's buffer end (CBASE - 1), the cells it uses -- is for
  `($0006)` = `$D606` and moves with MSX-DOS: the loader's first code takes k = `$D6` - `($0007)` and patches its
  relocation table (2), as Microsoft's COMMAND.COM 1.08 moves with its MSXDOS.SYS
  [m4_cmdplace_20261216.out](../evidence/m4_cmdplace_20261216.out).
- **Resident and transient.** A small resident part at the top of the TPA (below `$D606`) that registers itself in
  `$D613`-`$D618` and is re-entered there after a program; the rest transient, reloaded when a program destroyed it.
  The registered start is ours to choose (Microsoft's MSXDOS.SYS re-enters wherever it is told).
- **The layout** (M2 slice 1, [command.inc](../src/inc/command.inc); slice 4): MSXDOS.SYS loads the whole file at
  `$0100`; a loader there copies the shell to CBASE (`$C300`, just above COPY's buffer, which ends at `$C2FF` as
  Microsoft's), registers it, and does the cold start itself -- the banner, AUTOEXEC.BAT's FOPEN or the date prompt
  -- so that code, run once a load, is not in the checked area. The shell's code and constants, CBASE up to its end,
  are the area registered in `$D613`-`$D618` (sum of words, re-entered at CBASE by a jump); its variables and stack
  follow right after the code, unchecked, so they may change without a reload; the build keeps 160 bytes for the
  stack below `$D600` -- measured, not guessed ([m2_stack_20261216.out](../evidence/m2_stack_20261216.out)):
  FORMAT, whose disk-ROM dialogue runs on our stack, takes 154 on the NMS 8250, every other command at most 114
  (MODE through the BIOS). Microsoft's leaves its stack about 215 bytes (`$D529` up), its checked code being 268
  bytes smaller than ours was (4,166 against 4,434; 4,392 after the 2026-12-16 trim, [m2_trim_judge_20261216.out](../evidence/m2_trim_judge_20261216.out); [shell.md](interface/shell.md)). The
  line buffer -- the one variable that must outlive anything, the next BUFIN's template -- comes first among the
  variables and is kept 192 bytes below `$D600` besides. The internal commands' DMA is `$0080` (a program's search uses `$0100`, where it is loaded);
  a batch file's state is in the batch block `$D61B`-`$D6D4`, its FCB at `$D62F` as Microsoft's. A program gets SP =
  `$D529` with `$0000` on top ([program-environment.md](interface/program-environment.md)), the DMA at `$0080`, the
  tail and the two FCBs parsed. The build fails if the code reaches VARBASE.
- **Ending a row:** CR LF only when the cursor is not at the start of a row (`$F3DD`): a row exactly the line width
  wraps by itself ([DIR.md](command/DIR.md)).
- **Its own stack** before the first `$0005` call: entered with SP = `$DC00`, a BDOS call from there does not come back
  under Microsoft's MSXDOS.SYS ([shell.md](interface/shell.md)).
- **Line input** through BDOS 0Ah, as Microsoft's COMMAND.COM does: BUFIN's template is the caller's own buffer
  (measured, [program-environment.md](interface/program-environment.md)), so COMMAND.COM keeps one input buffer and
  gets the template editing for free. (Ours calls 0Ah through `$F37D`.)
- **The parser** ([program-environment.md](interface/program-environment.md)): the FCBs at `$005C` / `$006C` and the
  tail at `$0080` by the measured rules (separators, `/` switches, `"`, drive bytes, upper-casing, 8.3 cuts).
- **Internal commands**, one module each, from their pages ([command/](command/README.md)). The screen-dependent parts
  read LINLEN (`$F3B0`) and the date format (`$F30E`): DIR's count on one line from width 34, the time column from
  36; DATE's year with four digits from width 30. **FORMAT** hands over: `CALL $F368`, `CALL $4025` with HL = `$0100`, BC = `$C200`, and back at the prompt when it returns.
  **BASIC** hands over: `CALL $F368`, `JP $4022`; the file name is in the tail at `$0080` ([BASIC.md](command/BASIC.md)).
- **Batch files** ([batch.md](command/batch.md)): the state in `$D619` and the block at `$D61B`-`$D6D4` (its layout is
  ours when both files are ours; with Microsoft's MSXDOS.SYS it only has to stay in that block).
- **Cold start:** with `$D61A` = 0 -- our banner (version 1.11), then AUTOEXEC.BAT, or the date prompt unless `$F338`
  (the clock flag) is set; then `$D61A` non-zero.
- **Messages:** our own wording, mapped onto the catalogue's classes in a table the comparator reads
  ([messages.md](command/messages.md)).

## 5. Milestones

| | milestone | scored by |
| --- | --- | --- |
| M0 | the tooling: `--subject DIR` in the session probe; `make dos` assembling empty stubs; a CI job that builds them | `make check`, CI; **done 2026-12-14**: both halves of the swap run on the CF-3300 ([subject_smoke_20261214.out](../evidence/subject_smoke_20261214.out); open: the COMMAND.COM stub is started again about every 10 s under Microsoft's MSXDOS.SYS: its stack, explained in M2 slice 0) |
| M1 | **our MSXDOS.SYS running Microsoft's COMMAND.COM** (one half of the swap matrix; tests the kernel alone) | every recorded script on the four references, through the comparator. **Slice 1 done 2026-12-15** (start, page 0, the BDOS dispatch, the load, the warm boot's passing check): COMMAND.COM 1.08 starts, DIR, TYPE and a program's RET work on the four references ([m1_slice1_20261215.out](../evidence/m1_slice1_20261215.out)); **Slice 2 done 2026-12-15** (the reload): session_reload, cmd_reload_drive agree with the recorded answers on the four references, cmd_twodrive up to its disk-error step (M5) ([m1_reload_20261215.out](../evidence/m1_reload_20261215.out)); the reload enters with Microsoft's registers for 3,000 / 8,000 / 20,000-byte files, IX included ([m1_fake_20261215.out](../evidence/m1_fake_20261215.out)); found on the way: `$0038` with the stack in page 0 (3.3); **Slice 3 done 2026-12-15** (the disk-error and Ctrl-C handlers, 3.3): session_errors, session_ctrl, session_reload, cmd_reload_drive agree with the recorded answers on the four references (session_reload's script now waits for the reload prompt, 3.5) and cmd_twodrive on the NMS 8255 (the comparator now judges groups of steps between markers, dev-workflow.md); the error cases measured under Microsoft's (diskve, abort, badmedia, dmkerr, badfat) run under ours and judged by the comparator: every handler path (G, H) and every DMK case agrees on the three machines but for the SP WARM's own routine records at the handler's entry, 2 lower under ours (the ROM entered one word deeper: `$DBFC`, Microsoft's `$DBFE`); abort's mode E (the direct-form control, undefined under both) differs from its step on [m1_errors_20261215.out](../evidence/m1_errors_20261215.out); To fit below `$DB20` the start's FCB copy became the load FCB, the handler's long texts moved to `$DC18`, the slot routines were folded (3.1). Found on the way: **`$F306`** (3.3): without it RDSEQ ended after one record (already so in slices 1-2: [m1_at_commit_20261215.out](../evidence/m1_at_commit_20261215.out)) and VERSION / CURDRV / CONST returned the ROM's raw HL ([m1_rdseq_20261215.out](../evidence/m1_rdseq_20261215.out), [m1_regs_20261215.out](../evidence/m1_regs_20261215.out)); console speed (presentation): three DIRs of 42 files take ours 22.5 s, Microsoft's 20.7 s on the CF-3300 (24.5 / 22.0 s on the NMS 8250) [m1_speed_20261215.out](../evidence/m1_speed_20261215.out). **Slice 4 (the recorded set) done 2026-12-15**: every recorded script under ours [m1_recorded_20261215.out](../evidence/m1_recorded_20261215.out): cmd_type, cmd_delren, cmd_misc, cmd_batch, cmd_format2, cmd_basic, cmd_open_date, cmd_open_misc, cmd_open_wp, cmd_open_files, cmd_more, cmd_progenv, cmd_format, cmd_copy, cmd_reload_drive, cmd_datewidth, cmd_edit, session_ctrl, session_reload, session_errors agree on the four references, cmd_twodrive on the NMS 8255; cmd_dir differs only in MSXDOS.SYS's own entry, cmd_copy only in three time stamps 2 s early (NMS 8250 / 8255). Fixed on the way: **COMMAND.COM's batch state reaches `$D6D4`** (3.1; our code began at `$D659` and a long batch line overwrote it: cmd_batch hung) -- the code now starts at `$D6D5`, compacted by ~120 bytes (page 0 installed once, CALLF through CALSLT, the FCB flag in the function table, the FCB address on the stack); **the batch question is MSXDOS.SYS's** (3.3); **SNEXT takes the caller's FCB** (3.3); **the warm flag `$F340`** (3.2): read and set by the start, so BASIC starts without the ROM's date question and CALL SYSTEM comes back, loading COMMAND.COM again ([m1_f346_20261215.out](../evidence/m1_f346_20261215.out), [m1_basic_20261215.out](../evidence/m1_basic_20261215.out)); session_ctrl's pictures after Ctrl-C now wait for the prompt (its answers recorded again, [m1_ctrlc_20261215.out](../evidence/m1_ctrlc_20261215.out)). The error cases give slice 3's verdicts unchanged ([m1_errors_s4_20261215.out](../evidence/m1_errors_s4_20261215.out)). **`$50A9` at every warm boot** (3.4: cmd_open_wp, [m1_wp_20261215.out](../evidence/m1_wp_20261215.out)); session_ctrl's Ctrl-C during TYPE now waits for the first line (a Ctrl-C during the disk read is lost by chance under Microsoft's too, [m1_ctrlc_w_20261215.out](../evidence/m1_ctrlc_w_20261215.out)). **the five waiting character functions routed as Microsoft's, and the Ctrl-C handler waits for CTRL+STOP's release and prints through `$535D`** (3.3: cmd_more); cmd_open_files's script lets the batch finish before typing on (its reference lost characters too) and the answers record the disk before boot, so DIR's free bytes are judged after its `DEL *.*` (dev-workflow.md); two scripts made timing-proof after the new code moved COPY's FOPEN 0.2 s later on the CF-3300 (a key typed ahead of a disk access survives by chance: cmd_open_wp now waits for the question, [m1_wp_revs_20261215.out](../evidence/m1_wp_revs_20261215.out); cmd_misc's last picture no longer waits 60 s for a prompt that never comes), their answers recorded again. cmd_progenv: no kernel difference -- PROGENV 1 now shows ALLOC's free clusters plus those MSXDOS.SYS and COMMAND.COM take (the same whichever pair is under test), Ignore answered with the disk back in (with it out a second question came on the HBD-F1 and the next command line went into it, under both), and the comparator judges PROGENV 7's dots as a listing and drops scroll tears: the same calls into `$0005` at the CF-3300's extra "A>P" row under both ([m1_progenv_20261215.out](../evidence/m1_progenv_20261215.out), session_probe's ZB_CALLS). cmd_format: the script now waits out the format (95-200 s; P: waits 60 s, so DIR had been typed into the running FORMAT under both and which keys survived was timing), answers recorded again. cmd_copy: ours reaches each step 1.2-1.5 s sooner, so on the NMS 8250 / 8255 three files COPY writes are stamped 2 s earlier; the stamping itself is the same ([m1_copytime_20261215.out](../evidence/m1_copytime_20261215.out)), and the comparator allows a time stamp 4 s off (dev-workflow.md). cmd_dir: DIR's row for a file under test is judged by its name (dev-workflow.md). **Every recorded script agrees on every reference it runs on** (cmd_twodrive: the NMS 8255 only), judged again after the last comparator change: [m1_judge_20261215.out](../evidence/m1_judge_20261215.out) |
| M2 | **our COMMAND.COM on Microsoft's MSXDOS.SYS** (the other half) | the same. **Done 2026-12-16** (5.1) |
| M3 | both ours; a recorded set of Microsoft's answers on C-BIOS's disk machine (0.35; 0.34 until 2026-12-20) (recorded locally, where the files may run), so CI replays our files there | the comparator, locally and in CI. **Done 2026-12-16**: both ours agree with every recorded answer on the four references (116 of 116 runs, [regs101_20261220.out](../evidence/regs101_20261220.out); one difference found since, `%0` in AUTOEXEC.BAT, is fixed: [D-AUTOEXEC0](../todo/done/D-AUTOEXEC0.md)); CI replays the C-BIOS scripts that agree there (all since C-BIOS 0.35, 2026-12-20, [ci_scripts.txt](../tests/recorded_cb/ci_scripts.txt), [cb035_ours_20261220.out](../evidence/cb035_ours_20261220.out); 20 of 28 on 0.34, [D-M3CBIOS](../todo/done/D-M3CBIOS.md)) |
| M4 | the corpus differential test: programs under ours and under Microsoft's, divergences judged by the three criteria. **First run 2026-12-16:** 5 of the 7 picked programs agree on the CF-3300 and NMS 8250; a function past the table fixed; the memory manager needed MSX-DOS to move down by whole pages as Microsoft's does -- done (D-M4RELOC, 2.); the memory scanner reads the kernel's bytes ([m4_corpus_20261216.out](../evidence/m4_corpus_20261216.out)). **The sweep 2026-12-17:** every distinct .COM of the corpus (227); each difference judged and the item closed 2026-12-18 -- the rest depend on what MSX-DOS does not promise, documented as not supported ([m4_resweep_20261218.out](../evidence/m4_resweep_20261218.out)) | D-P0CORPUS (done) |

### 5.1 M2 plan (proposed 2026-12-15)

M2 runs our COMMAND.COM on Microsoft's MSXDOS.SYS 1.03, scored like M1: every recorded script on the four references
through the comparator, our wording mapped by [src/wording.json](../src/wording.json). Like M1 it goes in slices, each
ending with the scripts it makes agree; a script that needs a later slice is left for it. The interface COMMAND.COM
owes is already measured ([shell.md](interface/shell.md), [program-environment.md](interface/program-environment.md));
the commands are specified page by page ([command/](command/README.md)).

| slice | what | the scripts it should make agree |
| --- | --- | --- |
| 0 | **Done 2026-12-15:** subject.sh's `SUBJECT_FILES`, session_probe's `--trace-cmd`; the stub's restarts were its stack (SP = `$DC00` kept: STROUT never returned; with its own stack it works, [m2_stub_20261215.out](../evidence/m2_stub_20261215.out)). As planned: **tooling:** subject.sh with our COMMAND.COM alone (the other half of `--subject`); `--trace` on our COMMAND.COM's labels (its resident part and transient, from its symbol file; our own code); first, why the M0 stub's line shows again about every 10 s under Microsoft's MSXDOS.SYS (the guess then: the check of `$D613`-`$D618` failing and a reload -- wrong, see above) | none: the smoke run of the stub, explained |
| 1 | **Done 2026-12-15:** cmd_reload_drive, cmd_edit, cmd_progenv, cmd_dir agree on the four references with our COMMAND.COM on Microsoft's MSXDOS.SYS ([m2_slice1_20261215.out](../evidence/m2_slice1_20261215.out)); measured on the way: SFIRST's DMA (program-environment.md), the row end (DIR.md); timing made robust: GTIME's seconds in PROGENV 1, cmd_reload_drive's swap prompt, a `U:` picture at a new width read twice (dev-workflow.md). Not yet: a date typed at the cold start's prompt (DATE, slice 4), the entry registers but SP and DE, `.BAT` files. As planned: **the skeleton:** the cold start (banner, `$D61A`, the date prompt unless `$F338`), registering the resident part in `$D613`-`$D618` and being re-entered there, the reload's entry at `$0100`, the prompt, line input through 0Ah with the template ([command-line.md](command/command-line.md)), the parser of `$005C` / `$006C` / `$0080`, drive change, "Bad command or file name", loading and running a `.COM`, the return; **DIR** in all its forms (widths, `/W`, `/P`, attributes: nearly every script checks its effects with it) | cmd_reload_drive, cmd_edit, cmd_progenv, cmd_dir |
| 2 | **Done 2026-12-15:** cmd_type, cmd_delren, session_reload agree on the four references with our COMMAND.COM on Microsoft's MSXDOS.SYS ([m2_slice2_20261215.out](../evidence/m2_slice2_20261215.out)). [cmdfile.asm](../src/command/cmdfile.asm): TYPE reads by random block (27h) with a record size of 1, so it stops at the file's size and at a Ctrl-Z; DEL is one FDEL (13h), `*.*` asking first; REN is one FREN (17h) on `$005C` as it lies, the new name at +17 being `$006C`'s; COPY of one file to another name (cmd_delren makes its files with it), the source's date and time put in the target's FCB (+20, +22) before closing -- the rest of COPY is slice 3. session_reload recorded again: its reference had no pre-boot listing (`disk0`), so the free bytes on the fresh disk could not allow for our smaller COMMAND.COM; 15 more references still lack one, to re-record when a slice meets the same. Not measured: whether DEL takes a lower-case `y` / `n` (ours does). As planned: **the file commands:** TYPE, DEL / ERASE, REN / RENAME | cmd_type, cmd_delren, session_reload |
| 3 | **Done 2026-12-15:** cmd_copy and the new cmd_copy2 agree on the four references with our COMMAND.COM on Microsoft's MSXDOS.SYS; cmd_open_wp's and cmd_twodrive's COPY, DEL and REN steps too (their FORMAT steps are slice 5) ([m2_slice3_20261215.out](../evidence/m2_slice3_20261215.out)). The first COPY had rules of its own; cmd_copy2 measured them on Microsoft's (an empty file, devices with an extension, a switch on the target, `+` into a wildcard target, copies past one buffer, DEL's lower-case answer), and Microsoft's calls ([m2_copycalls_20261215.out](../evidence/m2_copycalls_20261215.out)) gave how it runs: COPY.md's "How it runs" is now the specification our [cmdcopy.asm](../src/command/cmdcopy.asm) follows call for call. CBASE moved to `$C300`, above that buffer. As planned: **COPY:** plain, onto itself, concatenation, `/A` `/B`, wildcards, devices, the date rule, write errors | cmd_copy, cmd_open_wp, cmd_twodrive |
| 4 | **Done 2026-12-16:** cmd_misc, cmd_batch, cmd_datewidth, cmd_more, cmd_open_files, session_ctrl agree on the four references with our COMMAND.COM on Microsoft's MSXDOS.SYS, cmd_open_date since 2026-12-16 too (the DATE rules: [m2_datequirk_judge_20261216.out](../evidence/m2_datequirk_judge_20261216.out)); with it the cold start's AUTOEXEC.BAT FOPEN, so cmd_dir, cmd_type, cmd_copy, cmd_copy2, cmd_delren, cmd_edit, cmd_progenv, cmd_reload_drive, session_reload and session_errors agree too ([m2_slice4_judge_20261216.out](../evidence/m2_slice4_judge_20261216.out)). Measured first ([m2_slice4_20261216.out](../evidence/m2_slice4_20261216.out)): MODE's BIOS calls, SDATE / STIME's registers, the program search `NAME.???`. Left: cmd_drive's stale Write error (COPY.md), cmd_open_misc's BASIC (slice 5). As planned: **the small commands and batch files:** DATE, TIME, VERIFY, MODE, PAUSE, REM; `.BAT` with parameters, chaining, AUTOEXEC.BAT; the state in `$D619` / `$D61B`-`$D6D4` | cmd_misc, cmd_datewidth, cmd_open_date, cmd_open_misc, cmd_open_files, cmd_batch, cmd_more, session_ctrl |
| 5 | **Done 2026-12-16:** cmd_format, cmd_format2, cmd_open_wp, cmd_twodrive, session_errors, cmd_open_misc agree on the four references with our COMMAND.COM on Microsoft's MSXDOS.SYS, cmd_basic on the MSX1 machines; on the MSX2 its prompt after CALL SYSTEM comes one step sooner (a timing, the same screens) ([m2_slice5_judge_20261216.out](../evidence/m2_slice5_judge_20261216.out)). Measured first: BASIC's name in the tail ([m2_basic_20261216.out](../evidence/m2_basic_20261216.out)), DIR's size column at narrow widths ([m2_dirnarrow_20261216.out](../evidence/m2_dirnarrow_20261216.out)). As planned: **the handovers and errors:** FORMAT (`$4025`), BASIC (`$4022`), the disk-error and Ctrl-C paths as COMMAND.COM meets them | cmd_format, cmd_format2, cmd_basic, session_errors |

Bounds the code must meet, from the measurements: the resident part sits below `$D606` with the batch block
`$D619`-`$D6D4` left alone; the checked area is registered as words (`$D615`), 11 or more of them (a jump, as
COMMAND.COM 1.08's); the whole file is loaded at a reload whatever its size, so the size is ours (Microsoft's: 6,528
bytes, its checked area `$C300`-`$D345`). The commands' remaining `[A]` points (about 25, most in BASIC, FORMAT, DATE)
are measured when their slice needs them, as M1 did. When M2 is done, the M1 and M2 halves are run together as M3's
first step (both ours) on the four references, before the C-BIOS recording. **Done 2026-12-16:** all 24 recorded scripts agree but cmd_basic on the MSX2 and cmd_drive (as in the one-file rows) and two timings of this row's own -- keys typed during a listing, a screen caught mid-scroll ([m3_both_judge_20261216.out](../evidence/m3_both_judge_20261216.out)). The keys typed during a listing were session_errors typing into a disk-error question asked again, its keys racing the disk ROM's interrupts-off reads under every pair; the script answers by keys since, and agrees ([m4_keyloss_20261216.out](../evidence/m4_keyloss_20261216.out)). **The C-BIOS recording, 2026-12-16:** Microsoft's answers on C-BIOS 0.34's disk machine (22 scripts, all verified again) in [tests/recorded_cb/](../tests/recorded_cb/), booted from a disk zerobas's FORMAT wrote ([dev-workflow.md](dev-workflow.md), "The C-BIOS answers"); our two files agree on 13, which CI replays; the nine others are D-M3CBIOS -- three through zerobas's disk-error handler call (its BIOS window open while our handler re-enters its console), the rest drive B's swap and timings ([m3_cbios_judge_20261216.out](../evidence/m3_cbios_judge_20261216.out)). Found on the way and fixed: a command line whose name starts with a control character does nothing, and a control character ends a parameter ([m3_ctlname_20261216.out](../evidence/m3_ctlname_20261216.out)).

## 6. Still to measure (the code works without them)

- **The disk-error handler's edges**: which failure gives FEh / FFh ("Bad FAT"); codes 21h-FDh; the CRC / seek / record-not-found / write-fault paths on real hardware.
- **Real hardware** (a first-class target, no hardware yet): everything the emulator cannot produce is listed in the
  pages as `[A: real hardware]` (left after the DMK runs: seek errors and write fault; errors on a write can still be run with DMK); the disk-change timing (a swap within a second goes unnoticed) is a disk-ROM
  matter, not ours, but a reason to test on real drives. (Measured 2026-12-14, agreeing with zerobas's D-DISKVE: the `$F323` pointer, the call, A = drive,
  C = code | write bit, who prints, the return codes 0 / 1 / 2, and the message table for every code.)
- (Measured 2026-12-14, the warm-boot blockers: what the warm boot writes and keeps, the DMA and the drive for the next
  program, the start's writes to `$D613`-`$D658` and `$F323`-`$F326`, `$F325` as a pointer, the reload's size and
  COMMAND.COM's first-entry registers -- sections 3.2-3.5.)
- (Measured 2026-12-14: the ROM never calls into MSXDOS.SYS's code, it jumps through the pointer in `$F325` on Ctrl-C; the ROM does
  not read A at the FCB entries; the whole word of the checksum is compared and the
  start is entered with HL = the start and SP = `$DC00` (a jump for an area of 11 words or more, as COMMAND.COM's, a RET for 10 or fewer: entry_jr / entry_int); BUFIN's template is the caller's buffer; COMMAND.COM uses one word below
  `$DC00`.)
- (`$003B` and `$004B`, the page-0 addresses the disk ROM's RAM code calls, are reached only through Microsoft's own
  ENASLT and CALSLT: under our own page 0 neither is reached (trapped, 2026-12-14) -- nothing is owed there,
  [rom-surface.md](interface/rom-surface.md).)
- (Resolved 2026-12-15, **the CF-3300's absolute sectors**, [phase0-f37d.md](phase0-f37d.md) rule 18: the hang was our
  stand-in's slot routines leaving SLTTBL stale; our kernel keeps it, and RDABS / WRABS work through `$0005` and
  `$F37D` with buffers in pages 0, 2, 3 on the three machines. Rerun the same day: V4 on the CF-3300 and the NMS 8250's
  part of rule 6 also work with SLTTBL kept. The NMS 1200's page-0 buffer hang, and its never booting MSX-DOS from
  the oracle disk (rule 10), were openMSX's NMS 1200 extension: with the corrected file (openMSX 6f9fe7250) both go
  [M [nms1200_fix_20261215.out](../evidence/nms1200_fix_20261215.out), [nms1200_fix_boot_20261215.out](../evidence/nms1200_fix_boot_20261215.out)].)


## 7. Decisions (Joost, 2026-12-14)

a. **The corpus addresses:** a jump table of 3-byte entries at `$D606` (the BDOS entry first) -- kept, it costs
   nothing; `$D700`-`$D702` get no fixed meaning: the corpus test (M4) found no program that needs one ([D-P0CORPUS](../todo/done/D-P0CORPUS.md)). `$F347`-`$F348` are
   the disk ROM's cells: nothing for us.
b. **The CP/M BIOS table:** none until a program needs it -- only the required `JP` at `$0000` to the warm boot.
c. **Milestone order:** the kernel first, M1 (our MSXDOS.SYS with Microsoft's COMMAND.COM) before M2.
d. **Wording:** close to Microsoft's functional texts ("File not found", "Abort, Retry, Ignore?", ...), so users see
   what they know and the comparator needs almost no wording table; the banner's copyright line is ours.
e. **The oddities:** effects every reference shows are matched (`COPY NUL T9.TXT` reports a copy and writes no file);
   a quirk of one machine is documented as not reproduced, by criterion 2 of the kernel-dependency ruling (planned for the NMS
   8250's `DATE 3/3/85` as 3 January; measured since: our files show 3 January there too (the cause is open) -- [m3_both_judge2_20261216.out](../evidence/m3_both_judge2_20261216.out) cmd_open_date, [DATE.md](command/DATE.md)).
