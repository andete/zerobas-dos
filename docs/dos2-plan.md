<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — the plan of 2026-12-26, carried out

All of it was done and released in 1.1 (2026-12-27): the two system files and the seven tools. The plan is kept as it was written. How things are
now, sizes included: [dos2-build.md](dos2-build.md), [command2-build.md](command2-build.md), [tools2-build.md](tools2-build.md) and [the interface](interface/dos2.md).
Points marked **ruled** are Joost's; the rest was proposed.

## Scope

- **Ruled (2026-12-26):** zerobas-dos writes the two system files, MSXDOS2.SYS and COMMAND2.COM. The kernel ROM is
  zerobas's, later. Until then ours run on existing DOS 2 kernels.
- Proposed: in this repository, beside MSX-DOS 1. Shared: the probes, the comparator, the clean-room rules, CI, the
  release script. Its own: `src/msxdos2/`, `src/command2/`, `tests/recorded2/`, doc pages, a release zip and a version
  number.
- **Wanted (Joost, 2026-12-26):** our own XCOPY "and friends" beside COMMAND2.COM: XCOPY, XDIR, CHKDSK, DISKCOPY,
  FIXDISK, UNDEL. KMODE too (Joost, 2026-12-27: "with 1.1, we're in no rush"): it is on ASCII's
  English disk and on the FS-A1GT's. They are ordinary programs on the published
  calls, so they do not depend on the two system files and can be written in any order.
- Not in scope: the kernel, Disk BASIC 2, FAT16, hard-disk drivers.

## Versions

