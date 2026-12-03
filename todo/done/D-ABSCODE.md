- [x] **CF-3300: THE PAGE-0 WRABS BRIDGE IS NOT A PAGE-3 DATA CELL -- CODE AREAS NEXT, PENDING A RULING (D-ABSCODE, 2026-12-03).**
      🎚️ TIER 4 — only matters if a page-3 bounce buffer for `$2F` / `$30` is not accepted.
      Transplanting all 474 differing page-3 data cells from a Microsoft-DOS CF-3300 into one running our stand-in does
      not make its page-0 WRABS work ([phase0-f37d.md](../../docs/phase0-f37d.md) rule 16). Candidates: the hooks
      (`$FD9A`-`$FFC9`), the inter-slot routines in RAM (`$F380`-`$F399`), Microsoft's resident kernel
      (`$D606`-`$DD0D`), pages 0-2, or state outside memory. Diffing / transplanting there moves code: needs Joost's
      ruling first. The method itself: `make transplant-selftest`.
      ✅ **MEASURED 2026-12-03** (ruling "code areas too"; [phase0-f37d.md](../../docs/phase0-f37d.md) rules 17, 18):
      Microsoft's MSXDOS.SYS changes no hook; transplanting everything from `$D606` up, code included, does not help;
      all of pages 0-3 crashes the target. After a DOS boot the CF-3300's page 1 still shows the disk ROM; with RAM
      there (our stand-in) its `$F37D` hangs on every absolute sector call, while the NMS 8250 and HBD-F1 then answer
      all, page-0 buffers included. The CF-3300 expects something Microsoft's MSXDOS.SYS does at its start: moved to
      D-P0SURFACE (measure that start black-box: its calls into the ROM and their registers).
