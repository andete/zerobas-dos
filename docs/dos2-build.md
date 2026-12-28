<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# MSX-DOS 2 — how our MSXDOS2.SYS is built

The interface it keeps to is [interface/dos2.md](interface/dos2.md); the plan is [dos2-plan.md](dos2-plan.md). It follows ASCII's
MSXDOS2.SYS 2.30, needs a kernel 2.20 or later, and is tested with the original COMMAND2.COM 2.31 and with
[ours](command2-build.md). Released since 1.1.

`make dos2` makes `build/MSXDOS2.SYS`: 2612 bytes (the original: 4870).

## Two files

- [msxdos2.asm](../src/msxdos2/msxdos2.asm), the start: runs once at `$0100`. It checks the memory, copies the resident part up,
  asks the kernel for the mapper routines, puts the disk-error and end routines in `$F323` and `$F325`, works out the first
  command line, prints the banner and goes to the warm boot.
- [resident.asm](../src/msxdos2/resident.asm), at `$DB00` when nothing else has taken memory: the `$0005` entry, the CP/M BIOS table (`$DD00`), the disk-error
  question, the end of a program and the warm boot, which loads the shell. Code to `$E28E`, variables and two stacks to
  `$E706`. The kernel's memory begins at `$E7B5` or higher on the three kernels.

[make_sys2.py](../tools/make_sys2.py) puts the file together: the start, the resident part, and a table of the 289 bytes that
change when the resident part goes to another page.

## The release disk

[make_release.py](../tools/make_release.py) puts the two system files and the seven tools on a 720 KB disk. Its boot sector is ours
([boot2.asm](../src/msxdos2/boot2.asm)): disk parameters, a volume id, which UNDEL needs, and nothing to load, because the kernel finds MSXDOS2.SYS itself. On a machine
without an MSX-DOS 2 kernel it says `This disk needs MSX-DOS 2` and, after a key, the disk ROM goes on to BASIC. Every copy of the
image has the same volume id until FIXDISK `/S` or FORMAT gives another. Started on seven machines, with and without the kernel:
[dos2rel](../evidence/dos2rel_20261227.out), [dos2rel_probe.py](../probes/dos/dos2rel_probe.py).

## Decisions

- **Only the kernel's published entry**, `$F37D`, for function calls. Three measured addresses besides: `$F349`, `$F371` and `$F374`. The original is described as calling the kernel directly, through
  entries that are not published; we did not look for them and do not need them.
- **A short way for most calls.** A table says for each function what it points at. Where that is nothing, the registers
  are saved, the kernel called and the registers put back. Otherwise a string, FCB, line buffer or file info block that
  lies in page 1 or may reach into it goes through a buffer in page 3, and pointers the kernel gives back are made the
  program's own again. File data needs no buffer.
- **It moves out of the way.** The start reads the cell `$F349`, the bottom of the memory in use, and places the resident part
  a whole number of pages lower when it has to, on the page where the original's would be. So a program that takes high memory
  from BASIC and returns with `CALL SYSTEM` keeps it ([interface](interface/dos2.md), A). It uses its own stack before it
  copies anything: low down, the new place covers the kernel's (`$C1FA`).
- **Calls from inside a disk-error routine** must stay on the kernel's stack, as the kernel starts its own afresh for any
  other. While such a routine runs, the first instruction of the short way is a jump to the long one. It is not done at
  the entry's own jump, because COMMAND2.COM's `$0005` does not come by it.
- **Our own text**: the second line of the banner is ours. The messages a user has to recognise (the disk-error question, "Insert
  COMMAND2.COM disk") are the original's.
- **Not copied:** what registers hold by accident after a call (addresses in the system's own memory), the two
  undocumented flag bits, and SP at the shell's start (`$DAFE`; the original's is `$DCFE`, inside its own memory).

## How it compares

Repeat everything with [dos2sys.sh](../probes/dos/runs/dos2sys.sh); the original runs beside ours each time.

| | |
| --- | --- |
| recorded sessions | 299 of 299 agree, on the kernels 2.20, 2.30, 2.31 and a machine with two drives, beside the original COMMAND2.COM and beside ours ([dos2ses](../evidence/dos2ses_20261227.out); the first 88: [dos2ours](../evidence/dos2ours_20261226.out)). Two differences are allowed: the copyright line, and a file's time by up to 4 s |
| function calls | 786 of 786 answered alike on each of the three kernels: 131 calls with data and stack in pages 0, 1, 2 and 3 and across `$4000` ([dos2call](../evidence/dos2call_20261227.out); the first time: [26 December](../evidence/dos2call_20261226.out)) |
| the shell's start and end | the same in 98 runs ([dos2shell](../evidence/dos2shell_20261226.out)) |
| memory taken by another program | the same addresses as the original in every case that starts, `($F349)` from `$E7B0` to `$CC20` ([dos2low](../evidence/dos2low_20261227.out)) |
| LOAD_FLAG, `$F37D` called by a program | the same on the three kernels ([dos2flag](../evidence/dos2flag_20261227.out)) |
| own error and abort routines, BIOS table | the same, 56 records ([dos2hand](../evidence/dos2hand_20261226.out)); only on the 2.20 kernel |
| speed ([dos2time](../evidence/dos2time_20261226.out), the build of 26 December) | from power-on to the prompt within 0.1 s, `CALL SYSTEM` within 0.2 s. A call costs 0.1 to 0.2 ms more: printing by function 02h takes a tenth longer on a 3.5 MHz machine and a third longer on a turbo R, though in time that is the smaller difference; printing by 09h and file work the same |
| our stacks | 30 of 128 and 148 of 288 bytes used ([dos2hand](../evidence/dos2hand_20261226.out)) |

## Open

- A machine whose disk interfaces take more memory: tried by lowering `$F349` by hand only, not on such a machine.
- Real hardware; a printer or serial driver on the BIOS table; kanji mode.
- Programs of others: 234 different programs of a private collection were run under the original pair and under ours, on an FS-A1ST with a copy of
  the disk each came from, and alone; those that were not simply the same, also on an FS-A1GT and on a 2.20 machine. With their own disk 208 do
  the same (79 of them only when both start with the same memory: they go by what is left in it), 14 differ between two runs of the original too,
  and 12 differ. Of the 18 that differ anywhere, 15 are explained by the program: most jump to a fixed address inside the original
  MSXDOS2.SYS, such as `$E000` or `$E021`, or write over the system's memory. The other
  three crash or break the system under the original too, only in another way ([dos2prog](../evidence/dos2prog_20261227.out), [dos2odd](../evidence/dos2odd_20261228.out)):
  one calls an internal address of a disk ROM, one runs into nonsense after a key press, and one ends without giving back the timer hook (`$FD9F`).
  The final files of 1.1 were run with the programs' own disks once more: 206 the same, 14 vary by themselves, 14 differ. Three of those are new, 21 in all: they
  too run into memory that is not theirs, so what they do changes with every build ([dos2prog11](../evidence/dos2prog11_20261227.out)).
- Four disks with MSX-DOS 2 programs print the same as under the original in 11 of 12
  starts; one of them does not work on a 2.20 machine with either ([dos2disks](../evidence/dos2disks_20261227.out)).
