- [ ] **PROVENANCE CHECK ON ZEROBAS'S KERNEL ABI SPEC BEFORE CONTRACT B RELIES ON IT (D-KABIPROV).**
      🎚️ TIER 2 — only if contract B uses the de-facto kernel entries.
      zerobas's `disk/docs/spec-diskrom-kernel.md` records reference caller PCs and call chains through the ROM (§1.3).
      A paper-trail audit ([clean-room-audit.md](../../docs/clean-room-audit.md)) of the entries contract B would use,
      before our MSXDOS.SYS is built on them.
