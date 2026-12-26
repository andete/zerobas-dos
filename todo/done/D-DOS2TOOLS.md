- [x] **MSX-DOS 2, PHASE 5: OUR XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK AND UNDEL (D-DOS2TOOLS).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 5" ([dos2-plan.md](../../docs/dos2-plan.md)). Follows the programs of the 2.31
      set. Filed 2026-12-26. To do: (1) record what phase 2 left open: CHKDSK and `/F` on damaged disks, FIXDISK on DOS 1
      disks, UNDEL after other disk work, DISKCOPY on one drive, XCOPY's odd forms; (2) write `src/tools2`; (3) every
      session agrees with ours in the original's place, disks included; (4) damaged disks beyond the recorded ones: ours
      never makes one worse, and writes nothing without `/F`; (5) the pages. **The programs' own system calls are not recorded**: the
      ruling of 2026-12-26 names COMMAND2.COM only.
      ✅ DONE 2026-12-26 ([tools2-build.md](../../docs/tools2-build.md)): 500 to 3991 bytes each; 156 of 156 sessions agree on
      the original system files and on ours; 192 random disks good, judged without the original as well. Different on purpose:
      what utilities.md lists under **Ours**. Not tried: hard disks, real hardware.
