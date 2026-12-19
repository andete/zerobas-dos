- [ ] **RUN OUR PAIR AGAINST MICROSOFT'S ON EVERY OPENMSX MACHINE WITH A DISK DRIVE (D-MSWEEP).**
      🎚️ TIER 2 — before the Nijmegen fair; not a 0.5 blocker. Filed 2026-12-19.
      ⏸️ 2026-12-19, Joost: "good idea, but do it after the last fixes from zerobas land" (D-FMTKEYS, CONST's B / H,
      BUFIN's ^J; see [D-M3CBIOS](D-M3CBIOS.md)).
      The openMSX configs with a disk drive: 11 MSX1, 57 MSX2, 11 MSX2+ (turbo R and the MSX1 machines without a
      drive left out). First a boot check (which configs have their system ROMs here), then per machine a smoke set of
      about 8 recorded scripts (DIR, TYPE, COPY, cmd_progenv, cmd_edit, a write-protect case, cmd_attrs, cmd_wpdel):
      Microsoft's pair recorded on that machine as its reference, ours judged against it by compare_recorded.py.
      Each difference sorted as ours, timing, or the machine's own; a table per machine in evidence/ and a docs page
      of the machines tested. What it targets: disk ROMs and FDCs whose work areas move HIMEM, RAM in other slots,
      64 KB against mapper machines, two drives.
