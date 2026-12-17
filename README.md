<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos: an open-source MSX-DOS 1

A clean-room, open-source `MSXDOS.SYS` and `COMMAND.COM` for MSX computers, compatible with **MSX-DOS 1** (1.03, with
COMMAND 1.08).

**This is MSX-DOS 1, not MSX-DOS 2.** It has no subdirectories, no memory mapper support and no DOS2 function
calls. It is not a replacement for MSX-DOS 2 or Nextor. It is the small DOS that runs on any MSX with a disk drive,
MSX1 included, in the 64 KB of RAM MSX-DOS 1 needs.

It is a companion to [zerobas](https://github.com/andete/zerobas), a clean-room MSX1 BASIC and disk ROM. With
zerobas's disk ROM, these two files make a bootable MSX-DOS 1 system with no Microsoft bytes anywhere. They also run
on a stock MSX1 or MSX2 with its own disk ROM.

## State: a preview

It boots, the command interpreter works, and programs start and return. Each half also works alongside Microsoft's
other file: our `MSXDOS.SYS` under Microsoft's `COMMAND.COM`, and our `COMMAND.COM` on Microsoft's `MSXDOS.SYS`.

How that is known: scripted sessions (commands, batch files, disk errors, BASIC and back, FORMAT, program start)
are recorded under Microsoft's two files and replayed under ours. The comparison is step by step: screen, the calls
crossing the BDOS, the disk afterwards. All of this runs in [openMSX](https://openmsx.org) on four machines:
- National CF-3300 (MSX1);
- Philips VG-8020 with the HBD-F1 drive (MSX1);
- Philips NMS 8250 and NMS 8255 (MSX2).

[C-BIOS](https://github.com/cbios/cbios) 0.34 with zerobas's disk ROM is a fifth machine. On every push, CI
replays the scripts that agree there.

Known limits of this preview:
- **Not yet run on a real MSX.** Everything so far is emulated. The first real-hardware test is planned for spring
  2027.
- On C-BIOS with zerobas's disk ROM, 9 of the 22 recorded scripts still differ
  ([D-M3CBIOS](todo/open/D-M3CBIOS.md)). Five of these trace to the disk ROM (reported to zerobas), three are
  timing, and one is the `COPY` difference below.
- A cartridge can take RAM from the disk ROM, which moves MSX-DOS down. Ours follows down to 25 pages, where
  Microsoft's reaches 27; past that, ours stops with "not enough memory" ([D-M4RELOC](todo/open/D-M4RELOC.md)).
- Three small differences from Microsoft's remain:
  - on MSX2, after `CALL SYSTEM` from BASIC, the prompt comes back sooner (the same screens);
  - `COPY` from a drive that does not exist: Microsoft's adds "Write error" after "Invalid drive specification",
    ours does not;
  - a leading space in one batch-file case on the VG-8020.
- Only a handful of real programs have been run under it so far (5 of 7 behave as under Microsoft's). Wider program
  testing is the next step ([D-P0CORPUS](todo/open/D-P0CORPUS.md)).

## Using it

Build the two files (see below), or take them from a
[release](https://github.com/andete/zerobas-dos/releases). Copy `MSXDOS.SYS` and `COMMAND.COM` onto an MSX-DOS
1 boot disk, in place of Microsoft's. A boot disk is one formatted by an MSX (Disk BASIC's `CALL FORMAT`, or
MSX-DOS's `FORMAT`). Boot from it.

A release zip (`zerobas-dos-msxdos1-<version>.zip`) holds the two files and a ready bootable 720 KB disk image
with nothing of Microsoft's on it; `make release` builds it into `build/release/`
([make_release.py](tools/make_release.py)).

To try it in openMSX on C-BIOS with zerobas's disk ROM, with nothing of Microsoft's:

```bash
make dos && python3 -u probes/dos/runs/cb_desk.py
```

This needs the C-BIOS disk machine installed in openMSX
([cbios_machine.py](probes/dos/cbios_machine.py) builds it).

The commands are documented one page each in [docs/command/](docs/command/README.md). What a program may rely on
(the BDOS at `$0005`, page 0, `($0006)`) is in [docs/interface/](docs/interface/README.md).

## Building

You need `pasmo` (0.5.3 or newer), `python3` and `make`.

```bash
make dos
```

This writes `build/MSXDOS.SYS` and `build/COMMAND.COM`. Both relocate themselves when MSX-DOS has to sit lower: the
build assembles each file at three addresses and appends a table of the bytes that move
([tools/reloc.py](tools/reloc.py)).

```bash
make check
```

This runs the static checks: the temp root, the TODO index, doc links, the message catalogue, the comparator, the
capture library (it needs `tclsh`) and the citation audit.

## Testing against the reference

The probes in [probes/dos/](probes/dos/) run openMSX (headless, each run with a private openMSX home). They need:
- openMSX (CI uses Ubuntu's package; the recordings were made with a 22.0 development build) and `tclsh`;
- the reference machines' ROMs installed in openMSX: `National_CF-3300`, `Philips_NMS_8250`, `Philips_NMS_8255`,
  and `Philips_VG_8020_HBDF1`, a machine file from the zerobas project (the VG-8020 with a Sony HBD-F1), placed in
  openMSX's user `share/machines`;
- for the C-BIOS runs, a checkout of [C-BIOS](https://github.com/cbios/cbios) beside this one (or `CBIOS_REPO`),
  from which [cbios_machine.py](probes/dos/cbios_machine.py) builds the disk machine; for zerobas's own machine,
  a zerobas checkout beside this one (or `ZEROBAS_REPO`);
- for anything that runs Microsoft's files, a disk image with MSX-DOS 1.03 / COMMAND 1.08, given in `DOSDISK`. The
  probes attach copies only.

None of this is part of the repository. The recorded answers are in [tests/recorded/](tests/recorded/) and
[tests/recorded_cb/](tests/recorded_cb/). The scripts are in [probes/dos/runs/](probes/dos/runs/), and their
outputs, each with a `Result:` line first, are in [scratchpad/](scratchpad/).

```bash
DOSDISK=/path/to/msxdos103.dsk bash probes/dos/runs/recorded.sh verify
```

This replays Microsoft's files against the recordings, which checks the probe itself.

```bash
SUBJECT_FILES="MSXDOS.SYS COMMAND.COM" DOSDISK=/path/to/msxdos103.dsk bash probes/dos/runs/subject.sh cmd_dir
```

This runs our two files through the same script.

```bash
SUBJECT_CB=1 bash probes/dos/runs/subject.sh $(grep -v "^#" tests/recorded_cb/ci_scripts.txt)
```

This is what CI runs: our two files on C-BIOS, with no Microsoft file needed.

## The clean-room rule

Microsoft's `MSXDOS.SYS` and `COMMAND.COM`, and every reference ROM, are **oracles only**. We run them and observe
inputs and outputs: screen, RAM, registers, disk-image contents, I/O traffic. We never disassemble them, never read
their bytes as code, and never follow or record a program counter inside them.

- What counts as an allowed source: [docs/allowed-sources.md](docs/allowed-sources.md). In short:
  - the published MSX-DOS / BDOS interface (the MSX2 Technical Handbook and the MSX Technical Data Book);
  - ECMA-107 for FAT12;
  - our own black-box measurements.

  Never a disassembly, the MSX Red Book, or community reverse-engineering compilations.
- How the paper trail is audited: [docs/clean-room-audit.md](docs/clean-room-audit.md).
- **Here, the reference code lives in RAM** (the resident kernel and COMMAND.COM's image) and on every disk image.
  Probes capture those ranges as hashes only; see [docs/spec-plan.md](docs/spec-plan.md) section "Clean-room
  hazards".
- No Microsoft file, and no disk image holding one, is ever committed (`.gitignore` refuses `*.dsk`).

## Contributing

Code is written by the maintainer only, for now: the clean-room rule above has to hold for every line, and there is
no process yet for checking that for others. Reports are very welcome: a program that behaves differently under
zerobas-dos than under Microsoft's MSX-DOS 1, a difference on real hardware, or an error in the docs. Please open an
issue, with the machine (or emulator and machine) and the exact commands.

## Documentation

- [docs/command/](docs/command/README.md): the commands, for users.
- [docs/interface/](docs/interface/README.md): boot-in, the ROM surface, the program environment, the shell, with
  an address map, for programmers.
- [docs/build-design.md](docs/build-design.md): how the code is built, the memory layout and the milestones.
- [docs/spec-plan.md](docs/spec-plan.md): the plan and the rulings.
- [docs/phase0-surface.md](docs/phase0-surface.md) and [docs/phase0-f37d.md](docs/phase0-f37d.md): the lab notes
  behind them.
- [docs/spec-completeness.md](docs/spec-completeness.md): what is still open.
- [TODO.md](TODO.md): the work list.

## Licence

BSD-2-Clause, see [LICENSE](LICENSE).
