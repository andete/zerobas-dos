#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""make_sys2.py PASMO -- build/MSXDOS2.SYS from src/msxdos2: the start, the resident part, the relocation table.

Both parts are assembled with the resident part at $DB00 and again a page lower; the bytes that differ are the ones the
start has to move by when the resident part goes to another page (reltab.py). The labels go to build/resident2.sym and
build/msxdos2.sym."""
import os
import subprocess
import sys

import reltab

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC, BUILD = os.path.join(ROOT, "src", "msxdos2"), os.path.join(ROOT, "build")
GAP = 0x0A07    # as BELOW in msxdos2.inc: from the BIOS table to the kernel's memory, at least


def assemble(pasmo, name, text):
    """The bytes and the labels of a source text that includes ours."""
    base = os.path.join(BUILD, name)
    with open(base + ".asm", "w") as f:
        f.write(text)
    p = subprocess.run([pasmo, "-I", ".", "-I", "../inc", "-I", "../../build", base + ".asm", base + ".bin", base + ".sym"],
                       cwd=SRC, capture_output=True, text=True)
    if p.returncode:
        sys.exit(p.stdout + p.stderr)
    sym = {}
    for line in open(base + ".sym"):
        w = line.split()
        if len(w) > 2 and w[1] == "EQU":
            sym[w[0]] = int(w[2].rstrip("H"), 16)
    return open(base + ".bin", "rb").read(), sym


def main():
    pasmo, made = sys.argv[1], []
    os.makedirs(BUILD, exist_ok=True)
    for name, page in (("", 0xDB), ("_low", 0xDA)):
        res, s = assemble(pasmo, "resident2" + name, "RBASE equ 0%02X00h\n include \"resident.asm\"\n" % page)
        start, _ = assemble(pasmo, "msxdos2" + name, " include \"resident2%s.sym\"\n include \"msxdos2.asm\"\n" % name)
        made.append(start + res[:s["r_fend"] - s["RBASE"]])    # the variables behind it: the start clears them
        if not name:
            sym = s
    if sym["r_vend"] - sym["BIOS"] > GAP:
        sys.exit("MSXDOS2.SYS: the variables end %d bytes too high" % (sym["r_vend"] - sym["BIOS"] - GAP))
    table = reltab.table(*made)
    out = made[0] + table
    with open(os.path.join(BUILD, "MSXDOS2.SYS"), "wb") as f:
        f.write(out)
    print("MSXDOS2.SYS: %d bytes; resident %04X-%04X, variables and stacks to %04X; %d bytes relocated" % (
        len(out), sym["RBASE"], sym["r_fend"], sym["r_vend"], len(table) - 1))


if __name__ == "__main__":
    main()
