#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""make_release -- the release zips: MSX-DOS 1 (our MSXDOS.SYS and COMMAND.COM, bootable 720 KB and 360 KB disks with them, a
read-me) and MSX-DOS 2 (our MSXDOS2.SYS, COMMAND2.COM, seven tools and the help files, a 720 KB disk with them, a read-me of its own).

    python3 tools/make_release.py            # (make release) writes build/release/zerobas-dos-msxdos1-<VERSION>.zip
                                             # and zerobas-dos-msxdos2-<VERSION>.zip

The disk holds nothing of Microsoft's: it starts from the blank disk zerobas's FORMAT wrote on C-BIOS 0.34's (0.35's: the same bytes) disk
machine (tests/base/cb_formatted.dsk.gz: zerobas's boot sector, empty FATs and root, BSD-2-Clause like this
project), and our two files are added to it. The 360 KB single-sided disk (Joost 2026-12-19: for single-sided MSX1
drives) is the same boot sector with its boot record set to one side -- 720 sectors, media byte F8h, 2-sector FATs --
and empty FATs and root of its own. The MSX-DOS 2 disk has a boot sector of our own behind the same disk parameters
(src/msxdos2/boot2.asm): it holds the volume id MSX-DOS 2 wants. Each zip is reproducible: fixed member times, fixed directory stamps.
"""
import gzip
import hashlib
import os
import struct
import sys
import zipfile

import help_files

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "probes", "dos"))
from disk_probe_bdos import fat12_add  # noqa: E402

VERSION = "1.1.1"                          # one number for both (Joost, 2026-12-27)
DATE = (2026, 12, 28, 12, 0, 0)          # the release's date: the zip members' and the disk entries' stamp
NAME = f"zerobas-dos-msxdos1-{VERSION}"
FILES = ("MSXDOS.SYS", "COMMAND.COM")

NAME2 = f"zerobas-dos-msxdos2-{VERSION}"
FILES2 = ("MSXDOS2.SYS", "COMMAND2.COM", "XCOPY.COM", "XDIR.COM", "CHKDSK.COM", "DISKCOPY.COM", "FIXDISK.COM", "UNDEL.COM", "KMODE.COM")

README = f"""zerobas-dos {VERSION} -- an open-source MSX-DOS 1
=================================================

THIS IS MSX-DOS 1. For MSX-DOS 2, take zerobas-dos-msxdos2 from the same release. (Neither is Nextor.)

zerobas-dos is a clean-room, open-source replacement for Microsoft's MSXDOS.SYS 1.03 and COMMAND.COM 1.11, the
MSX-DOS 1 found on most MSX1 and MSX2 disk systems. It runs MSX-DOS 1 programs (.COM files) and batch files, and
has the same built-in commands (DIR, TYPE, COPY, DEL, REN, DATE, TIME, MODE, VERIFY, PAUSE, REM, BASIC, FORMAT).
It does not have MSX-DOS 2's subdirectories, memory mapper support or environment items.

It boots, the command line works, and programs start and return. It has been tested in the openMSX emulator: on
four machines (National CF-3300, Philips VG-8020 with the HBD-F1 drive, Philips NMS 8250 and NMS 8255), where it
answers as Microsoft's files do in every recorded test session, and on C-BIOS 0.35. Known differences from Microsoft's are listed in the project's README.


What is in this zip
-------------------

  {NAME}-720k.dsk   a bootable 720 KB disk (double-sided, 80 tracks, 9 sectors per track) with our MSXDOS.SYS
                    and COMMAND.COM and nothing else
  {NAME}-360k.dsk   the same on a 360 KB single-sided disk, for single-sided drives (common on MSX1)
                    Both boot sectors are zerobas's, also open source; no byte of either disk is Microsoft's.
  MSXDOS.SYS   the two files on their own, to copy onto a disk of your own
  COMMAND.COM
  README.TXT   this file
  LICENSE.TXT  the licence (BSD 2-Clause)


Using it
--------

In openMSX: insert the .dsk in drive A of an MSX with a disk drive and start the machine (for example
  openmsx -machine Philips_NMS_8250 -diska {NAME}-720k.dsk). You get the banner, the date prompt (on machines without a
  clock), then A>.

On a real MSX: write the 720 KB image to a double-sided disk, or the 360 KB image to any disk for a single-sided
drive (a double-sided drive reads it too).

On a disk of your own: put MSXDOS.SYS and COMMAND.COM on a disk that boots MSX-DOS 1 (in place of Microsoft's
two files). The disk ROM starts MSXDOS.SYS, which loads COMMAND.COM.

Your own programs and batch files go on the same disk; type a program's name at A> to run it.


Known limits
------------

- All testing so far was in openMSX; reports from real machines are welcome.
- When a cartridge takes RAM from the disk ROM, MSX-DOS sits lower in memory. Ours handles 25 pages of 256 bytes
  of that, Microsoft's 27; past that, ours says "not enough memory" and stops.
