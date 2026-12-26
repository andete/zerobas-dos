- [x] **MSX-DOS 2, PHASE 2: RECORD EVERY COMMAND UNDER THE ORIGINAL FILES (D-DOS2REC).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 2". The acceptance bar for our MSXDOS2.SYS and COMMAND2.COM
      ([dos2-plan.md](../../docs/dos2-plan.md)). Filed 2026-12-26. To do: (1) a session recorder for DOS 2; (2) a script for each
      command and each of the six separate programs, on kernels 2.20, 2.30 and 2.31; (3) the recordings repeat, and a
      control differs; (4) a page for every command.
      Done 2026-12-26: [session2_probe.py](../../probes/dos/session2_probe.py), 28 scripts, 82 runs, all repeat; the 2.20 pair
      differs in 9 of 9 ([dos2rec_20261226.out](../../evidence/dos2rec_20261226.out)); the pages:
      [docs/command2](../../docs/command2/README.md), each with its open points. COMMAND2.COM's calls into MSXDOS2.SYS are not
      recorded: no ruling names them. Not measured, for phase 5: CHKDSK and FIXDISK on damaged or DOS 1 disks.
