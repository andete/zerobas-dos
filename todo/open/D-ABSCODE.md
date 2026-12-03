- [ ] **CF-3300: THE PAGE-0 WRABS BRIDGE IS NOT A PAGE-3 DATA CELL -- CODE AREAS NEXT, PENDING A RULING (D-ABSCODE, 2026-12-03).**
      🎚️ TIER 4 — only matters if a page-3 bounce buffer for `$2F` / `$30` is not accepted.
      Transplanting all 474 differing page-3 data cells from a Microsoft-DOS CF-3300 into one running our stand-in does
      not make its page-0 WRABS work ([phase0-f37d.md](../../docs/phase0-f37d.md) rule 16). Candidates: the hooks
      (`$FD9A`-`$FFC9`), the inter-slot routines in RAM (`$F380`-`$F399`), Microsoft's resident kernel
      (`$D606`-`$DD0D`), pages 0-2, or state outside memory. Diffing / transplanting there moves code: needs Joost's
      ruling first. The method itself: `make transplant-selftest`.
