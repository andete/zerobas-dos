#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""reloc -- the relocation table of MSXDOS.SYS or COMMAND.COM (D-M4RELOC, docs/build-design.md section 2, Relocation).

Microsoft's MSX-DOS 1.03 moves down by whole pages when the disk ROM's RAM starts below $DC80, and COMMAND.COM moves
with it (measured with 1.08: m4_claim_20261216.out, m4_cmdplace_20261216.out). Ours do the same: every address of ours is written
as its value for MSX-DOS at $D606 less SHIFT (src/inc/msxdos.inc, command.inc). This tool assembles the file again
with SHIFT = $100 and $200 (copies of src/ under build/r1_msxdos, build/r2_msxdos, ..., the same pasmo steps as the Makefile; their
symbol files are the moved build's, for tracing a moved run: session_probe --trace build/r1_msxdos/build/resident.sym), checks
that every byte that differs is one lower per page -- the high byte of an address of ours, nothing else -- and
writes their offsets as the table the file's start patches by k pages (src/inc/reloc.inc). Then it assembles the
unmoved file once more with the table in it.

    python3 tools/reloc.py msxdos|command

Table (build/msxdos.rel, build/command.rel; included at the file's end, so nothing before it moves): a word, the
number of entries; then one byte each: 1-255, advance that many bytes and patch the byte there; 0, advance 255 and
patch nothing. The walk starts at $00FF.
"""
import os
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PASMO = os.environ.get("PASMO", "pasmo")

STEPS = {
    # (directory under src, source, output under build, symbol file under build)
    "msxdos": [("msxdos", "restext.asm", "restext.bin", "restext.sym"),
               ("msxdos", "resident.asm", "resident.bin", "resident.sym"),
               ("msxdos", "msxdos.asm", "MSXDOS.SYS", "msxdos.sym")],
    "command": [("command", "shell.asm", "shell.bin", "shell.sym"),
                ("command", "command.asm", "COMMAND.COM", "command.sym")],
}


def assemble(root, which, shift):
    """The Makefile's pasmo steps in root (a tree with src/ and build/), SHIFT = shift. Returns the file's bytes."""
    build = os.path.join(root, "build")
    for d, src, out, sym in STEPS[which]:
        cmd = [PASMO] + (["--equ", "RSHIFT=%d" % shift] if shift else []) + [
            src, os.path.join(build, out), os.path.join(build, sym)]
        r = subprocess.run(cmd, cwd=os.path.join(root, "src", d), capture_output=True, text=True)
        if r.returncode:
            sys.exit("reloc: %s at shift %04X: %s%s" % (src, shift, r.stdout, r.stderr))
        if out == "restext.bin":
            with open(os.path.join(build, sym)) as f, open(os.path.join(build, "restext.lbl"), "w") as g:
                g.writelines(l for l in f if l.startswith(("rt_", "t_")))
    return open(os.path.join(build, STEPS[which][-1][2]), "rb").read()


def shifted(which, n):
    root = os.path.join(REPO, "build", "r%d_%s" % (n, which))
    shutil.rmtree(root, ignore_errors=True)
    shutil.copytree(os.path.join(REPO, "src"), os.path.join(root, "src"))
    os.makedirs(os.path.join(root, "build"))
    shutil.copy(os.path.join(REPO, "build", which + ".rel"), os.path.join(root, "build", which + ".rel"))
    return assemble(root, which, 0x100 * n)


def main():
    which = sys.argv[1] if len(sys.argv) == 2 else ""
    if which not in STEPS:
        sys.exit(__doc__)
    rel = os.path.join(REPO, "build", which + ".rel")
    with open(rel, "wb") as f:
        f.write(b"\0\0")                            # no entries: the layout every build below shares
    b0 = assemble(REPO, which, 0)
    b1, b2 = shifted(which, 1), shifted(which, 2)
    if not len(b0) == len(b1) == len(b2):
        sys.exit("reloc: %s is %d / %d / %d bytes at shift 0 / 1 / 2 pages" % (which, len(b0), len(b1), len(b2)))
    offs = []
    for i, (x, y, z) in enumerate(zip(b0, b1, b2)):
        if x == y == z:
            continue
        if (x - y) & 0xFF != 1 or (x - z) & 0xFF != 2:
            sys.exit("reloc: %s byte $%04X is %02X / %02X / %02X at shift 0 / 1 / 2 pages: not an address of ours"
                     % (which, 0x100 + i, x, y, z))
        offs.append(i)
    table, prev = [], -1
    for o in offs:
        d = o - prev
        while d > 255:
            table.append(0)
            d -= 255
        table.append(d)
        prev = o
    with open(rel, "wb") as f:
        f.write(bytes([len(table) & 0xFF, len(table) >> 8] + table))
    final = assemble(REPO, which, 0)
    if final[:len(b0) - 2] != b0[:-2]:
        sys.exit("reloc: %s moved when its table went in" % which)
    print("reloc: %s, %d bytes patched per page moved (%d table bytes)" % (which, len(offs), len(table) + 2))


if __name__ == "__main__":
    main()
