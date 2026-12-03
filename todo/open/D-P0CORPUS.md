- [ ] **WHICH CORPUS PROGRAMS USE MORE THAN $0005 AND PAGE 0 (D-P0CORPUS).**
      🎚️ TIER 2 — Phase 0, measurement 3. Needs D-P0MASK.
      Run the disk corpus on Microsoft's files, watching jumps and memory accesses made from TPA code that land outside
      the TPA (other than `$0005` and `$0000`). Record addresses only, never values (Joost 2026-12-02, after zerobas's
      game-internal-addresses precedent). The list goes to Joost, who decides per address.
      ➕ 2026-12-03, the corpus and step 1: zerobas's disk corpus (its location from zerobas's inbox, kept only in the
      CORPUS_DIR environment variable; zerobas's rules: never name an image, a path or a byte of it in a repo, attach
      copies only, record addresses / outcomes only). [corpus_inventory.py](../../probes/dos/corpus_inventory.py) reads
      each image's file system only and writes ids (a hash of the image) and counts
      ([corpus_inventory_20261203.out](../../scratchpad/corpus_inventory_20261203.out)); the names go to a private map
      outside the repository. 137 images (6 unreadable as FAT12); **304 .COM programs on 51 images**; 29 images carry
      MSXDOS.SYS or COMMAND.COM (4 with Microsoft's 1.03 + 1.08 exactly, by hash).
      Step 2 (not built yet): per image, a copy with Microsoft's MSXDOS.SYS / COMMAND.COM added where missing; boot it
      on the CF-3300, run each program for a fixed time from the prompt, and record with commandcom_probe's tracer
      every jump and memory access from TPA code outside the TPA other than `$0005` / `$0000` -- addresses only, per
      image id and program number. About 300 runs: two to three hours of emulator time per machine.