| | role |
| --- | --- |
| kernel 2.20 (ASCII's cartridge) | first reference: the published specifications describe 2.20 |
| kernels 2.30 / 2.31 (turbo R) | second reference |
| MSXDOS2.SYS 2.30 and COMMAND2.COM 2.31 | **ruled (2026-12-26):** what ours follow, as 1.11 was for DOS 1: the last of ASCII's; they start on all three kernels |
| Nextor | a machine to run ours on, never a source |
| club releases and patched files (2.22, 2.32 to 2.4x) | not followed |

Measured with [dos2_ver.py](../probes/dos/dos2_ver.py) ([dos2_ver_20261226.out](../evidence/dos2_ver_20261226.out)): the
pair 2.30 + 2.31 starts and answers VER on kernels 2.20, 2.30 and 2.31. There is also an MSXDOS2.SYS that reports 2.31;
who made it is not known. The FS-A1GT's own system disk has the same MSXDOS2.SYS 2.30, but COMMAND2.COM **2.30** (1990);
2.31 (1991-06-19, ASCII's by its own text) is on hand in identical copies from two places, one with a full Japanese
file set; neither is an untouched disk dump. The original 2.20 pair (1988) is on hand and starts on all three kernels as
well: it shows which of 2.30 / 2.31's answers are later changes from the 2.20 specifications.

## Sources

- Published, used for the interface: the MSX-DOS 2.20 Program Interface and Function specifications (rated in
  [allowed-sources.md](allowed-sources.md)), and ASCII's 2.20 command manual, all three in the MSX Assembly
  Page's `dos2info.lzh`. The System Specification: version 2.00 (1986-11-26) as a scan on archive.org, older than the
  files we follow, so what it says is checked by measuring; 2.20's is not found.
- **Not a source: Nextor's code, and any source of the MSX-DOS 2 kernel or COMMAND2.** They derive from the original,
  and Nextor's licence allows neither commercial use nor forks without permission. Running Nextor is fine.
- Everything else is measured black-box, as for DOS 1. **Ruled (2026-12-26):** which system calls the original COMMAND2.COM
  makes may be recorded, with their registers ([spec-plan.md](spec-plan.md), Rulings, has the limits). Phases 2 and 3 were
  done without it.

The machine: an MSX2 or later with at least 128 KB of mapped RAM (System 2.00, 1.1). MSX1 is out.

## The contracts

The same five boundaries as DOS 1 ([spec-plan.md](spec-plan.md)); what changes:

| | contract | new for DOS 2 |
| --- | --- | --- |
| A | boot-in | published (System 2.00, 2.2): the kernel looks for MSXDOS2.SYS in the root of the boot drive, then of every drive, reads it to `$0100` and jumps there; page 0 is already set up. The boot sector is called once first, so a disk can start something of its own, but unlike DOS 1 it does not load the system |
| B | kernel surface | outline published (System 2.00, 2.4): MSXDOS2.SYS moves itself to the top of page 3, points `$0005` and `$F37D` at its own entry, copies parameters through its own page-3 buffers, pages in the kernel's code and data segments and calls it in page 0; it takes disk errors and aborts from `KDSK_VECT` and `KAB_VECT`. The addresses are not published, **and not needed: `$F37D` and the published vectors do the job** ([dos2.md](interface/dos2.md)) |
| C | program environment | 49 calls 40h-70h beside the CP/M-style ones; mapper support routines; abort and disk-error handlers; environment strings; standard file handles |
| D | shell loading | the SHELL item, fork / join around a program, reload after it, the "Insert COMMAND2.COM disk" path |
| E | user | 33 internal commands (39 names) by the 2.20 manual; CHKDSK, DISKCOPY, FIXDISK, UNDEL, XCOPY and XDIR are separate programs; paths, pipes and redirection, history and line editing, environment items, AUTOEXEC / REBOOT |

## Phases

1. **Size it.** Versions on hand; the call list MSXDOS2.SYS makes at boot and per function; which functions it handles
   itself. Ends with a go / no-go on contract B. **Done 2026-12-26: go** ([dos2.md](interface/dos2.md)): the original
   COMMAND2.COM works on a 1 KB stand-in that uses only published kernel entries, the same on the three kernels.
   So MSXDOS2.SYS is the small part, and most of the work is COMMAND2.COM.
2. **Record.** Sessions for every command under the original files on the reference kernels: the acceptance bar.
   **Done 2026-12-26:** 28 scripts, 82 runs, the six separate programs included; the three kernels answer alike but for the date
   format, VERIFY's start value, VER and FORMAT's questions. The pages: [docs/command2](command2/README.md).
3. **MSXDOS2.SYS**, tested with the original COMMAND2.COM. **Done 2026-12-26:** 2273 bytes, on published kernel entries
   only; all 88 recorded sessions agree with it in the original's place ([dos2-build.md](dos2-build.md)).
4. **COMMAND2.COM**: line editor and simple commands; directories and file commands; batch files and environment;
   redirection and pipes. **Done 2026-12-26:** 12672 bytes; all 109 recorded sessions agree with it, on the original
   MSXDOS2.SYS and on ours, as fast as the original ([command2-build.md](command2-build.md)).
5. **The separate tools:** XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL, each with its page and recorded answers.
   **Done 2026-12-26:** 500 to 3991 bytes each; 156 of 156 sessions agree, damaged disks included, and so do CHKDSK and UNDEL on
   disks made at random ([tools2-build.md](tools2-build.md)).
6. **Programs, real hardware, release.** Released; real hardware is left. Programs in the emulator: done 2026-12-27, 234 of them, the
   original system files beside ours. Found and fixed: room for resident programs in high memory, LOAD_FLAG, SET's order after an
   inner shell, and keys typed before a question; three differences were not explained then, and are now ([dos2-build.md](dos2-build.md)). Released in 1.1,
   before the test on real hardware (Joost, 2026-12-27: "1.1 is good, publish it now"). That test: spring 2027. Later: zerobas's kernel.

**The documentation is as much part of the release as the files (Joost, 2026-12-26), as for DOS 1.** Every phase ends
with its pages: the interfaces as they are measured, one page per command, each statement with its evidence. A release
without them is not finished.

## Risks

- Going through `$F37D` costs 0.1 to 0.2 ms a call and no difference in behaviour was found ([dos2-build.md](dos2-build.md)). The
  unpublished direct way stays a fallback, and would need a ruling first.
- CHKDSK, FIXDISK and UNDEL repair disks: a mistake there loses data. So they were tested on random damage too, and judged without the original ([tools2-build.md](tools2-build.md)). A hard disk was tried in the emulator since ([testing.md](testing.md)); real hardware is still untried.
- COMMAND2.COM is about three times COMMAND.COM (15.5 KB against 5 KB); ours is 11.9 KB in 1.1.
- CI has no free DOS 2 kernel of ours to run on. Whether a Nextor ROM may be used there has to be checked against its
  licence.

## To rule (both settled: one repository, and 1.1 came before the hardware test)

1. The repository layout above.
2. When: before or after the first real-hardware test of DOS 1 (2027-03-20 at the earliest).
