#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2del_probe -- D-DOS2TOOLS: what the MSX-DOS 2 kernel leaves on the disk when it deletes a file or a directory, which is
what UNDEL has to work from. Our own files, on a disk of our test: their directory entries, the FAT's cells for their
clusters and the byte $26 of the
boot sector, before and after, and whether the volume id ($27-$2A, a number of the disk itself: not shown) is still the same.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2del_probe.py [C20 ST GT]
"""
import sys

import disk_damage as DD
import dos2_lib as L

CASES = {"nothing": [], "DEL ONE.TXT": ["DEL ONE.TXT"], "DEL BIG.BIN": ["DEL BIG.BIN"], "DEL SPLIT.BIN": ["DEL SPLIT.BIN"],
         "RD SUB": ["RD SUB"], "DEL EMPTY.TXT": ["DEL EMPTY.TXT"], "DEL ONE.TXT, then a new file": ["DEL ONE.TXT", "COPY BIG.BIN X"],
         "DEL ONE.TXT, then REN": ["DEL ONE.TXT", "REN BIG.BIN C.BIN"], "DEL ONE.TXT, then MD": ["DEL ONE.TXT", "MD NEW"],
         "a file made shorter": ["COPY ONE.TXT BIG.BIN"]}


def image():
    b = bytearray(L.make_disk(original=("MSXDOS2.SYS", "COMMAND2.COM")))
    DD.apply(b, ['file ONE.TXT="one\\r\\n"', "big BIG.BIN 3", "big SPLIT.BIN 2", "big AFTER.BIN 1", "dir SUB", 'file EMPTY.TXT=""',
                 "fat SPLIT.BIN+1 free+3", "fat free+3 end"])
    return b


def show(before, after):
    a, b = DD.Disk(bytearray(before)), DD.Disk(bytearray(after))
    out = []
    if before[0x26] != after[0x26]:
        out.append(f"boot sector $26: {before[0x26]:02x} -> {after[0x26]:02x}")
    if before[0x20:0x26] + before[0x27:0x2B] != after[0x20:0x26] + after[0x27:0x2B]:
        out.append("the volume id changed")
    for o in a.slots(""):
        if a.b[o:o + 32] != b.b[o:o + 32]:
            out.append(f"entry: {a.b[o:o + 32].hex(' ')}\n    ->     {b.b[o:o + 32].hex(' ')}")
    for copy in range(a.p["fats"]):
        diff = [f"{c}: {a.get(c, copy):03X} -> {b.get(c, copy):03X}" for c in range(a.max + 1) if a.get(c, copy) != b.get(c, copy)]
        if diff:
            out.append(f"FAT {copy + 1}: " + ", ".join(diff))
    return out or ["no change"]


def main():
    img = bytes(image())
    jobs = [(k, n) for k in sys.argv[1:] or L.REFERENCES for n in CASES]

    def one(j):
        k, n = j
        tcl = "".join(f'after time {14 + 6 * i} {{ type "{c}\\r" }}\n' for i, c in enumerate(CASES[n]))
        L.run(k, img, tcl + f"after time {22 + 6 * len(CASES[n])} exit\n", f"dos2del{list(CASES).index(n)}", wall=60)
        return open(L.probe_tmp.tmp(f"dos2del{list(CASES).index(n)}_{k}.dsk"), "rb").read()

    with L.ThreadPoolExecutor(7) as ex:
        res = dict(zip(jobs, ex.map(one, jobs)))
    for (k, n), after in res.items():
        print(f"== {k}: {n}")
        print("\n".join("  " + l for l in show(img, after)))


if __name__ == "__main__":
    main()
