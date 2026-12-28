<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Boot-in — how the disk ROM starts MSXDOS.SYS (contract A)

What a disk ROM hands to MSXDOS.SYS when the machine starts. For people who write a system file or a boot sector for MSX-DOS 1.

## Summary

At a cold start the disk ROM reads the boot sector to `$C000` and calls it; when the machine has 64 KB of RAM, the
boot sector loads the whole of MSXDOS.SYS at `$0100` and jumps there. At that moment pages 0, 2 and 3 are RAM, page 1
is still the disk ROM, interrupts are off. RDSLT and the disk ROM's `$F37D` answer, but **`$0005` is not set up
yet**: `$0005`-`$0007` hold zeros on the three machines (the rest of page 0 was not read). MSXDOS.SYS's job from there is to set up its
resident part (Microsoft's is found afterwards from `$D606` up: `($0006)` = `$D606` at a program's entry,
[program-environment.md](program-environment.md) `[M]`), put RAM in page 1, install its own page 0, and load COMMAND.COM ([shell.md](shell.md));
how it does that in between is not measured `[A]`.

## Sources

Published procedure: MSX2 Technical Handbook ch.3 §1.3 `[P]`. Measured with a
MSXDOS.SYS of ours put on a copy of the oracle disk in place of Microsoft's, so the machine's own disk ROM and the
disk's own boot sector start it, on the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips NMS 8250
([bootin_now_20261214.out](../../evidence/bootin_now_20261214.out), made by the kept probe [bootin.asm](../../probes/dos/bootin.asm) +
[bootin_probe.py](../../probes/dos/bootin_probe.py) in two test orders; the earlier
[bootin_20261203.out](../../evidence/bootin_20261203.out) / [bootin_slide_20261203.out](../../evidence/bootin_slide_20261203.out)
came from an earlier build of the probe, 6,493 bytes, and agree with it except the length and the `$0005` call's
A / HL (the probe's own values, which changed with the build); the slide file has a record for the CF-3300 only; the machine
keys CF / HB / M2 / M5 / VG are the openMSX machines of [absbuf_probe.py](../../probes/dos/absbuf_probe.py)). Every
register record in the tables is of our probe file. Microsoft's MSXDOS.SYS was recorded at its entry too, by the COMMAND.COM probe (ENTRY1 in [kcells_20261214.out](../../evidence/kcells_20261214.out) and [m4_cmdplace_20261216.out](../../evidence/m4_cmdplace_20261216.out), on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250): BC = HL = `$0980`, its own length (2,432 bytes), DE = `0000`, SP = `$F51F`, IX = `$F195` / `$F196` / `$F197` -- as for ours `[M]`. The lab notes:
[phase0-surface.md](../phase0-surface.md) "Contract A".

## Specification

### The procedure `[P 1.3]`

1. The disk ROM's INIT allocates its work area.
2. The boot sector is read to `$C000`; `$C01E` is called with carry reset.
3. With less than 64 KB of RAM, Disk BASIC starts.
4. Otherwise "the environment for MSX-DOS is prepared and C01EH is called with a CY flag set"; MSXDOS.SYS is loaded
   from `$0100` and execution jumps to `$0100`.
5. With no MSXDOS.SYS on the disk, Disk BASIC starts.

### What MSXDOS.SYS finds at `$0100`

With Microsoft's boot sector (the oracle disk); the same on the three machines where no machine is named [M
[bootin_now_20261214.out](../../evidence/bootin_now_20261214.out)]. SP, IX and IY are the boot sector's and differ with zerobas
FORMAT's (below):

