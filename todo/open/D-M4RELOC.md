- [ ] **MSX-DOS MOVES DOWN WHEN THE DISK ROM'S RAM STARTS LOWER; OURS IS FIXED AT `$D606` (D-M4RELOC).**
      🎚️ TIER 1 — compatibility, real hardware ([build-design.md](../../docs/build-design.md) 3.1). Filed 2026-12-16.
      Found by M4: a corpus memory manager (0396e87a00, NMS 8250) lowers the disk ROM's RAM, goes to BASIC and comes
      back by CALL SYSTEM. `$4030` then answers `$D7D8` (below our `$DC80`); Microsoft's start calls `$50A9` with
      HL = `$D106`, DE = `$D780` (`$500` lower), and COMMAND.COM runs `$500` lower (SP `$D029`, IY `$D75B`, BUFIN
      `$CE56`) and works. Ours takes the start's `nomem` path, whose message goes through the ROM while the ROM's RAM
      overlaps our resident part: it ends in our warm boot on a foreign stack, our resident part is overwritten, and
      function 00h loops ([m4_mm_20261216.out](../../scratchpad/m4_mm_20261216.out)). BASIC's CLEAR does not move MSX-DOS
      ([m4_reloc_20261216.out](../../scratchpad/m4_reloc_20261216.out)). zerobas measured the disk ROMs lowering the
      `$4030` value by exactly N for a cartridge that claims N bytes before them (zerobas D-DISKROMHOST step 4(d)): so a
      plain boot with such a cartridge (beyond ~`$8E` bytes) should move it too -- on real machines, not only here.
      Open, in order:
      1. ✅ 2026-12-16, the placement rule ([m4_claim_20261216.out](../../scratchpad/m4_claim_20261216.out), a
         cartridge of ours claiming N = 0-473 bytes at power-on, CF-3300 and NMS 8250): the end is the highest `$xx80`
         not above `$4030`'s answer (at most `$DC80`); base and COMMAND.COM move by the same whole pages. A claim of
         143 bytes (CF-3300) / 138 (NMS 8250) moves it at boot -- ours then stops at nomem. `$F34B` written alone does
         not move it ([m4_floor_20261216.out](../../scratchpad/m4_floor_20261216.out)).
      2. Decide with Joost: follow it (our MSXDOS.SYS relocated by whole pages at its start; our COMMAND.COM's cells,
         stack and resident part relative to `($0006)` as Microsoft's are), or document it as a limit.
      3. At least: `nomem` must stop with its message without the ROM's console (it runs inside the ROM's RAM).
