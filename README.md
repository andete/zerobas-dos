<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos

Open-source MSX-DOS for MSX computers, written from scratch. There are two, each with a zip of its own in every release:

**MSX-DOS 1**: `MSXDOS.SYS` and `COMMAND.COM`, compatible with Microsoft's MSX-DOS 1.03 and COMMAND.COM 1.11 (Tim Paterson's
fixed build of 1.08). It has no subdirectories, no memory mapper support and no DOS 2 function calls. It is the small DOS that
runs on any MSX with a disk drive and 64 KB of RAM, MSX1 included.

**MSX-DOS 2** (new in 1.1): `MSXDOS2.SYS`, `COMMAND2.COM` and the tools `XCOPY`, `XDIR`, `CHKDSK`,
`DISKCOPY`, `FIXDISK`, `UNDEL` and `KMODE`, compatible with ASCII's 2.30 / 2.31. They need an MSX-DOS 2 kernel (2.20 or later) in ROM, as in an
MSX turbo R or an MSX-DOS 2 cartridge; the kernel is not part of this project. See [MSX-DOS 2](#msx-dos-2).

It is the companion of [zerobas](https://github.com/andete/zerobas), an open-source MSX1 BASIC and disk ROM. Together
they give a bootable MSX-DOS 1 system without any Microsoft code. The two MSX-DOS 1 files also run on an ordinary MSX1 or
MSX2 with its own disk ROM.

The project has two parts, and the second matters as much as the first:

1. **The DOS**: the files, ready to put on a boot disk.
2. **The documentation**: a description of how MSX-DOS 1 and 2 behave, measured on the original files, for users and
   for anyone writing or testing a DOS or a program. See [Documentation](#documentation) below.

## Documentation

For users:
- **[The commands](docs/command/README.md)**: one page per built-in command (`DIR`, `COPY`, `FORMAT`, `MODE`, ...),
  plus [the command line](docs/command/command-line.md), [batch files](docs/command/batch.md) and
  [every message](docs/command/messages.md) COMMAND.COM can show.

For programmers:
- **[The interfaces](docs/interface/README.md)**: what a program can rely on (the BDOS call at `$0005`, page 0,
  `($0006)`), how MSXDOS.SYS starts, which disk ROM entries it uses, and how it works with COMMAND.COM, with an
  address map.

About this project:
- [docs/build-design.md](docs/build-design.md): how the code is built and laid out in memory, and the milestones.
- [docs/spec-plan.md](docs/spec-plan.md) and [docs/spec-method.md](docs/spec-method.md): how the behaviour was
  measured.
- [docs/spec-completeness.md](docs/spec-completeness.md): what had to be known before the code was written (a map,
  kept as it was; what is open now is in [TODO.md](TODO.md)).
- [docs/machines.md](docs/machines.md): the 32 openMSX machines with a disk drive that ours was run on against
  Microsoft's pair, beyond the four reference machines, and what differed (only timing and the machines' own ways).
- [TODO.md](TODO.md): the work list.

## MSX-DOS 2

Released since 1.1, as a zip with the files and a bootable 720 KB disk. That disk starts, and all
its tools run, on the kernels 2.20, 2.30 and 2.31 in openMSX ([dos2rel](evidence/dos2rel_20261227.out)). It also starts from a hard disk partition,
tried with the Nextor kernel ([harddisk](evidence/harddisk_20261227.out)); CHKDSK and UNDEL work on FAT12 partitions only,
as ASCII's own do ([harddisk_orig](evidence/harddisk_orig_20261227.out)).

Of 234 programs of a private collection, 21 do not do the same as under the original files: most of them use memory that is not
theirs, three are not explained ([dos2-build.md](docs/dos2-build.md), Open).

- **[The commands and tools](docs/command2/README.md)**: what each one does, measured on ASCII's own files.
- **[The interface](docs/interface/dos2.md)**: what MSXDOS2.SYS offers a program and COMMAND2.COM.
- How ours are built and how they compare: [MSXDOS2.SYS](docs/dos2-build.md), [COMMAND2.COM](docs/command2-build.md),
  [the tools](docs/tools2-build.md).
- [The plan](docs/dos2-plan.md).

## Status

This section is about MSX-DOS 1.

Version **1.1** (2026-12-27) adds MSX-DOS 2; the MSX-DOS 1 files are those of 1.0.1 (1.0, 2026-12-20, was the first full release; 1.0.1 gave back the registers of a DOS call and a
program's start as Microsoft's: [D-BDOSREGS](todo/done/D-BDOSREGS.md)): it boots, the commands work, and programs start and return to the
prompt. (The earlier 0.1-preview followed COMMAND.COM 1.08.)

It has been tested in the [openMSX](https://openmsx.org) emulator on a National CF-3300 and a Philips VG-8020 with
the HBD-F1 drive (MSX1), and a Philips NMS 8250 and NMS 8255 (MSX2). Each test session is recorded with Microsoft's two files, then
replayed with ours, and the screen, the DOS calls and the disk must come out the same. Each of our files was also
tested alongside Microsoft's other file. A fifth machine, [C-BIOS](https://github.com/cbios/cbios) with zerobas's
disk ROM, runs in CI on every push. A first run on real hardware is planned for spring 2027.

Known limits:
- Every distinct .COM program of a 137-disk corpus was run under Microsoft's DOS and ours. Where they differ, the
  program depends on something MSX-DOS does not promise: memory it never loaded, COMMAND.COM's own code, or
  registers the published interface leaves open. These are documented as not supported
  ([D-P0CORPUS](todo/done/D-P0CORPUS.md)).
- On C-BIOS 0.35 with its disk ROM (zerobas's), ours agrees with Microsoft's files in all 28 test sessions, and CI
  replays all 28 there ([cb035_ours_20261220.out](evidence/cb035_ours_20261220.out)). C-BIOS 0.34 carried an older
  zerobas disk ROM on which 8 of them differed (Retry after a disk error, a write-protected disk:
  [D-M3CBIOS](todo/done/D-M3CBIOS.md)); use 0.35 or later.
- A cartridge that takes RAM from the disk ROM pushes MSX-DOS lower in memory. Microsoft's DOS copes with up to 27
  pages (256 bytes each) of this, ours with 25; beyond that ours stops with "not enough memory"
  (a known limit, as no known cartridge takes that much: [D-M4RELOC](todo/done/D-M4RELOC.md)).

Problems found on real hardware or with real programs are very welcome; see [Contributing](#contributing).

## Using it

Download a zip from the [releases page](https://github.com/andete/zerobas-dos/releases).

**MSX-DOS 2** (`zerobas-dos-msxdos2-…zip`): a bootable 720 KB disk image with `MSXDOS2.SYS`, `COMMAND2.COM` and the seven tools, the same
files on their own, a `README.TXT` and the licence. It needs a machine with an MSX-DOS 2 kernel in ROM, for example:

```bash
openmsx -machine Panasonic_FS-A1ST -diska zerobas-dos-msxdos2-1.1-720k.dsk
```

**MSX-DOS 1** (`zerobas-dos-msxdos1-…zip`) contains:
- a bootable 720 KB disk image (double-sided) with our two files and nothing of Microsoft's, ready for an emulator
  or to write to a floppy;
- the same as a 360 KB single-sided image, for the single-sided drives common on MSX1. Both boot on the four machines and C-BIOS in openMSX
  ([release_boot11_20261227.out](evidence/release_boot11_20261227.out));
- `MSXDOS.SYS` and `COMMAND.COM` on their own;
- a short `README.TXT` and the licence.

To use the two files on a disk of your own, format it on an MSX (`CALL FORMAT` in Disk BASIC, or MSX-DOS's
`FORMAT`), copy `MSXDOS.SYS` and `COMMAND.COM` onto it, and boot from it.

To try it in openMSX, insert the disk image in drive A of an MSX with a disk drive and start it, for example:

```bash
openmsx -machine Philips_NMS_8250 -diska zerobas-dos-msxdos1-1.1-720k.dsk
```

You get the banner, the date prompt on machines without a clock, and
`A>`.

For developers, to run it on C-BIOS with zerobas's disk ROM from a checkout:

```bash
make dos && python3 -u probes/dos/runs/cb_desk.py
```

This needs the C-BIOS disk machine installed in openMSX; [cbios_machine.py](probes/dos/cbios_machine.py) builds it.

## Building

You need `pasmo` (0.5.3 or newer), `python3` and `make`.

```bash
make dos
```

This writes `build/MSXDOS.SYS` and `build/COMMAND.COM`. `make dos2` writes the MSX-DOS 2 files.

```bash
make release
```

This builds the two release zips, MSX-DOS 1 and MSX-DOS 2, into `build/release/` ([make_release.py](tools/make_release.py)). The same
source always gives the same zips.

```bash
make check
```

This runs the quick checks that need no emulator: the doc links, the message list, the test tooling and the
source-citation audit. It also needs `tclsh`.

## Testing against Microsoft's MSX-DOS

The tests in [probes/dos/](probes/dos/) run openMSX without a window. You need:
- openMSX and `tclsh` (CI uses Ubuntu's openMSX package);
- the ROMs of the test machines installed in openMSX: `National_CF-3300`, `Philips_NMS_8250`,
  `Philips_NMS_8255`, and `Philips_VG_8020_HBDF1` (a machine file from the zerobas project, put in openMSX's user
  `share/machines`);
- for the C-BIOS runs, a [C-BIOS](https://github.com/cbios/cbios) checkout next to this one (or set `CBIOS_REPO`);
  for zerobas's own machine, a zerobas checkout next to this one (or set `ZEROBAS_REPO`);
- to run Microsoft's files, your own disk image with MSX-DOS 1.03, given in `DOSDISK`, and one with COMMAND.COM 1.11
  (the fixed build: SHA1 `af5f2ef3...`; [find_command.py](probes/dos/find_command.py) tells it), given in `DOSCMD`.
  The tests only ever use a copy of them.

None of these are in the repository. The recorded sessions are in [tests/recorded/](tests/recorded/) and
[tests/recorded_cb/](tests/recorded_cb/), the test scripts in [probes/dos/runs/](probes/dos/runs/), and their
outputs in [evidence/](evidence/).

Replay Microsoft's files against the recordings (this checks the test setup itself):

```bash
DOSDISK=/path/to/msxdos103.dsk DOSCMD=/path/to/command111.dsk bash probes/dos/runs/recorded.sh verify
```

Run our two files through one session, here `cmd_dir`:

```bash
SUBJECT_FILES="MSXDOS.SYS COMMAND.COM" DOSDISK=/path/to/msxdos103.dsk DOSCMD=/path/to/command111.dsk bash probes/dos/runs/subject.sh cmd_dir
```

Run what CI runs, our files on C-BIOS, with no Microsoft file needed:

```bash
SUBJECT_CB=1 bash probes/dos/runs/subject.sh $(grep -v "^#" tests/recorded_cb/ci_scripts.txt)
```

## Clean room

zerobas-dos contains no Microsoft code, and none was looked at to write it. Microsoft's MSX-DOS and the machines'
ROMs were only run, as black boxes: we watch what goes in and what comes out (the screen, memory, registers, the
disk), and never disassemble them or trace their code.

What was allowed as a source:
- the published MSX-DOS interface (the MSX2 Technical Handbook and the MSX Technical Data Book);
- ECMA-107 for the FAT12 disk format;
- the chips' own datasheets (the Z80, the disk controllers);
- our own measurements.

Disassemblies, the MSX Red Book and community reverse-engineering notes were not used. The full rules are in
[docs/allowed-sources.md](docs/allowed-sources.md), and how they are checked is in
[docs/clean-room-audit.md](docs/clean-room-audit.md). No Microsoft file, and no disk image holding one, is ever
committed.

## Contributing

For now, only the maintainer writes code: every line has to meet the clean-room rules above, and there is no way
yet to check that for code from others.

Reports are very welcome: a program that behaves differently under zerobas-dos than under Microsoft's MSX-DOS 1, a
problem on real hardware, or a mistake in the documentation. Please open an issue and say which machine (or
emulator and machine) you used and what you typed.

## Licence

BSD 2-Clause, see [LICENSE](LICENSE).

MSX and MSX-DOS are trademarks of their owners; zerobas-dos is not affiliated with them.