- A few small differences from Microsoft's remain; see the project's README.


More
----

Source, documentation and the list of differences: https://github.com/andete/zerobas-dos
Each built-in command has its own page there (docs/command/).

zerobas-dos is written without reading Microsoft's code: Microsoft's files were only ever run and observed.
MSX-DOS and MSX are trademarks of their owners; zerobas-dos is not affiliated with them.
"""


README2 = f"""zerobas-dos {VERSION} -- an open-source MSX-DOS 2
=====================================================

THIS NEEDS AN MSX-DOS 2 KERNEL, version 2.20 or later, IN ROM: an MSX turbo R, or an MSX2 with an MSX-DOS 2
cartridge. The kernel is not part of this. Without one, use zerobas-dos's MSX-DOS 1.

zerobas-dos is a clean-room, open-source replacement for ASCII's MSXDOS2.SYS 2.30, COMMAND2.COM 2.31 and the separate
tools XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK, UNDEL and KMODE. It has subdirectories, environment items, pipes and
redirection, batch files, and the same built-in commands as COMMAND2.COM.

It has been tested in the openMSX emulator, on a Panasonic FS-A1ST (kernel 2.30) and FS-A1GT (2.31), and on a
Philips NMS 8250 and NMS 8255 with an MSX-DOS 2 cartridge (2.20).


What is in this zip
-------------------

  {NAME2}-720k.dsk   a bootable 720 KB disk with all the files below and nothing else
                    Its boot sector is ours too; no byte of the disk is ASCII's or Microsoft's.
  MSXDOS2.SYS       the system files on their own, to copy onto a disk of your own
  COMMAND2.COM
  XCOPY.COM  XDIR.COM  CHKDSK.COM  DISKCOPY.COM  FIXDISK.COM  UNDEL.COM
  KMODE.COM
                    the separate tools
  HELP              a directory with the help files for the command HELP
  README.TXT        this file
  LICENSE.TXT       the licence (BSD 2-Clause)


Using it
--------

In openMSX: insert the .dsk in drive A of a machine with an MSX-DOS 2 kernel and start it (for example
  openmsx -machine Panasonic_FS-A1ST -diska {NAME2}-720k.dsk).

On a real MSX: write the image to a double-sided disk.

On a disk of your own: put MSXDOS2.SYS and COMMAND2.COM on it, in place of the originals if it has those. A disk that
MSX-DOS 1 formatted has no volume id, which UNDEL needs: FIXDISK /S gives it one. For HELP with a name, such as HELP COPY,
copy the directory HELP too.


Known limits
------------

- All testing so far was in openMSX; reports from real machines are welcome.
- Hard disks: tried with a Sunrise IDE interface, on the kernels 2.20, 2.30 and 2.31 (partitions of 4, 15
  and 31 MB) and on the Nextor 2.1.4 kernel (4, 15 and 100 MB). CHKDSK and
  UNDEL work on FAT12 partitions only and refuse the others.
- Of 234 programs tried in the emulator, 21 do not do the same as under the original. Most of them use memory that is
  not theirs; three crash under both, in different ways.
- 17 command shells fit inside the first one, 23 with the original.
- KMODE needs a kanji driver in the machine or cartridge. In kanji mode only KMODE itself, the prompt and VER were tried.
- A few small differences are on purpose; the project's documentation lists them.


More
----

Source and documentation: https://github.com/andete/zerobas-dos
Each command has its description there (docs/command2/).

zerobas-dos is written without reading ASCII's or Microsoft's code: their files were only ever run and observed.
MSX-DOS and MSX are trademarks of their owners; zerobas-dos is not affiliated with them.
"""


def dos_date(y, mo, d):
    return ((y - 1980) << 9) | (mo << 5) | d


def dos_time(h, mi, s):
    return (h << 11) | (mi << 5) | (s // 2)


def stamp(img, name):
    """the root entry of NAME gets the release's date and time (bytes 22-25 of the entry)"""
    bps = struct.unpack_from("<H", img, 11)[0]
    root = (struct.unpack_from("<H", img, 14)[0] + img[16] * struct.unpack_from("<H", img, 22)[0]) * bps
    want = name.split(".")[0].ljust(8).encode() + name.split(".")[1].ljust(3).encode()
    for e in range(root, root + struct.unpack_from("<H", img, 17)[0] * 32, 32):
        if bytes(img[e:e + 11]) == want:
            struct.pack_into("<HH", img, e + 22, dos_time(*DATE[3:]), dos_date(*DATE[:3]))
            return
    sys.exit(f"make_release: {name} not in the root directory")


