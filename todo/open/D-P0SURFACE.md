- [ ] **INVENTORY OF CONTRACTS A-D: EVERY CELL AND ENTRY, [P] OR [A] (D-P0SURFACE).**
      🎚️ TIER 1 — Phase 0, measurement 2.
      Page 0, the `$F368` table, the registers and memory at MSXDOS.SYS's entry and at a .COM program's entry, the
      warm-boot paths, how COMMAND.COM is loaded and reloaded, the cold/warm flag (`$F340`). Each item marked published
      `[P]` (with its source) or to be measured `[A]`. The count is the size of the MSXDOS.SYS spec.
      ➕ 2026-12-03, from D-ABSCODE: on the CF-3300, after the disk ROM's DOS boot, the ROM's `$F37D` needs something
      Microsoft's MSXDOS.SYS does at its start (absolute sectors hang without it; [phase0-f37d.md](../../docs/phase0-f37d.md)
      rule 18). Include MSXDOS.SYS's calls into the ROM during its start (call targets + registers, callseq-style, never
      a PC inside the reference) in this inventory.
