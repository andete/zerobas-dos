- [ ] **COMMAND.COM 1.11: HOW THE FIXED BUILD DIFFERS FROM THE 1.08 WE FOLLOW (D-CMD111).**
      🎚️ TIER 1 — Joost 2026-12-19: checked before the 1.0 release ("ideally we should be compatible with
      command.com 1.11, one of the fixed ones"). Filed 2026-12-19.
      MSX-DOS 1.03 + COMMAND 1.11 is what most MSX2 machines and drives shipped with (the NMS 8245 / 8250 / 8255 /
      8280, the FS-A1F, the HB-F1XV among them, per the MSX Wiki's MSX-DOS 1 page). Two 1.11 builds exist with the
      same version number: Tim Paterson's (SHA1 af5f2ef3..., the fixed one) and Hal-F's (22f57add..., a bug in
      concatenation, shipped by Philips). The fixed one is the target. It was found by hash only
      (probes/dos/find_command.py); a session runs it in place of 1.08 with session_probe's MS_COMMAND_IMAGE, and
      probes/dos/runs/cmd111.sh records every script with it and judges it against the 1.08 answers. First look
      (cmd_misc, NMS 8250): MODE 80 accepted on MSX2, no SELDSK before the prompt's 19h, three 06h calls at the start.
      ➕ 2026-12-19, every script with 1.11 ([cmd111_20261219.out](../../evidence/cmd111_20261219.out)): COPY onto
      itself refused ("File cannot be copied onto itself"; T1.TXT ends with attribute 20h, the step not yet known); a single-file COPY keeps the source's
      date and time; COPY of an empty file makes a 0-byte file; DATE after "Invalid date" ends at a bare Enter; MODE
      80 accepted on MSX2. Calls: no 0Eh FFh before the prompt's 19h; three 06h before a program starts. Stream: one
      blank line less after the banner, ESC x5 before the prompt. Next: Joost decides which to follow.
      ⏸️ 2026-12-19, Joost: **shift to 1.11** -- zerobas-dos 1.0 follows COMMAND.COM 1.11 (Tim Paterson's), with
      MSXDOS.SYS 1.03; zerobas told, to adjust its tests too. Steps: record tests/recorded/ again with 1.11
      (MS_COMMAND_IMAGE); change our COMMAND.COM to match (the five behaviours, the calls, the stream; the stack and
      size checks still hold); record the C-BIOS answers (tests/recorded_cb/) again; update docs/command/*.md, the
      interface pages and the README's "compatible with" lines. Before the 1.0 tag.
