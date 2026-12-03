- [ ] **ADAPT THE TOOLS COPIED FROM ZEROBAS AS EACH IS FIRST USED (D-TOOLADAPT).**
      🎚️ TIER 3 — standing.
      `spec_live`, `gate_wt`, `probe_refcache`, `make_dos_boot_disk` and the `probes/dos/` probes still name zerobas
      paths, machines or modules. Adapt each when it is first used; drop its pins in `tools/temp-root-allow.txt` as its
      `/tmp` literals move under the temp root. `make_dos_boot_disk` is to take OUR MSXDOS.SYS / COMMAND.COM.