| item | value | |
| --- | --- | --- |
| entry address | `$0100`; a NOP slide at `$0103`-`$02FF` was never reached by another entry (an entry at `$0101`-`$0102` or from `$0300` up would not be seen) | `[P]` `[M]` |
| what is loaded | a 7,126-byte file (2.9 × Microsoft's 2,432; 6,493 bytes in the earlier build): its first bytes run and a 4-byte marker at its end is in place -- the middle is not checksummed, and what lands past the file's end is not recorded `[A]`. Placed by the probe's own directory and FAT edits: its directory slot and whether its chain is contiguous are not recorded, and fragmented files and other attributes are not tried `[A]` | `[M]` |
| BC, HL | the file's length in bytes (`$1BD6` for 7,126; `$195D` for 6,493; `$09E2` for 2,530, CF-3300) -- or the bytes read, or the end of the load less `$0100`: the same for every file tried `[A]` | `[M]` |
| DE | `$0000` | `[M]` |
| AF | `$0142` (A = 01h; Z and N set) | `[M]` |
| AF', BC', DE', HL', I | recorded, differ per machine (e.g. HL' = `$FCC8` CF-3300 / NMS 8250, `$FCC6` HBD-F1); I = 00h: nothing to rely on | `[M]` |
| IX | `$F195` CF-3300, `$F196` VG-8020 + HBD-F1, `$F197` NMS 8250 -- the values ALLOC returns as drive A's DPB ([rom-surface.md](rom-surface.md)); not compared with the DPB table at entry `[A]` | `[M]` |
| IY | `$C0AB` (in the boot sector's page) | `[M]` |
| SP | `$F51F`; whether `$0100` was reached by JP or CALL (a return address on the stack) not measured `[A]` | `[M]` |
| interrupts | off | `[M]` |
| page 0, 2, 3 | page 3's slot, read from port A8h and the secondary register; that it is RAM is inferred (page 2 never written) `[A]` | `[M]` |
| page 1 | **the disk ROM** (slot 3-1 CF-3300, 1 VG-8020 + HBD-F1 -- its disk cartridge; whether slot 1 is expanded was not read (the probe read page 3's slot only) -- 3-3 NMS 8250), from the slot numbers; on machines with one disk interface, so "the disk ROM" and "the boot drive's interface" are not separated `[A]` | `[M]` |
| RDSLT `$000C` | answers: reads a byte of ours from page 3's slot (another slot not tried) | `[M]` |
| `$F37D` | answers: VERSION (C = 0Ch) → A = 22h, HL = `$0022`; other functions not tried at this point (bootin.asm calls it on its own stack, not the entry SP). Interrupts after it are not recorded `[A]` | `[M]` |
| `$0005`-`$0007` | `00 00 00` on the three machines, at entry and after each call: **no BDOS entry yet**. A call there returns, but not as a BDOS: A and HL are the probe's own values from just before the call (A = 03h; HL = `$04DB` with `$0005` second, `$04DA` with it first -- they follow the test order), BC = `$03FC`. The earlier reading (A = 00h, HL = `$0022`, bootin_20261203) is of the earlier build `[M]` | [M [bootin_now_20261214.out](../../evidence/bootin_now_20261214.out)] |

The `$0005` call is not a no-op: BC comes back `$03FC` (it went in `$000C`) on every machine, in both builds and
both boot sectors, so the code past `$0007` in page 0 runs and returns; what it is was not read `[A]`.

A MSXDOS.SYS may therefore be larger than Microsoft's `[M]` (the limit is open `[A]`), may use RDSLT (on page 3's
slot) and `$F37D` (VERSION), both called on a stack of its own inside its image, and not `$0005` `[M]`; it must not
assume page 1 is RAM `[M]`. **The safe order, while the rest is open:** first set SP inside the image (the probe's
128-byte stack served every call), then install its own `$0038` before any `$F37D` call, or disable interrupts again
after each one -- what page 0 holds at `$0038` at entry was not read, and the interrupt state after `$F37D` is not
recorded `[A]`.

### From a disk zerobas formatted

zerobas's FORMAT (Microsoft's FORMAT under MSX-DOS on the pinned zerobas machine: COMMAND.COM jumps to the disk ROM's
`$4025` -- [rom-surface.md](rom-surface.md) -- here zerobas's; the output itself shows the FORMAT dialog and the BPB) writes a 720 KB disk with choice 4 (1440 sectors, media F9h) [M [zbformat_20261214.out](../../evidence/zbformat_20261214.out)]. With our stand-in as
its MSXDOS.SYS, **zerobas's boot sector starts it on all four references and on zerobas**, at `$0100`, the whole
file loaded, BC = HL = its length, interrupts off. On the four references DE = 0, AF = `$0142`, page 1 the disk ROM,
RDSLT and `$F37D` answer, `$0005` holds zeros -- **but SP = `$C1FE`, IX = `$7A71` / `$7A72` / `$7A73` (not a DPB) and
IY = `$C04C`**. On zerobas's own machine (cbios-disk-rom-4, the build the output names `ZBDOS_8e3c68c95`; page 1 slot
3-1, not checked to be its disk ROM `[A]`): SP = `$F072`, IX = `$F195`, DE = 1, F = 44h (zerobas's boot sector: Microsoft's on that machine is not recorded `[A]`); `$F37D`
answers, `$0005` does not return, RDSLT was not reached, and our record vanished twice before the timeout (entered
again, or a reset) [M [zbformat_bootin_20261214.out](../../evidence/zbformat_bootin_20261214.out)].

**Microsoft's MSXDOS.SYS boots from that disk too**: with its MSXDOS.SYS and COMMAND.COM copied onto it (image to
image, never read: `dos_capture.copy_file`), MSX-DOS 1.03 / COMMAND 1.08 start on the CF-3300, the VG-8020 + HBD-F1,
the NMS 8250, the NMS 8255 and zerobas, and DIR lists the files (716,800 bytes free with the session's files on it;
on the NMS 8255 two prompt waits timed out and a leftover key gave one "Bad command", not compared with a run on
Microsoft's disk `[A]`) [M
[zbformat_msdos_20261214.out](../../evidence/zbformat_msdos_20261214.out)]. So the different SP / IX / IY do not
matter to it, and the swap matrix's two boot sectors, Microsoft's and zerobas FORMAT's, both start Microsoft's files.

**So an MSXDOS.SYS may rely on** the entry at `$0100` and page 1 showing the disk ROM; BC = HL = its length holds
for the two boot sectors tried (Microsoft's, zerobas FORMAT's) -- other disk ROMs' FORMAT writes their own boot
sector, not measured, so our MSXDOS.SYS should find its own length itself `[A]`; **and
not on SP, IX, IY, DE, AF or the alternate registers**, which depend on the boot sector or the machine (whether
Microsoft's file reads any of them is not measured: both sets work for it): it sets its own stack first and finds the DPBs itself (ALLOC,
or `$50A9` for drive B: [rom-surface.md](rom-surface.md)) `[M]`. Which RAM is free for that stack before the resident
part is in place is not measured (the boot sector's page `$C000`-`$C1FF` and `$F1xx`-`$F51F` are in use at entry) `[A]`.

### The machines where it does not start, or not cleanly

- **VG-8020 + NMS 1200** (as first measured; an openMSX extension bug, since corrected: with openMSX 6f9fe7250's file the oracle disk boots MSX-DOS, [nms1200_fix_boot_20261215.out](../../evidence/nms1200_fix_boot_20261215.out); the boot-in rows are not measured again `[A]`): under openMSX the oracle disk never reaches MSXDOS.SYS (page 0 becomes RAM, `$0006` stays
  0; the MSX logo shows at 3 s and no later screen is recorded; that page 0 is RAM is read from the slot number only),
with Microsoft's file or ours -- whether this is the reference or the openMSX configuration is open `[A]` [M bootin_slide;
  [bootwatch_20261203.out](../../evidence/bootwatch_20261203.out)].
- **zerobas's disk ROM, commit 91afb407d** (the oracle disk; a machine built from that pushed commit,
  [zb_machine.py](../../probes/dos/zb_machine.py)), superseded by cbios-disk-rom-4 (above): the watch runs see our file
  entered at `$0100` -- again every 3.55 s with the `$F37D`, `$0005`, RDSLT order (the CF-3300: once), once with RDSLT
  first, then page 0 shows the main ROM's slot (the CF-3300: RAM); the register-recording runs
  ([bootin_20261203.out](../../evidence/bootin_20261203.out), [bootin_slide_20261203.out](../../evidence/bootin_slide_20261203.out))
  record nothing for zerobas ("NOT ENTERED"; those files do not name the build or the order), so its entry state is not
  measured [M [standin_zb_watch_20261203.out](../../evidence/standin_zb_watch_20261203.out),
  [standin_zb_watch123_20261203.out](../../evidence/standin_zb_watch123_20261203.out)]. Microsoft's MSXDOS.SYS
  boots there. Reported to zerobas.

## One start that works: zerobas-dos's order

This page and [rom-surface.md](rom-surface.md) give the parts: what the start is handed, and which calls it may
make. zerobas-dos's MSXDOS.SYS puts them in this order, which boots on the four reference machines and on C-BIOS
with zerobas's disk ROM. Each step's reasons and sources are in [build-design.md](../build-design.md) §3.2.

1. `DI`, and a temporary stack in the TPA at once (where the resident part's stack goes may still be the disk ROM's RAM).
2. Read the disk ROM's warm flag `$F340` and keep it.
3. Call `$4030`; place the resident part so that its end is the highest `$xx80` not above the answer (at most
   `$DC80`), patching its addresses when that is lower; too low: "not enough memory", stop.
4. Move to the resident part's stack. Warm (BASIC's CALL SYSTEM) with MSX-DOS moved since: carry COMMAND.COM's
   cells to the new place first. Copy the resident part up; install page 0 (the slot routines, `$0005`, `$0038`).
