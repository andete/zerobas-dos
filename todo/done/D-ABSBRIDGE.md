- [x] **WHAT DOES MICROSOFT'S MSXDOS.SYS BRIDGE FOR PAGE-0 SECTOR BUFFERS ON THE NMS 8250? (D-ABSBRIDGE, 2026-12-03).**
      🎚️ TIER 4 — only matters if a page-3 bounce buffer for `$2F` / `$30` is not accepted.
      From our published-services DOS environment the NMS 8250's (and NMS 1200's) `$F37D` fails on absolute sectors
      with the buffer in page 0; under Microsoft's MSX-DOS the same works ([phase0-f37d.md](../../docs/phase0-f37d.md)
      rules 6, 7). Candidate to measure: a work-area cell MSXDOS.SYS's boot sets that changes the ROM's transfer path
      (compare the published-cell readable work area, and zerobas's documented DOS-only cells, between a Disk-BASIC boot
      and an MSX-DOS boot, black-box).
      ✅ **MEASURED 2026-12-03** ([phase0-f37d.md](../../docs/phase0-f37d.md) rules 11-15): not Microsoft's page-0
      routines. NMS 8250: the disk ROM's DOS-boot state is the bridge (our stand-in MSXDOS.SYS works). CF-3300: a
      page-0 WRABS needs state Microsoft's MSXDOS.SYS sets at its start (our stand-in hangs, reaching no page-0 entry);
      pinning that cell needs reads in the masked disk-ROM work area. A page-3 buffer works everywhere.
