- [x] **MSX-DOS 2 IN THE RELEASE BUILD: THE FILES AND THE DOCUMENTATION (D-DOS2REL).**
      🎚️ TIER 2 — Joost 2026-12-26: "don't forget to also update the docs and the released files as part of the build in
      the end". Filed 2026-12-26. After D-DOS2PROG. `make release` ([make_release.py](../../tools/make_release.py)) packs
      only MSXDOS.SYS and COMMAND.COM today. To do:
      (1) a release zip for MSX-DOS 2: MSXDOS2.SYS, COMMAND2.COM, XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK and UNDEL, a 720 KB disk
      with them, the licence and a README.TXT of its own that says it needs an MSX-DOS 2 kernel in ROM; `release` then depends
      on `dos2` too, and the zip is reproducible like the present one. Our COMMAND2.COM's SHELL, HELP and volume-id rules
      are checked on that disk itself, started on 2.20, 2.30 and 2.31;
      (2) the documentation: README.md ("in no release yet"), [dos2-build.md](../../docs/dos2-build.md), [command2-build.md](../../docs/command2-build.md) and
      [tools2-build.md](../../docs/tools2-build.md) (sizes, "not in a release yet", Open), [command2/](../../docs/command2/README.md), [dos2-plan.md](../../docs/dos2-plan.md);
      (3) the version, and whether to publish before the first real-hardware test: Joost's decision. Nothing is tagged or published
      without it.
      ✅ 2026-12-27: (1) and (2) done. `make release` packs both; the MSX-DOS 2 disk was started on seven machines
      ([dos2rel](../../evidence/dos2rel_20261227.out)). The zip is called "unreleased" until (3), which is open.
      ✅ 2026-12-27: (3) done. Joost: "1.1 is good, publish it now". Release
      [v1.1](https://github.com/andete/zerobas-dos/releases/tag/v1.1), one version number for MSX-DOS 1 and 2, with KMODE as the seventh
      tool. A clean checkout of the commit builds both zips byte for byte, and the downloaded zips are the same.
