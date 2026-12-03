- [x] **UNDER MICROSOFT'S MSXDOS.SYS, DOES RDABS / WRABS WITH THE DMA IN PAGE 0 WORK ON THE VG-8020 + NMS 1200 AND THE NMS 8250? (D-P0ABSBUF, 2026-12-03).**
      🎚️ TIER 2 — decides whether a published-only MSXDOS.SYS needs a bounce buffer for `$2F` / `$30`.
      From a DOS environment built from published page-0 services, the ROM's `$F37D` hangs on absolute sector I/O
      with the buffer at `$0080` on those two ROMs and works with it in page 3
      ([phase0-f37d.md](../../docs/phase0-f37d.md) rule 6, Open). Measure the same calls through `$0005` under
      Microsoft's MSX-DOS on both machines (a .COM exerciser, the oracle disk copied), buffer in page 0, 1 and 3.
      ✅ **MEASURED 2026-12-03** ([phase0-f37d.md](../../docs/phase0-f37d.md) rules 6, 7, 10): under Microsoft's MSX-DOS,
      RDABS / WRABS work with the buffer in pages 3, 2, 1 and 0 on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250
      ([absbuf](../../scratchpad/absbuf_20261203.out)); the oracle disk does not boot on the VG-8020 + NMS 1200 in
      openMSX. So Microsoft's MSXDOS.SYS bridges the page-0 case our published-services environment fails on (NMS 1200,
      NMS 8250); a page-3 buffer works on all five ROMs. What the bridge is: D-ABSBRIDGE.
