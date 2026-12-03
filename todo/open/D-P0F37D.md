- [ ] **WHAT THE DISK ROM'S OWN $F37D ANSWERS WITH NO MSXDOS.SYS LOADED (D-P0F37D, decides contract B).**
      🎚️ TIER 1 — Phase 0, measurement 1.
      Boot a data disk into BASIC, so no MSXDOS.SYS is loaded, and call the ROM's `$F37D` for every MSX-DOS 1 function,
      including `$0A` line input and console I/O, with RAM in pages 0 and 1 as a DOS program would have it. On the
      CF-3300, the VG-8020 + NMS 1200, zerobas's ROM ([pins/zerobas.pin](../../pins/zerobas.pin)) and an MSX2 DOS 1 ROM.
      If it answers everything, MSXDOS.SYS can stand on published entries alone. Joost decides contract B on the result.
      A difference on zerobas's ROM is reported to zerobas.
