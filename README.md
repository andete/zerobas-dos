<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos

An open-source MSX-DOS for MSX computers, written from scratch. It runs MSX-DOS programs and batch files, and has the same commands as
the originals. There are two versions:

| | MSX-DOS 1 | MSX-DOS 2 |
| --- | --- | --- |
| runs on | any MSX with a disk drive and 64 KB of RAM, MSX1 included | an MSX with an MSX-DOS 2 kernel (2.20 or later) in ROM: an MSX turbo R, or an MSX-DOS 2 cartridge |
| has | the basic disk commands | also subdirectories, a RAM disk, undelete, pipes and more |
| replaces | Microsoft's `MSXDOS.SYS` 1.03 and `COMMAND.COM` 1.11 | ASCII's `MSXDOS2.SYS` 2.30, `COMMAND2.COM` 2.31 and the tools `XCOPY`, `XDIR`, `CHKDSK`, `DISKCOPY`, `FIXDISK`, `UNDEL` and `KMODE` |
| commands | [MSX-DOS 1 commands](docs/command/README.md) | [MSX-DOS 2 commands](docs/command2/README.md) |

Not sure which one? Take MSX-DOS 1, unless you know that your machine has MSX-DOS 2 in ROM. The kernel itself is not part of this project.

[Download](#download) · [Getting started](#getting-started) · [Documentation](#documentation) · [Known limits](#known-limits) ·
[Building](#building) · [Contributing](#contributing)

## Download

The latest version is **1.1**. Take one of the two zips from the [releases page](https://github.com/andete/zerobas-dos/releases):

| zip | what is in it |
| --- | --- |
| `zerobas-dos-msxdos1-1.1.zip` | a bootable 720 KB disk image, a 360 KB one for single-sided drives, and the two files on their own |
| `zerobas-dos-msxdos2-1.1.zip` | a bootable 720 KB disk image, and the nine files on their own |

Each also has a short `README.TXT` and the licence. The disks hold nothing of Microsoft's or ASCII's.

## Getting started

**In an emulator:** put the disk image in drive A and start the machine. With [openMSX](https://openmsx.org), for example:

```bash
openmsx -machine Philips_NMS_8250 -diska zerobas-dos-msxdos1-1.1-720k.dsk
```

```bash
openmsx -machine Panasonic_FS-A1ST -diska zerobas-dos-msxdos2-1.1-720k.dsk
```

**On a real MSX:** write the disk image to a floppy disk. Use the 360 KB image for a single-sided drive.

**On a disk of your own:** format it on the MSX, copy the system files onto it (`MSXDOS.SYS` and `COMMAND.COM`, or `MSXDOS2.SYS` and
`COMMAND2.COM`), and start from it.

You get a banner and then the prompt, `A>`. MSX-DOS 1 first asks for the date on machines without a clock. Type `DIR` to see what is on the disk, or the
name of a program to start it. In MSX-DOS 2, `HELP` lists the commands.

## Documentation

The documentation is as much a part of this project as the files: it describes how MSX-DOS 1 and 2 behave, measured on the original files.<!-- github only -->
It can also be read as a website: [andete.github.io/zerobas-dos](https://andete.github.io/zerobas-dos/).<!-- /github only -->

| for | MSX-DOS 1 | MSX-DOS 2 |
| --- | --- | --- |
| **users** | [the commands](docs/command/README.md), [the command line](docs/command/command-line.md), [batch files](docs/command/batch.md), [messages](docs/command/messages.md) | [the commands and tools](docs/command2/README.md), [the command line and errors](docs/command2/command-line.md), [batch files](docs/command2/batch.md), [settings](docs/command2/environment.md) |
| **programmers**: what a program can rely on | [the interfaces](docs/interface/README.md) | [the interface](docs/interface/dos2.md) |
| **the curious**: how ours is built | [design](docs/build-design.md) | [MSXDOS2.SYS](docs/dos2-build.md), [COMMAND2.COM](docs/command2-build.md), [the tools](docs/tools2-build.md) |

How the behaviour was measured is in [spec-method.md](docs/spec-method.md) and [spec-plan.md](docs/spec-plan.md). Open work is in [TODO.md](TODO.md); what is not measured yet is under **Open** on each page.

## Known limits

Both versions were developed and tested in openMSX; a first run on real hardware is planned for spring 2027. [How it is tested](docs/testing.md)
has the machines and the results.

**MSX-DOS 1**
- A few programs behave differently, because they depend on something MSX-DOS does not promise: memory they never loaded, or
  COMMAND.COM's own code ([details](todo/done/D-P0CORPUS.md)).
- With [C-BIOS](https://github.com/cbios/cbios), use version 0.35 or later.
- If cartridges take a lot of memory from the disk ROM, more than 25 pages of 256 bytes, it stops with "not enough memory". Microsoft's copes with 27. No known cartridge
  takes that much ([details](todo/done/D-M4RELOC.md)).

**MSX-DOS 2**
- Of 234 programs tried, 21 do not do the same as under the original files. Most of these use memory that is not theirs; three crash under both, in different ways
  ([details](docs/dos2-build.md)).
- On a hard disk, `CHKDSK` and `UNDEL` work on FAT12 partitions only, as ASCII's own do. Starting from a hard disk was tried with a Sunrise IDE interface,
  on ASCII's kernels 2.20, 2.30 and 2.31 and on Nextor.
- `HELP` lists the commands, but `HELP COPY` finds nothing in 1.1: the [help files](src/help/README.md) come with the next release.
- Small differences from the originals are listed on the pages of the commands.

## Building

You need `pasmo` (0.5.3 or newer), `python3` and `make`; `make check` also needs `tclsh`.

| command | what it does |
| --- | --- |
| `make dos` | builds the MSX-DOS 1 files in `build/` |
| `make dos2` | builds the MSX-DOS 2 files |
| `make release` | builds both release zips in `build/release/`. The same source always gives the same zips |
| `make check` | runs the quick checks, which need no emulator |

To run it in an emulator and compare it with the original files, see [docs/testing.md](docs/testing.md).

## Clean room

zerobas-dos contains no code of Microsoft or ASCII, and none was looked at to write it. Their MSX-DOS files and the machines'
ROMs were only run, as black boxes: we watch what goes in and what comes out (the screen, memory, registers, the
disk), and never disassemble them or trace their code. For MSX-DOS 2 that includes which system calls `COMMAND2.COM` makes, never how.

What was allowed as a source:
- the published MSX-DOS interface (the MSX2 Technical Handbook and the MSX Technical Data Book);
- ASCII's published MSX-DOS 2 manuals and specifications, and the MSX Datapack;
- ECMA-107 for the FAT12 disk format;
- the chips' own datasheets (the Z80, the disk controllers);
- our own measurements.

Disassemblies, the MSX Red Book and community reverse-engineering notes were not used. The full rules are in
[docs/allowed-sources.md](docs/allowed-sources.md), and how they are checked is in
[docs/clean-room-audit.md](docs/clean-room-audit.md). No file of Microsoft or ASCII, and no disk image holding one, is
ever committed.

## Contributing

**Reports are very welcome**: a program that behaves differently than under the original MSX-DOS, a problem on real hardware, or a mistake in
the documentation. Please [open an issue](https://github.com/andete/zerobas-dos/issues) and say which machine (or emulator and machine) you used and what you typed.

For now, only the maintainer writes code: every line has to meet the clean-room rules above, and there is no way yet to check that for code from
others.

## Related projects

[zerobas](https://github.com/andete/zerobas) is an open-source MSX1 BASIC and disk ROM. Together with zerobas-dos it gives a bootable MSX-DOS 1 system
without any Microsoft code.

## Licence

BSD 2-Clause, see [LICENSE](LICENSE).

MSX and MSX-DOS are trademarks of their owners; zerobas-dos is not affiliated with them.
