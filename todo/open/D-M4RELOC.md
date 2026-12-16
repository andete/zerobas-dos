- [ ] **MSX-DOS MOVES DOWN WHEN THE DISK ROM'S RAM STARTS LOWER; OURS NOW MOVES TOO (D-M4RELOC).**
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
      1b. ✅ 2026-12-16, COMMAND.COM's side ([m4_cmdplace_20261216.out](../../scratchpad/m4_cmdplace_20261216.out),
         commandcom_probe --claim, shifts of one and two pages, CF-3300 and NMS 8250): every cell, its resident part,
         the warm boot's entry and its entry SP move by the same whole pages: all `($0006)` + a fixed offset.
      2. ✅ Decided with Joost 2026-12-16: follow it: our MSXDOS.SYS relocated by whole pages at its start; our COMMAND.COM's cells,
         stack and resident part relative to `($0006)` as Microsoft's are.
      3. ✅ 2026-12-16, built: both files relocate by whole pages ([reloc.py](../../tools/reloc.py), build-design 2,
         3.2, 4). The claim cartridge: ours places itself as Microsoft's at all 26 claims and reaches the prompt
         ([m4_reloc_ours_20261216.out](../../scratchpad/m4_reloc_ours_20261216.out)); the corpus memory manager runs
         the same under both pairs, COMMAND.COM coming back warm after the move (ours carries its cells)
         ([m4_mmafter_20261216.out](../../scratchpad/m4_mmafter_20261216.out)); unmoved, the recorded set and the
         C-BIOS replay as before ([m4_reloc_set_20261216.out](../../scratchpad/m4_reloc_set_20261216.out),
         [m4_reloc_cb_20261216.out](../../scratchpad/m4_reloc_cb_20261216.out)); moved one page, the recorded set as
         unmoved but for the cartridge's own 200 bytes in BASIC's "Bytes free", cmd_copy2's partial copy 256 bytes
         shorter -- as Microsoft's pair moved, same size and contents -- and the item below
         ([m4_movedset_20261216.out](../../scratchpad/m4_movedset_20261216.out)).
      4. ✅ 2026-12-16, session_errors on the CF-3300, both ours moved (a timeout at step 12): not ours. The step typed
         "DIR SDR.TXT" into the disk-error question asked again after the Ignore (D a wrong key, I the Ignore), the rest
         ahead into a listing whose disk reads keep interrupts off up to 221 ms -- under every pair; which key fell into
         such a gap was timing alone, under ours moved the Enter
         ([m4_keyloss_20261216.out](../../scratchpad/m4_keyloss_20261216.out)). The script now answers by keys (K:D,
         K:I, P:), re-recorded; both ours agree unmoved and moved, and the NMS 8250 / 8255 difference at that step is gone.
      5. Open: `nomem` (more than KMAX = `$40` pages) runs before anything of ours is placed and prints through the
         disk ROM's `$F37D`: not tried on a machine (needs a claim of ~16 KB); Microsoft's lowest placement not measured.
