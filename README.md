<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos

A clean-room, open-source `MSXDOS.SYS` and `COMMAND.COM`, compatible with MSX-DOS 1.03 and COMMAND 1.08.

It is a companion to [zerobas](https://github.com/andete/zerobas), a clean-room MSX1 BASIC and disk ROM. With
zerobas's disk ROM, these two files make a bootable MSX-DOS 1 disk with no Microsoft bytes anywhere on it. They are
also meant to run on a stock MSX1 or MSX2 with its own disk ROM.

**State:** the specification phase. Nothing is built yet. The plan is [docs/spec-plan.md](docs/spec-plan.md); the
pickup list is [TODO.md](TODO.md). The documentation is a deliverable of its own: the commands are documented in
[docs/command/](docs/command/README.md), the interfaces (boot-in, the ROM surface, the program environment, the shell,
with an address map) in [docs/interface/](docs/interface/README.md); the lab notes behind them are
[docs/phase0-surface.md](docs/phase0-surface.md) and [docs/phase0-f37d.md](docs/phase0-f37d.md); what is still open is in
[docs/spec-completeness.md](docs/spec-completeness.md). How the code will be built: [docs/build-design.md](docs/build-design.md)
(DRAFT).

## The clean-room rule

Microsoft's `MSXDOS.SYS` and `COMMAND.COM`, and every reference ROM, are **oracles only**. We run them and observe
inputs and outputs: screen, RAM, registers, disk-image contents, I/O traffic. We never disassemble them, never read
their bytes as code, and never follow or record a program counter inside them.

- What counts as an allowed source: [docs/allowed-sources.md](docs/allowed-sources.md). In short: the published
  MSX-DOS / BDOS interface (the MSX2 Technical Handbook and the MSX Technical Data Book), ECMA-107 for FAT12,
  and our own black-box measurements. Never a disassembly, the MSX Red Book, or community reverse-engineering
  compilations.
- How the paper trail is audited: [docs/clean-room-audit.md](docs/clean-room-audit.md).
- **Here, the reference code lives in RAM** (the resident kernel and COMMAND.COM's image) and on every disk image.
  Probes capture those ranges as hashes only; see [docs/spec-plan.md](docs/spec-plan.md) section "Clean-room
  hazards".
- No Microsoft file, and no disk image holding one, is ever committed (`.gitignore` refuses `*.dsk`).

## Build

Nothing to build yet. The toolchain will be the same as zerobas's: `pasmo` (0.5.3 or newer), `python3` and
`openMSX` for the probes.

```bash
make check
```

runs the static checks that exist today (temp root, TODO index, doc links, the capture library).

## Licence

BSD-2-Clause, see [LICENSE](LICENSE).
