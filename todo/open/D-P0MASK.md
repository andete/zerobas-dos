- [ ] **MASK THE REFERENCE'S CODE IN RAM BEFORE ANY CAPTURE (D-P0MASK, 2026-12-03).**
      🎚️ TIER 1 — a precondition: no RAM capture of a DOS session may run before it.
      The resident kernel (`$D606`-`$DD0E` on the CF-3300) and COMMAND.COM's image are Microsoft code in RAM. The probe
      library must replace those ranges with a hash in every capture, and compare the two DOS files on a disk image by
      hash only, so masking does not depend on discipline. The kernel's range is measured, not assumed: it follows
      `$0006` and the disk ROM's work area, and differs per ROM and machine.
      ➡️ Acceptance: a capture helper that refuses an unmasked read of the ranges, with a control that shows it refusing.
      See [spec-plan.md](../../docs/spec-plan.md), "Clean-room hazards".
