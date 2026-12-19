- [x] **OUR PAGE-0 CALSLT / CALLF RETURN WITH INTERRUPTS OFF, MICROSOFT'S WITH THE ROUTINE'S OWN STATE (D-CALSLTEI).**
      🎚️ TIER 2 — a compatibility bug of ours; not a 0.5 blocker unless a program in the corpus hits it. Filed 2026-12-19.
      Found by EJECTW (probes/dos/ejectw.asm): a program that calls the main ROM's CHPUT through `$001C` and then
      waits on JIFFY hangs under ours and runs under Microsoft's MSXDOS.SYS ([dirkeep_variants_20261219.out](../../evidence/dirkeep_variants_20261219.out);
      the probe now does EI after its CALSLT). Microsoft's returns with what the routine left -- CHSNS: on, a
      routine of ours without EI: off ([program-environment.md](../../docs/interface/program-environment.md), page 0's slot routines);
      ours (resident.asm `cf_core`) does DI after the call and returns with interrupts off always. The fix -- read
      IFF2 (`ld a,i`) right after the call, give the state back on the way out (DI / EI written into the exit) --
      costs 17 bytes, and the resident part has none: it then ends at `$DB45`, past CODEEND `$DB34`, the 20 bytes
      kept above the deepest measured stack (`$DB48`). Needs room found elsewhere in the resident part, or a
      decision on the stack margin.
      **Done 2026-12-19.** `cf_core` reads IFF2 (`ld a,i`) right after the call and, when it was on, returns through
      r_bdos's `EI / RET` (10 bytes). The room came from 12 bytes freed elsewhere in the resident part: the warm boot,
      the print loop, the slot register's SLTTBL copy and the interrupt entry. The resident part now ends at `$DB32`,
      under CODEEND, with the 20-byte stack margin kept. pg0 on the three machines: after CALSLT of CHSNS, interrupts
      on, as with Microsoft's (off before), the other rows unchanged ([calsltei_20261219.out](../../evidence/calsltei_20261219.out)).
      Every recorded script (30), both files ours, agrees on CF HB M2 M5 (same file).
