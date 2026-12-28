- [x] **The reference transcripts of Microsoft's files (D-P0BASELINE).**
      🎚️ TIER 2 — Phase 0, measurement 4. Needs D-P0MASK.
      The Microsoft-file configurations (MS MSXDOS.SYS + MS COMMAND.COM) on each disk ROM and machine, through the DOS
      session harness in [probes/dos/](../../probes/dos/), stored as the reference every later rule is checked
      against.
      ➕ 2026-12-13, as recorded answers (after zerobas's D-TESTSTRATEGY; [dev-workflow.md](../../docs/dev-workflow.md),
      "Test strategy"): `session_probe.py --record / --verify`, `tests/recorded/<script>.json`, 19 session scripts on
      the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 ([recorded.sh](../../probes/dos/runs/recorded.sh)); the GitHub CI
      job runs `make check` and will replay them against our files.

      ✅ 2026-12-16 (docs review): done. 24 scripts recorded under Microsoft's files on the CF-3300, the VG-8020 +
      HBD-F1, the NMS 8250 and the NMS 8255 ([tests/recorded/](../../tests/recorded/)), 22 on C-BIOS 0.34's disk
      machine ([tests/recorded_cb/](../../tests/recorded_cb/)); `recorded.sh verify` replays them, and both halves of
      the swap matrix and both-ours are judged against them (build-design.md §5). What still differs is in
      D-M3CBIOS and the README.
