- [x] **WHAT THE DISK ROM'S OWN $F37D ANSWERS WITH NO MSXDOS.SYS LOADED (D-P0F37D, decides contract B).**
      🎚️ TIER 1 — Phase 0, measurement 1.
      Boot a data disk into BASIC, so no MSXDOS.SYS is loaded, and call the ROM's `$F37D` for every MSX-DOS 1 function,
      including `$0A` line input and console I/O, with RAM in pages 0 and 1 as a DOS program would have it. On the
      CF-3300, the VG-8020 + NMS 1200, zerobas's ROM ([pins/zerobas.pin](../../pins/zerobas.pin)) and an MSX2 DOS 1 ROM.
      If it answers everything, MSXDOS.SYS can stand on published entries alone. Joost decides contract B on the result.
      A difference on zerobas's ROM is reported to zerobas.
      ✅ **MEASURED 2026-12-03** ([phase0-f37d.md](../../docs/phase0-f37d.md)): from a DOS environment the ROM's `$F37D`
      first reaches CALLF (`$0030`) on all four ROMs; with our CALLF, CALSLT, ENASLT and `$0038` → BIOS in page 0 (all
      published) every MSX-DOS 1 function answers as from BASIC on the CF-3300 and zerobas's ROM. On the VG-8020 +
      NMS 1200 and the NMS 8250, absolute sector I/O with the buffer in page 0 hangs; in page 3 it works (D-P0ABSBUF).
      Contract B is now Joost's decision, on that page's options table.
