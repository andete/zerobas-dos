#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""reltab.py A B OUT -- the relocation table of COMMAND2.COM's resident part; make_sys2.py uses table() for MSXDOS2.SYS.

A is assembled for $D600, B for $D500: the bytes that differ are the high bytes of its own addresses, one lower in B.
OUT: the distance to each of them from the one before (the first from the start), 1-255, and a 0."""
import sys


def table(a, b):
    if len(a) != len(b):
        sys.exit("reltab: the two are not equally long")
    out, last = [], 0
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            if x - y != 1:
                sys.exit("reltab: byte $%03X is $%02X and $%02X, not a page apart" % (i, x, y))
            if not 0 < i - last < 256:
                sys.exit("reltab: byte $%03X is too far from $%03X" % (i, last))
            out.append(i - last)
            last = i
    return bytes(out + [0])


if __name__ == "__main__":
    a, b = (open(p, "rb").read() for p in sys.argv[1:3])
    if len(a) != 1024:
        sys.exit("reltab: the resident part is %d bytes, not 1024: its code is past the 512 it has" % len(a))
    t = table(a, b)
    open(sys.argv[3], "wb").write(t)
    print("resident part: %d bytes, %d of them relocated" % (len(a), len(t) - 1))
