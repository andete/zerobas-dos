- [ ] **`%0` IN AUTOEXEC.BAT IS EMPTY UNDER MICROSOFT'S FILES, OURS GIVES THE NAME (D-AUTOEXEC0, 2026-12-28).**
      🎚️ TIER 3 — a small difference in COMMAND.COM.
      Found in the docs pass, by the first recorded AUTOEXEC.BAT session (`cmd_autoexec`): in `REM auto [%0] [%1]` at a
      cold start COMMAND.COM 1.11 shows `[] []` on all four machines and on C-BIOS 0.35, ours `[AUTOEXEC] []`
      (evidence/cmd_autoexec_20261228.out). Everything else in the session agrees; the calls differ only by the order
      that follows from the empty word. Not in release 1.1's list of limits. Fix: start AUTOEXEC.BAT with an empty
      command word in the batch arguments (`BARGS`), then add `cmd_autoexec` to `tests/recorded_cb/ci_scripts.txt`.
