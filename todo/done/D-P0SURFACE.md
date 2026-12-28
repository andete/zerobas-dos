- [x] **Inventory of every cell and entry that programs, the ROM and the two files share (D-P0SURFACE).**
      🎚️ TIER 1 — Phase 0, measurement 2.
      Page 0, the `$F368` table, the registers and memory at MSXDOS.SYS's entry and at a .COM program's entry, the
      warm-boot paths, how COMMAND.COM is loaded and reloaded, the cold/warm flag (`$F340`). Each item marked published
      `[P]` (with its source) or to be measured `[A]`. The count is the size of the MSXDOS.SYS spec.
      ➕ 2026-12-03, from D-ABSCODE: on the CF-3300, after the disk ROM's DOS boot, the ROM's `$F37D` needs something
      Microsoft's MSXDOS.SYS does at its start (absolute sectors hang without it; [phase0-f37d.md](../../docs/phase0-f37d.md)
      rule 18). Include MSXDOS.SYS's calls into the ROM during its start (call targets + registers, callseq-style, never
      a PC inside the reference) in this inventory.
      ➕ 2026-12-03, contract A measured ([phase0-surface.md](../../docs/phase0-surface.md)): MSXDOS.SYS entered at
      `$0100`, the whole file loaded (6.5 KB tried), BC = HL = its length, IX = a DPB, IY = `$C0AB`, SP = `$F51F`,
      interrupts off, page 1 = the disk ROM; RDSLT, `$F37D` and `$0005` already work at entry (CF-3300, HBD-F1,
      NMS 8250). zerobas enters ours but resets on its first call (reported to zerobas). Published parts of C and D
      inventoried. Still open: MSXDOS.SYS's own start (needs a ruling), warm boot, Ctrl-C, the COMMAND.COM reload.
      ➕ 2026-12-03 (ruling: Microsoft's calls into the ROMs are an external interface): MSXDOS.SYS's start calls the
      same unpublished disk-ROM entries ($4030, $5454, $50A9, $4462, $5604, $47B2, $402D) plus DSKCHG / DSKIO, with the
      same registers, on the CF-3300, HBD-F1 and NMS 8250. Calling $4030 + $50A9 does not fix the CF-3300 (rule 18).
      ➕ 2026-12-03, contract D measured ([phase0-surface.md](../../docs/phase0-surface.md)): COMMAND.COM calls only
      $0005; after a command's RET MSXDOS.SYS checks $C300-$D345 and enters COMMAND.COM at $C300, or reloads it and
      enters at $0100; COMMAND.COM writes MSXDOS.SYS cells $D613-$D63B / $DBFE-$DBFF and uses $F23B, $F30E, $F338.
      Same on CF-3300, HBD-F1, NMS 8250. Next: those cells' meanings; Ctrl-C; a .COM program's entry state.
      ➕ 2026-12-03, the cells' meanings by their effect (our bytes written in, no value read): $D613/14 checksum start,
      $D615/16 length, $D617/18 checksum, $D619 batch active, $F23B printer echo; confirmed on HBD-F1 and NMS 8250.
      Open: $D61A, $D62F-$D63B, $DBFE-$DBFF, $F30E (DIR's date format?), $F338, how $C300 is chosen as re-entry.
      ✅ **DONE 2026-12-03.** The inventory is the reader pages in [docs/interface/](../../docs/interface/README.md):
      boot-in (A), the ROM surface (B: `$F37D`, the de-facto entries, what each start call does, the disk ROM's RAM
      under DOS), the program environment (C: entry state, page 0, FCBs, the 37-byte FCB copy-back, Ctrl-C and disk
      errors per function, `$F37D` inside DOS), the shell (D: the checksum registration, re-entry, reload from the
      default drive, `$D61A` the warm flag, `$F338` the clock flag), with an address map; per-row state in
      [spec-completeness.md](../../docs/spec-completeness.md). Corrections on the way: `$0005` is NOT set up at
      MSXDOS.SYS's entry (the first run's answer was HL left by `$F37D`). Left open on the pages, none blocking the
      build: FDEL's de-facto entry (reachable through `$F37D`), the disk ROM's RAM below drive B's FAT buffer (looks
      like its code, not examined), R after a program's own disk error.
