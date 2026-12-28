<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# How it is tested

For everyone who wants to know what has been tried, and for developers who want to run the tests. All of it runs in the
[openMSX](https://openmsx.org) emulator, without a window. What is not tested yet is under **Open** on each page and in the
[known limits](../README.md#known-limits).

The method is the same for both versions: a session of typed commands is recorded with the original files, then replayed with ours, and the screen, the
output and the disk must come out the same. Each of our system files was also tested alongside the original's other file.

## MSX-DOS 1

- **Four machines:** a National CF-3300 and a Philips VG-8020 with the HBD-F1 drive (MSX1), a Philips NMS 8250 and NMS 8255 (MSX2).
- **C-BIOS** 0.35 with zerobas's disk ROM: ours agrees with Microsoft's files in all 30 test sessions, and CI replays them on every push
  ([cb035_ours_20261220.out](../evidence/cb035_ours_20261220.out), [cmd_docs_20261228.out](../evidence/cmd_docs_20261228.out)). C-BIOS 0.34 carried an older zerobas disk ROM on which 8 of them differed (Retry after a
  disk error, a write-protected disk: [D-M3CBIOS](../todo/done/D-M3CBIOS.md)).
- **32 more machines** with a disk drive, on 2026-12-19, still against COMMAND.COM 1.08: on 30 only timing and the machines' own ways differed. Two start
  their built-in word processor and could not be judged ([machines.md](machines.md)).
- **Programs:** every distinct .COM program of a 137-disk corpus was run under Microsoft's DOS and ours. Where they differ, the program depends on something
  MSX-DOS does not promise: memory it never loaded, COMMAND.COM's own code, or registers the published interface leaves open. These are documented as
  not supported ([D-P0CORPUS](../todo/done/D-P0CORPUS.md)).
- **Fixed in 1.1.1:** `%0` in an `AUTOEXEC.BAT` is empty, as under Microsoft's files; 1.1 gives `AUTOEXEC` ([cmd_autoexec_fixed](../evidence/cmd_autoexec_fixed_20261228.out)).
- **The release disks** boot on the four machines and C-BIOS ([release_boot111_20261228.out](../evidence/release_boot111_20261228.out)).

## MSX-DOS 2

- **Three kernels:** 2.20 (NMS 8250 with a cartridge), 2.30 (Panasonic FS-A1ST) and 2.31 (FS-A1GT), and a machine with two drives. All 299 sessions
  recorded for 1.1 agree ([dos2ses_20261227.out](../evidence/dos2ses_20261227.out)).
- **Programs:** 234 of a private collection; 21 do not do the same as under the original files ([dos2-build.md](dos2-build.md), Open).
- **A hard disk** on a Sunrise IDE interface with ASCII's kernels 2.20, 2.30 and 2.31: partitions of 4, 15 and 31 MB, a second partition and a floppy;
  the screens say the same as with the original files ([harddisk_ascii](../evidence/harddisk_ascii_20261228.out)).
- **A hard disk partition** with the Nextor kernel ([harddisk](../evidence/harddisk_20261227.out); the original CHKDSK and UNDEL there:
  [harddisk_orig](../evidence/harddisk_orig_20261227.out)).
- **The release disk** starts, and all its tools run, on the three kernels ([dos2rel111](../evidence/dos2rel111_20261228.out)).
- **The help files** (since 1.1.1): `HELP` shows each of the 53 as written, on one screen ([dos2help](../evidence/dos2help_20261228.out)).

## Running the tests

The tests are in [probes/dos/](../probes/dos/), their scripts in [probes/dos/runs/](../probes/dos/runs/), and their outputs in [evidence/](../evidence/). The
recorded sessions are in [tests/recorded/](../tests/recorded/) and [tests/recorded_cb/](../tests/recorded_cb/) (MSX-DOS 1), and
[tests/recorded2/](../tests/recorded2/) (MSX-DOS 2). Run the commands from the root of the checkout.

### Without any file of Microsoft's

This is what CI runs: our MSX-DOS 1 files on C-BIOS. You need openMSX, `tclsh` (CI uses Ubuntu's openMSX package) and a
[C-BIOS](https://github.com/cbios/cbios) checkout next to this one (or set `CBIOS_REPO`).

```bash
SUBJECT_CB=1 bash probes/dos/runs/subject.sh $(grep -v "^#" tests/recorded_cb/ci_scripts.txt)
```

To use it yourself on C-BIOS with zerobas's disk ROM:

```bash
make dos && python3 -u probes/dos/runs/cb_desk.py
```

This needs the C-BIOS disk machine installed in openMSX; [cbios_machine.py](../probes/dos/cbios_machine.py) builds it.

### Against Microsoft's MSX-DOS 1

You also need the following, none of which is in the repository:
- the ROMs of the test machines installed in openMSX: `National_CF-3300`, `Philips_NMS_8250`, `Philips_NMS_8255`, and `Philips_VG_8020_HBDF1` (a machine
  file from the zerobas project, put in openMSX's user `share/machines`);
- for zerobas's own machine, a zerobas checkout next to this one (or set `ZEROBAS_REPO`);
- your own disk image with MSX-DOS 1.03, given in `DOSDISK`, and one with COMMAND.COM 1.11 (the fixed build: SHA1 `af5f2ef3...`;
  [find_command.py](../probes/dos/find_command.py) tells it), given in `DOSCMD`. The tests only ever use a copy of them.

Replay Microsoft's files against the recordings (this checks the test setup itself):

```bash
DOSDISK=/path/to/msxdos103.dsk DOSCMD=/path/to/command111.dsk bash probes/dos/runs/recorded.sh verify
```

Run our two files through one session, here `cmd_dir`:

```bash
SUBJECT_FILES="MSXDOS.SYS COMMAND.COM" DOSDISK=/path/to/msxdos103.dsk DOSCMD=/path/to/command111.dsk bash probes/dos/runs/subject.sh cmd_dir
```

### Against ASCII's MSX-DOS 2

You need the ROMs of the machines, an MSX-DOS 2 system disk image (`DOS2DISK`; only copies are used), a folder with `MSXDOS2.SYS` 2.30 and `COMMAND2.COM` 2.31 (`DOS2SYS`), and one with
the original tools (`DOS2TOOLS`). [session2_probe.py](../probes/dos/session2_probe.py) explains the rest at its top. Our files through one session, here `dir`:

```bash
make dos2 && DOS2SUBJECT=build DOS2DISK=/path/to/dos2.dsk DOS2SYS=/path/to/system DOS2TOOLS=/path/to/tools python3 -u probes/dos/session2_probe.py verify dir
```
