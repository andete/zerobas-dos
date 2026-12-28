- [x] **Adapt the scripts copied from zerobas when each is first used (D-TOOLADAPT).**
      🎚️ TIER 3 — standing.
      `spec_live`, `gate_wt`, `probe_refcache`, `make_dos_boot_disk` and the `probes/dos/` probes still name zerobas
      paths, machines or modules. Adapt each when it is first used; drop its pins in `tools/temp-root-allow.txt` as its
      `/tmp` literals move under the temp root. `make_dos_boot_disk` is to take OUR MSXDOS.SYS / COMMAND.COM.
      **Closed 2026-12-28 (Joost: "Delete them"):** what is used was adapted long ago; the nine scripts nothing used are deleted: `spec_live`,
      `spec_rules`, `gate_wt`, `docs_tier`, `todo_inventory`, `check_todo_citations`, `make_dos_boot_disk`, `disk_probe_filewrite`,
      `probe_refcache`. They are in the git history before this date, and in zerobas.