5. Call `$50A9` (HL = the resident part's base, DE = its end); set the handler pointers `$F323` and `$F325`; write
   `$F340` non-zero.
6. Cold (the flag was 0): clear COMMAND.COM's cells and print the banner. Warm: keep the cells, print nothing.
7. Load COMMAND.COM through the BDOS (FOPEN, set the DMA to `$0100`, RDBLK with a record size of 1 and a count
   that stops below the resident part), and enter it at `$0100` with BC = HL = its length and SP at the resident
   part's stack top. No COMMAND.COM: the reload prompt ([shell.md](shell.md)).

Every BDOS call here goes through the resident part's own dispatcher, as a program's calls do
([rom-surface.md](rom-surface.md)).

## Open

- The largest MSXDOS.SYS the boot sector loads; whether it ever reads past `$C000` `[A]`.
- Which of the start's settings the CF-3300's ROM needs before `$F37D` works from a full-RAM page 0
  ([rom-surface.md](rom-surface.md)) `[A]`.
- Microsoft's MSXDOS.SYS's entry beyond its registers (the registers are recorded: kcells, m4_cmdplace): page 0, the slots, the interrupt state at its entry; the NMS 8255 with the oracle disk `[A]`.
- Steps 3 and 5 of the procedure (under 64 KB; no MSXDOS.SYS: Disk BASIC) `[A]`.
- The rest of page 0 at entry (`$0000`, the RST vectors, `$0038`) and the interrupt mode; interrupts after an early
  `$F37D` call `[A]`.
- JP or CALL to `$0100` (the word at SP at entry) `[A]`.
- Whether IX at entry is drive A's DPB (compared with the DPB table), and which RAM outside MSXDOS.SYS's image is free
  for an early stack `[A]`.
- The load layout: MSXDOS.SYS in a later directory slot, a fragmented chain, other attributes; a checksum of the whole
  loaded image `[A]`.
- Booting from drive B, or a machine with two disk interfaces booting from the second (every run used drive A) `[A]`.
- Microsoft's MSXDOS.SYS's entry state on the zerobas-formatted disk `[A]`.
- zerobas's own machine: RDSLT not reached, `$0005` does not return, the record vanished twice (reported with the
  boot-sector run; zerobas's to settle) `[A]`.
- Boot sectors written by other disk ROMs' FORMAT (National's, Philips', Sony's): their BC / HL / SP; other media
  (360 KB F8h) `[A]`.
- RDSLT of another slot, `$F37D` functions other than VERSION and its stack depth, at entry `[A]`.
- What lands past the file's end within its last sector; whether BC is the directory's size field or the bytes of
  the chain loaded (a file whose chain is longer than its size) `[A]`.
- Machines whose RAM for pages 0, 2 and 3 is not all in page 3's slot `[A]`.
- Microsoft's boot sector on zerobas's current machine (bootin_now ran the three references only) `[A]`.
- What a failed load does (no COMMAND.COM, a read error) is MSXDOS.SYS's own design ([build-design.md](../build-design.md)).

Settled: zerobas FORMAT's boot sector starts ours and Microsoft's MSXDOS.SYS, with SP / IX / IY of its own (above; the
swap matrix in [spec-plan.md](../spec-plan.md)).

## Related

[rom-surface.md](rom-surface.md) (what MSXDOS.SYS calls in the ROM next), [shell.md](shell.md) (loading COMMAND.COM),
[README.md](README.md) (the address map).