def add_dir(img, name, files):
    """a directory NAME in the root of IMG with FILES in it (contents by name), all with the release's date"""
    when = struct.pack("<HH", dos_time(*DATE[3:]), dos_date(*DATE[:3]))

    def entry(n, attr, cluster, size):
        base, _, ext = n.partition(".") if n.strip(".") else (n, "", "")
        return (base.ljust(8) + ext.ljust(3)).encode("ascii") + bytes([attr]) + bytes(10) + when + struct.pack("<HI", cluster, size)

    bps, spc = struct.unpack_from("<H", img, 11)[0], img[13]
    root = (struct.unpack_from("<H", img, 14)[0] + img[16] * struct.unpack_from("<H", img, 22)[0]) * bps
    end = root + struct.unpack_from("<H", img, 17)[0] * 32
    size = -(-(len(files) + 2) * 32 // (bps * spc)) * bps * spc          # whole clusters

    def put(n, ext, data):
        """data as a root file (fat12_add finds the clusters); its entry's offset and first cluster"""
        fat12_add(img, n, ext, data)
        want = (n.ljust(8) + ext.ljust(3)).encode("ascii")
        at = next(e for e in range(root, end, 32) if bytes(img[e:e + 11]) == want)
        return at, struct.unpack_from("<H", img, at + 26)[0]

    top, first = put(name, "", bytes(size))
    img[top:top + 32] = entry(name, 0x10, first, 0)
    rows = [entry(".", 0x10, first, 0), entry("..", 0x10, 0, 0)]
    for n, data in files.items():
        at, c = put("ZBTMP", "$$$", data)
        img[at:at + 32] = bytes(32)                                      # its entry belongs in the directory
        rows.append(entry(n, 0x20, c, len(data)))
    where = end + (first - 2) * bps * spc                                # its clusters follow each other: the disk was empty behind them
    img[where:where + len(rows) * 32] = b"".join(rows)


def single_sided(base):
    """a blank 360 KB disk: BASE's boot sector, its boot record set to one side (720 sectors, media F8h, 2-sector
    FATs, 1 head), FATs starting F8 FF FF, an empty root"""
    img = bytearray(368640)
    img[0:512] = base[0:512]
    struct.pack_into("<H", img, 19, 720)      # total sectors
    img[21] = 0xF8                            # media byte: 80 tracks, one side, 9 sectors
    struct.pack_into("<H", img, 22, 2)        # sectors per FAT
    struct.pack_into("<H", img, 26, 1)        # heads
    for fat in (1, 3):                        # the two FAT copies, after the one reserved sector
        img[fat * 512:fat * 512 + 3] = b"\xF8\xFF\xFF"
    return img


def ours(names, target):
    """our files, as built"""
    files = {}
    for n in names:
        p = os.path.join(ROOT, "build", n)
        if not os.path.exists(p):
            sys.exit(f"make_release: {p} missing: run make {target} first")
        files[n] = open(p, "rb").read()
    return files


def pack(name, disks, files, readme):
    """the disk images and the zip with everything, in build/release"""
    members = [(f"{name}-{size}.dsk", data) for size, data in disks.items()] + list(files.items()) + [
        ("README.TXT", readme.replace("\n", "\r\n").encode("ascii")),
        ("LICENSE.TXT", open(os.path.join(ROOT, "LICENSE"), "rb").read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))]
    out = os.path.join(ROOT, "build", "release")
    os.makedirs(out, exist_ok=True)
    for size, data in disks.items():
        open(os.path.join(out, f"{name}-{size}.dsk"), "wb").write(data)
    zpath = os.path.join(out, f"{name}.zip")
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for n, data in members:
            info = zipfile.ZipInfo(f"{name}/{n}", date_time=DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, data)
    for n, data in members:
        print(f"  {n:40s} {len(data):7d}  sha256 {hashlib.sha256(data).hexdigest()[:16]}")
    print(f"{zpath}: {os.path.getsize(zpath)} bytes, sha256 {hashlib.sha256(open(zpath, 'rb').read()).hexdigest()}")


def main():
    base = bytearray(gzip.open(os.path.join(ROOT, "tests", "base", "cb_formatted.dsk.gz")).read())
    if len(base) != 737280:
        sys.exit("make_release: the base disk is not 720 KB")
    files, disks = ours(FILES, "dos"), {}
    for size, img in (("720k", bytearray(base)), ("360k", single_sided(base))):
        for n in FILES:                  # MSXDOS.SYS first: the disk ROM looks for it in the root
            fat12_add(img, *n.split("."), files[n])
            stamp(img, n)
        disks[size] = bytes(img)
    pack(NAME, disks, files, README)

    files, img = ours(FILES2, "dos2"), bytearray(base)
    boot = ours(["boot2.bin"], "dos2")["boot2.bin"]
    img[0x1E:0x200] = boot.ljust(0x1E2, b"\0")
    if len(img) != len(base):
        sys.exit("make_release: boot2.bin does not fit in the boot sector")
    for n in FILES2:
        fat12_add(img, *n.split("."), files[n])
        stamp(img, n)
    helps = help_files.load()
    add_dir(img, "HELP", helps)
    pack(NAME2, {"720k": bytes(img)}, {**files, **{f"HELP/{n}": d for n, d in helps.items()}}, README2)


if __name__ == "__main__":
    main()
