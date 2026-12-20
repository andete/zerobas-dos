- [x] **THE REGISTERS A BDOS CALL RETURNS, AND HL AT A PROGRAM'S ENTRY, AS MICROSOFT'S (D-BDOSREGS).**
      🎚️ TIER 2 — zerobas's report 2026-12-20 (its D-DOSCIBDOS, blocked on it): on zerobas-dos 1.0, B C D E (and
      HL, IX, IY in some rows) after a BDOS call follow the disk ROM, where Microsoft's MSXDOS.SYS gives the same on
      the CF-3300 and on zerobas's ROM; and five of its COMMAND.COM rows differ by machine. Filed 2026-12-20.
      Measured ([bregs_20261220.out](../../evidence/bregs_20261220.out), [bregs.asm](../../probes/dos/bregs.asm),
      [bregs.sh](../../probes/dos/runs/bregs.sh); program-environment.md, "Registers after a function"): after an FCB
      function Microsoft's gives BC = 0, HL = 0, A (while `$F306` is set) and DE = the FCB + 32 / 33 / 36 / 37 / 15 by
      function; IX and IY are the ROM's under either pair. At a program's entry COMMAND.COM 1.11 gives HL = `$5800`
      (1.08 and ours: `$0000`). The memory past a program's file differs between the two COMMAND.COMs, the same on
      all three machines under each (leftover memory: not supported). Found on the way: C-BIOS 0.35 with Microsoft's
      MSXDOS.SYS stops after RDSEQ / FSIZE on a file of ours (zerobas's ROM; ours runs).
      Joost 2026-12-20: fix HL at entry; match the FCB registers if room can be found, else not supported.
      Done: our FCB functions return in Microsoft's order -- copy back, then the HL rule -- so BC and HL are
      Microsoft's and DE = the FCB + 37 on every ROM (3 bytes smaller); DE's per-function n (~25 bytes, 2 free) not
      matched. Our COMMAND.COM starts a program with HL = B, A = `$5800`.
      ➕ 2026-12-20, also into the ROM with AF = `$0044` (`xor a` after `$F306` is set): a handler that sets no A
      gives back Microsoft's (SETDTA), so a program started by Microsoft's COMMAND.COM on our MSXDOS.SYS gets AF =
      `$0044`, as under Microsoft's pair (was `$0108`). Every recorded script agrees, the registers as above
      ([regs101_20261220.out](../../evidence/regs101_20261220.out), [regs101.sh](../../probes/dos/runs/regs101.sh)).
      Not matched: DE's n, SETRND's A (Microsoft enters each FCB function with its own A). Closed.
