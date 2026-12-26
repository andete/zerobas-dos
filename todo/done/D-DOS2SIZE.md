- [x] **MSX-DOS 2, PHASE 1: SIZE IT -- HOW MSXDOS2.SYS IS STARTED AND WHAT IT ASKS OF THE KERNEL (D-DOS2SIZE).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 1". The plan: [dos2-plan.md](../../docs/dos2-plan.md). Ours will be
      MSXDOS2.SYS and COMMAND2.COM, following 2.30 + 2.31; the kernel ROM is zerobas's, later. Filed 2026-12-26.
      To do: (1) the capture guard for DOS 2 (mapper segments; the published cells) before any memory is read; (2) the
      start: registers, page 0 and the mapper state MSXDOS2.SYS is entered with; (3) which kernel entries it uses, with
      their registers, at start and per function; (4) the same on kernels 2.20, 2.30 and 2.31. Ends with a go / no-go.
      Done 2026-12-26: **go.** ([dos2.md](../../docs/interface/dos2.md); [dos2in](../../evidence/dos2in_20261226.out),
      [dos2pub](../../evidence/dos2pub_20261226.out); [dos2size.sh](../../probes/dos/runs/dos2size.sh)): the start is the same on
      the three kernels but for a few addresses, and a stand-in on published entries alone runs the original COMMAND2.COM.
      The entries Microsoft's file uses itself (3) were not recorded: not needed. Open rows are on the page.
