- [ ] **MSX-DOS 2, PHASE 1: SIZE IT -- HOW MSXDOS2.SYS IS STARTED AND WHAT IT ASKS OF THE KERNEL (D-DOS2SIZE).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 1". The plan: [dos2-plan.md](../../docs/dos2-plan.md). Ours will be
      MSXDOS2.SYS and COMMAND2.COM, following 2.30 + 2.31; the kernel ROM is zerobas's, later. Filed 2026-12-26.
      To do: (1) the capture guard for DOS 2 (mapper segments; the published cells) before any memory is read; (2) the
      start: registers, page 0 and the mapper state MSXDOS2.SYS is entered with; (3) which kernel entries it uses, with
      their registers, at start and per function; (4) the same on kernels 2.20, 2.30 and 2.31. Ends with a go / no-go.
