- [x] **MASK THE REFERENCE'S CODE IN RAM BEFORE ANY CAPTURE (D-P0MASK, 2026-12-03).**
      🎚️ TIER 1 — a precondition: no RAM capture of a DOS session may run before it.
      The resident kernel (`$D606`-`$DD0E` on the CF-3300) and COMMAND.COM's image are Microsoft code in RAM. The probe
      library must replace those ranges with a hash in every capture, and compare the two DOS files on a disk image by
      hash only, so masking does not depend on discipline. The kernel's range is measured, not assumed: it follows
      `$0006` and the disk ROM's work area, and differs per ROM and machine.
      ➡️ Acceptance: a capture helper that refuses an unmasked read of the ranges, with a control that shows it refusing.
      See [spec-plan.md](../../docs/spec-plan.md), "Clean-room hazards".
      ✅ **DONE 2026-12-03.** [capture.tcl](../../probes/lib/capture.tcl) is the only road from memory to a probe's
      output: a byte is returned only when [dos_capture.py](../../probes/lib/dos_capture.py)'s READABLE names it
      (page-0 `$0006`-`$0007`, the FCBs and DMA, the work area from `$F3AE`; MSX2 Technical Handbook ch.3 and
      appendix 4) or the probe declares it its own. CODE (RDPRIM/WRPRIM/CLPRIM, USRTAB, hooks, the expansion-BIOS
      program) is masked always; a page showing a ROM is not read at all; masked RAM leaves only as salted hashes of
      whole 256-byte blocks (none under 16 masked bytes). The kernel range needs no measuring for this: everything
      from `$0100` to `$F3AD` that a probe does not own is masked, so `$0006` moving cannot unmask anything.
      Disk images go through `disk_contents` (BPB, directory, SHA-256 per file; bytes only for the probe's own files,
      never MSXDOS.SYS / COMMAND.COM) and `image_diff` (counts per region, never bytes).
      Evidence: [test_capture.py](../../tools/test_capture.py), 8 checks each with a control that fails as it must
      (`make capture-test`); [capture_live.py](../../probes/dos/capture_live.py) in openMSX on C-BIOS_MSX1_EU, 7/7 and
      the segment map as predicted ([run](../../scratchpad/capture_live_20261203.out)); `make capture-check` fails any
      other raw read (3 copied files pinned in [capture-allow.txt](../../tools/capture-allow.txt)). The session harness
      [disk_probe_dossession.py](../../probes/dos/disk_probe_dossession.py) now reads through it.
