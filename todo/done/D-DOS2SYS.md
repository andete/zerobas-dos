- [x] **MSX-DOS 2, PHASE 3: OUR MSXDOS2.SYS, UNDER THE ORIGINAL COMMAND2.COM (D-DOS2SYS).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 3" ([dos2-plan.md](../../docs/dos2-plan.md)). Follows 2.30. Filed
      2026-12-26. To do: (1) measure what the shell is given and what happens when it ends (contract D); (2) write
      `src/msxdos2` on the kernel's published entries; (3) every phase 2 session agrees with ours in the original's place, but
      for our own copyright line; (4) the same program calls answered alike: parameters and stack in page 1, registers,
      abort and disk-error routines, the BIOS table; (5) speed against the original; (6) the pages.
      **DONE 2026-12-26**: `make dos2`, 2273 bytes, on published kernel entries only. All 88 sessions agree with ours in
      the original's place; 786 calls, 98 starts and ends of a shell and 56 records of own error routines and the BIOS
      table are the same ([dos2-build.md](../../docs/dos2-build.md), [dos2.md](../../docs/interface/dos2.md)). Found on the way: `$0037`
      tells COMMAND2.COM whether it was loaded or runs again. Open: a machine with less memory, real hardware (that page).
