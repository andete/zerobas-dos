#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""make_release -- the release zip: our MSXDOS.SYS and COMMAND.COM, bootable 720 KB and 360 KB disks with them, a read-me.

    python3 tools/make_release.py            # (make release) writes build/release/zerobas-dos-msxdos1-<VERSION>.zip

The disk holds nothing of Microsoft's: it starts from the blank disk zerobas's FORMAT wrote on C-BIOS 0.34's (0.35's: the same bytes) disk
machine (tests/base/cb_formatted.dsk.gz: zerobas's boot sector, empty FATs and root, BSD-2-Clause like this
project), and our two files are added to it. The 360 KB single-sided disk (Joost 2026-12-19: for single-sided MSX1
drives) is the same boot sector with its boot record set to one side -- 720 sectors, media byte F8h, 2-sector FATs --
and empty FATs and root of its own. The zip is reproducible: fixed member times, fixed directory stamps.
"""
import gzip
import hashlib
import os
import struct
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "probes", "dos"))
from disk_probe_bdos import fat12_add  # noqa: E402

VERSION = "1.0.1"
DATE = (2026, 12, 20, 12, 0, 0)          # the release's date: the zip members' and the disk entries' stamp
NAME = f"zerobas-dos-msxdos1-{VERSION}"
FILES = ("MSXDOS.SYS", "COMMAND.COM")

README = f"""zerobas-dos {VERSION} -- an open-source MSX-DOS 1
=================================================

THIS IS MSX-DOS 1, NOT MSX-DOS 2 (and not Nextor).

zerobas-dos is a clean-room, open-source replacement for Microsoft's MSXDOS.SYS 1.03 and COMMAND.COM 1.11, the
MSX-DOS 1 found on most MSX1 and MSX2 disk systems. It runs MSX-DOS 1 programs (.COM files) and batch files, and
has the same built-in commands (DIR, TYPE, COPY, DEL, REN, DATE, TIME, MODE, VERIFY, PAUSE, REM, BASIC, FORMAT).
It does not have MSX-DOS 2's subdirectories, memory mapper support or environment items.

It boots, the command line works, and programs start and return. It has been tested in the openMSX emulator: on
four machines (National CF-3300, Philips VG-8020 with the HBD-F1 drive, Philips NMS 8250 and NMS 8255), where it
answers as Microsoft's files do in every recorded test session, and on C-BIOS 0.35. It has NOT yet run on a real
MSX. Known differences from Microsoft's are listed in the project's README.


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

- Not yet run on real hardware.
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


def main():
    files = {}
    for n in FILES:
        p = os.path.join(ROOT, "build", n)
        if not os.path.exists(p):
            sys.exit(f"make_release: {p} missing: run make dos first")
        files[n] = open(p, "rb").read()
    base = bytearray(gzip.open(os.path.join(ROOT, "tests", "base", "cb_formatted.dsk.gz")).read())
    if len(base) != 737280:
        sys.exit("make_release: the base disk is not 720 KB")
    disks = {}
    for size, img in (("720k", bytearray(base)), ("360k", single_sided(base))):
        for n in FILES:                  # MSXDOS.SYS first: the disk ROM looks for it in the root
            fat12_add(img, *n.split("."), files[n])
            stamp(img, n)
        disks[size] = bytes(img)
    members = [(f"{NAME}-720k.dsk", disks["720k"]), (f"{NAME}-360k.dsk", disks["360k"]),
               ("MSXDOS.SYS", files["MSXDOS.SYS"]),
               ("COMMAND.COM", files["COMMAND.COM"]),
               ("README.TXT", README.replace("\n", "\r\n").encode("ascii")),
               ("LICENSE.TXT", open(os.path.join(ROOT, "LICENSE"), "rb").read().replace(b"\r\n", b"\n")
                .replace(b"\n", b"\r\n"))]
    out = os.path.join(ROOT, "build", "release")
    os.makedirs(out, exist_ok=True)
    for size, data in disks.items():
        open(os.path.join(out, f"{NAME}-{size}.dsk"), "wb").write(data)
    zpath = os.path.join(out, f"{NAME}.zip")
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for n, data in members:
            info = zipfile.ZipInfo(f"{NAME}/{n}", date_time=DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, data)
    for n, data in members:
        print(f"  {n:40s} {len(data):7d}  sha256 {hashlib.sha256(data).hexdigest()[:16]}")
    print(f"{zpath}: {os.path.getsize(zpath)} bytes, sha256 {hashlib.sha256(open(zpath, 'rb').read()).hexdigest()}")


if __name__ == "__main__":
    main()
