- [x] **MSX-DOS 2, PHASE 4: OUR COMMAND2.COM (D-DOS2CMD).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 4" ([dos2-plan.md](../../docs/dos2-plan.md)). Follows 2.31. Filed
      2026-12-26. To do: (1) record the original's system calls (ruling of 2026-12-26) and the odd cases the phase 2
      sessions leave open (`d2_odd1`-`d2_odd6`); (2) write `src/command2`: a resident part that loads programs and
      comes back, a transient part with the prompt, commands, batch files, environment, redirection and pipes; (3) every
      session agrees with ours in the original's place, but for our own copyright line, on the original MSXDOS2.SYS and
      on ours; (4) what a program finds at its start, nested shells, reload after a large program; (5) speed; (6) the pages.
      ✅ DONE 2026-12-26 ([command2-build.md](../../docs/command2-build.md)): 12672 bytes; 109 of 109 sessions agree on the
      original MSXDOS2.SYS and on ours; a program finds the same; as fast as the original. On purpose different: CONCAT's
      name for a wildcard target, 17 shells deep instead of 23. Not compared: what the pages list under Open.
