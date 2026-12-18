- [x] **WHICH CORPUS PROGRAMS USE MORE THAN $0005 AND PAGE 0 (D-P0CORPUS).**
      🎚️ TIER 2 — Phase 0, measurement 3. Needs D-P0MASK.
      Run the disk corpus on Microsoft's files, watching jumps and memory accesses made from TPA code that land outside
      the TPA (other than `$0005` and `$0000`). Record addresses only, never values (Joost 2026-12-02, after zerobas's
      game-internal-addresses precedent). The list goes to Joost, who decides per address.
      ➕ 2026-12-03, the corpus and step 1: zerobas's disk corpus (its location from zerobas's inbox, kept only in the
      CORPUS_DIR environment variable; zerobas's rules: never name an image, a path or a byte of it in a repo, attach
      copies only, record addresses / outcomes only). [corpus_inventory.py](../../probes/dos/corpus_inventory.py) reads
      each image's file system only and writes ids (a hash of the image) and counts
      ([corpus_inventory_20261203.out](../../evidence/corpus_inventory_20261203.out)); the names go to a private map
      outside the repository. 137 images (6 unreadable as FAT12); **304 .COM programs on 51 images**; 29 images carry
      MSXDOS.SYS or COMMAND.COM (4 with Microsoft's 1.03 + 1.08 exactly, by hash).
      A full step 2 (every program, a fixed time each) was rejected (Joost: "a terrible idea"): it would not exercise
      the programs and costs hours. Instead a few, by hand (Joost: "less then 10").
      ➕ 2026-12-03, seven hand-picked programs (small stand-alone utilities; the pick list is private) run on the
      CF-3300 under Microsoft's 1.03 / 1.08 by [corpus_pick.py](../../probes/dos/corpus_pick.py), each against a
      baseline of our TINY.COM, so COMMAND.COM's own accesses drop out
      ([corpus_pick_20261203.out](../../evidence/corpus_pick_20261203.out): programs by number and hash only).
      Published only: a Z80 exerciser (`$0006`), an emulator check (`$0005`), a 60 Hz switch (`$FFE8`), a turbo switch
      (CALSLT, `$002D`, EXPTBL). Beyond the published surface -- **for Joost to decide per address**:
      - `$D606` + 3n: a memory manager reads the address word of every entry of MSXDOS.SYS's jump table from `$D606`
        up (and writes its own stack at `$DB8D`-`$DB94`, inside MSXDOS.SYS's area; also DOS-2 calls 6Bh / 6Ch);
      - `$D700`-`$D702`: a 40 KB program reads and writes these three kernel bytes (and passes HL = `$D702` to CALSLT);
      - `$F347`-`$F348`: read by both (disk-ROM work area; `$F341`-`$F344`, RAMAD0-3, read by the memory manager).
      A memory-mapper tool read nearly all memory and then looped through `$0100`: inconclusive.
      ⏸️ 2026-12-03, Joost: "decide later" -- whether our MSXDOS.SYS honours `$D606` + 3n (the jump table's layout),
      `$D700`-`$D702` and `$F347`-`$F348` stays open; nothing in the build is to rely on either answer until then.
      ➕ 2026-12-03, rulings (spec-plan.md): the corpus check becomes a **differential test** once our MSXDOS.SYS exists
      -- the same programs under ours and under Microsoft's, outcomes compared, the tracer only on divergent ones; each
      divergence judged by the three criteria (the program depends on it; it holds on every reference; it fits the
      budget), else documented as not supported. The code may start once only deferred rows are open.
      ➕ 2026-12-16, **M4's differential test**, the seven programs under Microsoft's pair and both ours on the CF-3300 and
      NMS 8250 ([corpus_diff.py](../../probes/dos/corpus_diff.py): ids from corpus_pick's output, outcomes only --
      [m4_corpus_20261216.out](../../evidence/m4_corpus_20261216.out)): four agree on both, a fifth but for when one
      picture caught a restart. Fixed: a function past the table (31h-FFh) now answers as Microsoft's, A = B = 0, DE and HL
      kept ([m4_fn6b_20261216.out](../../evidence/m4_fn6b_20261216.out)). **For Joost:** the memory manager
      (0396e87a00) runs on the CF-3300 but on the NMS 8250, under ours, loops calling function 00h after its 6Bh / 6Ch.
      ➕ 2026-12-16, measured ([m4_mm_20261216.out](../../evidence/m4_mm_20261216.out)): not a jump table (the "27
      entries" were a 3-byte-stride read across COMMAND.COM's cells; at most four jumps fit below `$D613`) and not the
      program's internals: it lowers the disk ROM's RAM and goes through BASIC's CALL SYSTEM; `$4030` then answers
      `$D7D8`, Microsoft's MSXDOS.SYS and COMMAND.COM move `$500` down (`$50A9` HL = `$D106`), ours fails its floor
      check and dies. A gap of ours in plain MSX-DOS behaviour: D-M4RELOC. The memory scanner (56a173e4c6) never returns under Microsoft's and returns under
      ours: it reads the kernel area's bytes, which are necessarily ours -- not supportable, documented.
      ➕ 2026-12-17, **the sweep** (Joost: "Sweep, then pick"): every distinct .COM of the corpus (227) under Microsoft's
      pair and both ours, CF-3300 and NMS 8250, typed with a bare Enter after ([corpus_diff.py](../../probes/dos/corpus_diff.py)
      CORPUS_ALL; [m4_sweep_20261217.out](../../evidence/m4_sweep_20261217.out)): 242 of 454 runs agree, none hang.
      Microsoft's pair against itself agrees on every differing one, so each difference is ours
      ([m4_sweep_self_20261217.out](../../evidence/m4_sweep_self_20261217.out)). 55 of the 212 (37 programs) depend on
      memory they never loaded: their outcome under Microsoft's changes when a program of ours fills `$0200`-`$BFFF` first
      ([m4_sweep_fill_20261217.out](../../evidence/m4_sweep_fill_20261217.out)) -- not supportable, as COPY's stale
      Write error. Found and fixed: a program's AF and IY at entry ([m4_entry_20261217.out](../../evidence/m4_entry_20261217.out)). Found, open: page 0's
      RDSLT / WRSLT / ENASLT leave BC, DE and F as Microsoft's do not, and programs reach them by RST 08h / 10h / 20h
      ([m4_rst_20261217.out](../../evidence/m4_rst_20261217.out)). After the entry fix 240 agree
      ([m4_sweep_entry_20261217.out](../../evidence/m4_sweep_entry_20261217.out)): 6 more, 8 fewer (2 leftover
      memory, 3 the slot entries' registers); the calls into `$0005` per command line on the 126 that differed
      ([m4_sweep_calls_20261217.out](../../evidence/m4_sweep_calls_20261217.out)); every recorded script again after
      the entry fix ([entry_regress_20261217.out](../../evidence/entry_regress_20261217.out)). Tools: corpus_diff's CORPUS_SELF / CORPUS_FILL, commandcom_probe's and
      args_probe's --subject, [corpus_trace.py](../../probes/dos/corpus_trace.py) (the tracer under both pairs).
      ➕ 2026-12-17, the slot entries' registers ([m4_slt_20261217.out](../../evidence/m4_slt_20261217.out),
      [m4_slt.sh](../../probes/dos/runs/m4_slt.sh)): Microsoft's RDSLT / WRSLT / ENASLT give back AF, BC, DE by one rule on
      the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 (rom-surface.md). Joost: match them if possible. An
      implementation of the rule (slfix / slpm, ENASLT rewritten) ends the resident part at `$DB93`, 95 bytes past
      CODEEND (`$DB34`, with the stack's 20-byte margin below SYSSTK), so it is not in. Joost 2026-12-17: not supported -- documented (rom-surface.md,
      program-environment.md); the published interface lets these entries change those registers.
      ➕ 2026-12-17, the other two of the sweep's eight broken by the entry fix, a81ca47f78 and f4013fdb11 (one program
      twice): it calls `$C500` at once under both pairs -- inside COMMAND.COM's part of the TPA, where a binary meant for
      BASIC expects another loaded routine. Microsoft's COMMAND.COM has code there that ends it quietly; ours has DIR's
      summary ([m4_c500_20261217.out](../../evidence/m4_c500_20261217.out); found with commandcom_probe's new ZB_HRD
      record, HRD / HJP). Nothing else at entry differs ([m4_alt_20261217.out](../../evidence/m4_alt_20261217.out)).
      Joost 2026-12-17: not supported, like the slot entries' registers -- it depends on COMMAND.COM's code at a fixed
      address. So the eight runs: two depend on leftover memory (028acc981c, a6ab2937e6), 9a606d001a calls RST 08h (the
      slot entries' registers), and these two call `$C500`: none left for ours to fix.
      ➕ 2026-12-17, **the first-move flag** (Joost: "these are not really .com files" -- "Add the flag"): corpus_diff
      now says per run where ours sees the program first leave its own memory (session_probe's ZB_FIRSTMOVE, ours only:
      interrupts skipped, code the program moved up itself counted as its own) and counts apart the differing runs whose
      first move goes into COMMAND.COM's part of the TPA or into page 0 at no published entry
      ([m4_fm_20261217.out](../../evidence/m4_fm_20261217.out)): 108 of the 214 differing runs, 59 programs --
      binaries not written for MSX-DOS, not supported (program-environment.md). The flag marks a suspect: 11 agreeing
      runs move there too (an overlay read in by BDOS is not seen as the program's own).
      ➕ 2026-12-18, **the pick** (Joost: "Pick programs"; [m4_pick_20261218.out](../../evidence/m4_pick_20261218.out)):
      the 51 differing programs that neither move into COMMAND.COM / page 0 first nor depend on leftover memory, run
      again with both sides' BDOS calls. Almost none makes a DOS call of its own under Microsoft's pair; the five that do
      were run alone: two agree alone, one differs only in timing (a reset), one returns through a word at `$D000`
      it never set (COMMAND.COM's memory: not supported), one is D-M4RELOC. No ten real MSX-DOS programs are left to
      script from this corpus: the pick ends here. Side finding: VERSION (0Ch) returns F = A8h under
      ours, 44h under Microsoft's, on the CF-3300 and the NMS 8250 ([m4_fn6f_20261218.out](../../evidence/m4_fn6f_20261218.out),
      [m4_fn6f.sh](../../probes/dos/runs/m4_fn6f.sh)); every register of a function past the table matches. Joost 2026-12-18: leave it documented
      (program-environment.md).
      ➕ 2026-12-18, **the differing programs again, and MSX2** (after the slot-routine fix; Joost: "Are you
      considering that some programs will be msx2 only?" -- "add the flag";
      [m4_resweep_20261218.out](../../evidence/m4_resweep_20261218.out)): the sweep's 126 differing programs on the
      CF-3300 and the NMS 8250: 52 runs agree, 200 differ. Against the latest December state 11 runs now agree (4 of
      them programs that do not go into COMMAND.COM's part first) and 2 differ (both go into COMMAND.COM's part, whose
      layout changed). The new MSX2 flag (session_probe ZB_MSX2: the program calls the sub-ROM, sets screen 5 or up,
      or writes the V9938's own ports; [m4_msx2flag_20261218.out](../../evidence/m4_msx2flag_20261218.out) checks it
      with a program of ours) marks 9 programs, on both machines alike; only 1 of the 24 that differ on the CF-3300
      alone is among them. MSX2-only programs are not why runs differ on the CF-3300.
      ✅ 2026-12-18, **closed** (Joost: "Yes"). The three addresses left "decide later" on 2026-12-03 are answered by
      measurement: `$D606` + 3n is no jump table but a 3-byte-stride read across COMMAND.COM's cells, its cause the
      move-down of D-M4RELOC (closed, a known limit); the 40 KB program that reads and writes `$D700`-`$D702` agrees under
      ours on the CF-3300 and the NMS 8250 ([m4_corpus_20261216.out](../../evidence/m4_corpus_20261216.out),
      5384b29126), so there is nothing to honour; `$F347`-`$F348` is the disk ROM's own work area, not MSXDOS.SYS's.
      M4 ends with the sweep's 126 differing programs at 52 of 252 runs agreeing
      ([m4_resweep_20261218.out](../../evidence/m4_resweep_20261218.out)); every difference is judged -- leftover memory,
      COMMAND.COM's part of the TPA or page 0 outside its entries, the slot entries' registers, VERSION's flags: not
      supported, documented (program-environment.md).
