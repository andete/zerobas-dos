- [x] **MSX-DOS 2, PHASE 6: OTHER PEOPLE'S PROGRAMS UNDER OUR MSXDOS2.SYS AND COMMAND2.COM (D-DOS2PROG).**
      🎚️ TIER 2 — Joost 2026-12-26: "Start phase 6" ([dos2-plan.md](../../docs/dos2-plan.md)). Filed 2026-12-26. To do:
      (1) every distinct .COM program of the corpus, under the original pair twice and under ours; (2) the corpus's
      MSX-DOS 2 disks started whole; (3) each difference traced: ours fixed, or documented; (4) the pages. Real hardware
      and the release have items of their own. Outcomes and ids only, by the corpus rules of 2026-12-03.
      📌 2026-12-26, first findings, fixed: (a) MSXDOS2.SYS stayed at `$DB00` or refused to start when a resident program
      had lowered `$F349`: it now goes where the original goes ([dos2low](../../evidence/dos2low_20261227.out)); (b) every
      `$0005` call clears LOAD_FLAG `$0037`: one corpus program goes by it ([dos2flag](../../evidence/dos2flag_20261227.out));
      (c) SET's order after an inner shell ([d2_envorder](../../tests/recorded2/d2_envorder.json)); (d) the six bytes at
      `($0006)` - 6. The disks started whole: [dos2disks](../../evidence/dos2disks_20261227.out).
      ✅ 2026-12-27, closed: the final sweep of all 234 programs, alone and with the disks they came from
      ([dos2prog](../../evidence/dos2prog_20261227.out)): 18 differ somewhere, 15 explained by the program itself, three not:
      55aeb6f9b2 (a call into the disk ROM that does not come back), and 20d618378f and fba37f9013 with their own disks.
