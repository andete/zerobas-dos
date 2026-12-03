- [x] **PROVENANCE CHECK ON ZEROBAS'S KERNEL ABI SPEC BEFORE CONTRACT B RELIES ON IT (D-KABIPROV).**
      🎚️ TIER 2 — only if contract B uses the de-facto kernel entries.
      zerobas's `disk/docs/spec-diskrom-kernel.md` records reference caller PCs and call chains through the ROM (§1.3).
      A paper-trail audit ([clean-room-audit.md](../../docs/clean-room-audit.md)) of the entries contract B would use,
      before our MSXDOS.SYS is built on them.
      ✅ **CLOSED 2026-12-03, not needed.** Contract B was decided on our own measurements (spec-plan.md rulings:
      "zerobas's spec is not the source; zerobas's ROM is one more ROM in the matrix"), so nothing here relies on
      zerobas's kernel-ABI document. zerobas's ROM is measured instead, like the references: the start-call probe on a
      machine built from its pushed commit 91afb407d ([startcall_zb_20261203.out](../../scratchpad/startcall_zb_20261203.out))
      matches on `$4030`, `$50A9`, FOPEN, `$F368` / `$F36B` and the published functions, and differs on `$5604`, `$402D`
      and ALLOC's IX (drive B) / IY; reported to zerobas's inbox.
