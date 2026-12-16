- [ ] **NINE RECORDED SCRIPTS DIFFER ON C-BIOS 0.34'S DISK MACHINE WITH BOTH OUR FILES (D-M3CBIOS).**
      🎚️ TIER 2 — M3 ([build-design.md](../../docs/build-design.md) 5). Filed 2026-12-16.
      Microsoft's answers on C-BIOS 0.34 (zerobas's disk ROM) are recorded ([tests/recorded_cb/](../../tests/recorded_cb/),
      [recorded_cb.sh](../../probes/dos/runs/recorded_cb.sh)); our two files agree on 13 of 22 scripts there, which CI replays
      ([ci_scripts.txt](../../tests/recorded_cb/ci_scripts.txt)). The other nine
      ([m3_cbios_judge_20261216.out](../../scratchpad/m3_cbios_judge_20261216.out)):
      **zerobas's side, the disk-error handler** -- session_errors, cmd_open_wp, cmd_progenv: zerobas calls DISKVE's
      handler with its BIOS window open (page 0 on the main ROM; the references: every page RAM), and its console
      bodies save `$A8` in one cell (PG_SV_A8, br_mainin / pg0_mainrom_out). Our handler prints through the ROM's
      CONOUT / CONIN (as Microsoft's handler's crossings show: BREAKX, CHSNS, CHPUT per character, the ROM's held key --
      [m3_handler_20261216.out](../../scratchpad/m3_handler_20261216.out)), so the nested call overwrites the cell and Retry
      never comes back. Printing through the BIOS instead fixed C-BIOS but broke the held key on the references
      (session_errors: typed-ahead keys), so it was not kept. Reported to zerobas's inbox 2026-12-16: a re-entrant save,
      or the handler called outside the window.
      **zerobas's side, SFIRST's DTA drive byte** -- cmd_reload_drive: with B> current, SFIRST for an FCB naming drive A
      leaves 2 (B) at the DTA's first byte on zerobas's ROM, 1 on the CF-3300's; Microsoft's COMMAND.COM FOPENs that DTA
      entry to run a program, so the C-BIOS recording asks for drive B at A:TINY (the references never do). Ours FOPENs
      the FCB it searched with, as every Microsoft ROM behaves: kept. Halves: M1 asks as recorded, M2 not
      ([m3_reload_drive_20261216.out](../../scratchpad/m3_reload_drive_20261216.out)). Reported to zerobas's inbox
      2026-12-16. **To look into:** the timings: cmd_copy (a typed-ahead key COPY CON leaves, and C6.TXT dated 0 under
      Microsoft's), cmd_more (Ctrl-C's BREAK), cmd_open_misc (a stream split), session_ctrl (one BUFIN fewer); cmd_drive is
      COPY's stale Write error (COPY.md), as on the references.
