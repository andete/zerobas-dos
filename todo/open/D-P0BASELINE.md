- [ ] **THE SWAP MATRIX'S REFERENCE TRANSCRIPTS (D-P0BASELINE).**
      🎚️ TIER 2 — Phase 0, measurement 4. Needs D-P0MASK.
      The Microsoft-file configurations (MS MSXDOS.SYS + MS COMMAND.COM) on each disk ROM and machine, through the DOS
      session harness in [probes/dos/](../../probes/dos/), stored as the reference every later rule is checked
      against.
      ➕ 2026-12-13, as recorded answers (after zerobas's D-TESTSTRATEGY; [dev-workflow.md](../../docs/dev-workflow.md),
      "Test strategy"): `session_probe.py --record / --verify`, `tests/recorded/<script>.json`, 19 session scripts on
      the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 ([recorded.sh](../../probes/dos/runs/recorded.sh)); the GitHub CI
      job runs `make check` and will replay them against our files.

