#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""find_command -- which COMMAND.COM / MSXDOS.SYS versions the disk images in a folder carry, by hash only.

For the COMMAND.COM 1.11 question (Joost, 2026-12-19; the MSX Wiki's MSX-DOS 1 page gives two 1.11 builds by
SHA1: Tim Paterson's, the fixed one, and Hal-F's, with the concatenation bug). Each image's two system files are
hashed whole (SHA1, as the wiki gives them; no byte is read as code or shown). Printed: per distinct file, its SHA1,
its size, the wiki's name for it where it matches, and how many images carry it; with --where, the images' paths
too (for the user's eyes only: corpus image names never go into the repository or its evidence).

    python3 probes/dos/find_command.py DIR [DIR ...] [--where] [--dos2]      --dos2: MSX-DOS 2's files instead
"""
import collections
import glob
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
import dos_capture as DC  # noqa: E402

KNOWN = {
    "af5f2ef3eac4062638f5d8069515e6bcee788e7d": "COMMAND 1.11, Tim Paterson (the fixed one)",
    "22f57addaa1ff707318a214a03541588574cd855": "COMMAND 1.11, Hal-F (the concatenation bug)",
}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    where = "--where" in sys.argv
    names = ("COMMAND2.COM", "MSXDOS2.SYS", "NEXTOR.SYS") if "--dos2" in sys.argv else ("COMMAND.COM", "MSXDOS.SYS")
    seen = collections.defaultdict(list)          # (file, sha1, size) -> image paths
    for root in args:
        for p in sorted(glob.glob(os.path.join(os.path.expanduser(root), "**", "*"), recursive=True)):
            if not (os.path.isfile(p) and p.lower().endswith((".dsk", ".di2"))):
                continue
            try:
                img = open(p, "rb").read()
                ents = {e["name"]: e for e in DC.disk_contents(img)["entries"]}   # hashes only: no DOS file's bytes
            except Exception:
                continue
            for n in names:
                if n in ents:
                    seen[(n, ents[n]["sha1"], ents[n]["size"])].append(p)
    for (n, h, size), paths in sorted(seen.items(), key=lambda kv: (kv[0][0], -len(kv[1]))):
        print(f"{n:12} {h} {size:6} bytes  {len(paths):3} image(s)  {KNOWN.get(h, '')}")
        if where:
            for p in paths:
                print("      " + p)


if __name__ == "__main__":
    main()
