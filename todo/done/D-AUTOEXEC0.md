- [x] **`%0` in AUTOEXEC.BAT is empty, as Microsoft's (D-AUTOEXEC0).**
      🎚️ TIER 3 — a small difference in COMMAND.COM.
      Found in the docs pass, by the first recorded AUTOEXEC.BAT session (`cmd_autoexec`): in `REM auto [%0] [%1]` at a
      cold start COMMAND.COM 1.11 shows `[] []` on all four machines and on C-BIOS 0.35, ours `[AUTOEXEC] []`
      (evidence/cmd_autoexec_20261228.out). Everything else in the session agrees; the calls differ only by the order
      that follows from the empty word. Not in release 1.1's list of limits. Fix: start AUTOEXEC.BAT with an empty
      command word in the batch arguments (`BARGS`), then add `cmd_autoexec` to `tests/recorded_cb/ci_scripts.txt`.
      **Done 2026-12-28:** the loader starts AUTOEXEC.BAT with an empty line as its arguments (command.asm, `t_autoe`); all recorded
      scripts agree (evidence/cmd_autoexec_fixed_20261228.out), and CI replays `cmd_autoexec`. Release 1.1 still gives the name.
