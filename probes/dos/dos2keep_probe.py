#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2keep_probe -- which memory may a program overwrite before COMMAND2.COM has to be read from the disk again?

    . DOS2DISK / DOS2SYS; python3 -u probes/dos/dos2keep_probe.py [--on ST] [--step 0400] [--from 0200] [--to D400] [--up | --down] [--also 0200-4200]

COMMAND2.COM is renamed away, then a program of ours turns over every byte of one block and ends. "Insert COMMAND2.COM
disk" on the screen: the shell needed that block. --up: from --from to each block's end; --down: from each block to --to.
--also: that range is overwritten too, every time. One run per block, for the original and, with $DOS2SUBJECT, for ours.
Nothing of the original's memory is kept or shown: only whether it asks. A block that is not needed but breaks something
shows as "?".
"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import session2_probe as S2


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def program(ranges):
    """for each: ld hl,at; ld bc,n; loop: ld a,(hl); cpl; ld (hl),a; inc hl; dec bc; ld a,b; or c; jr nz,loop. Then ld c,0; jp 5"""
    return b"".join(bytes([0x21, at & 255, at >> 8, 1, n & 255, n >> 8, 0x7E, 0x2F, 0x77, 0x23, 0x0B, 0x78, 0xB1, 0x20, 0xF7])
                    for at, n in ranges) + bytes([0x0E, 0, 0xC3, 5, 0])


def asks(kernel, at, n):
    sc = {"name": f"keep{at:04X}{n:04X}{len(ALSO)}_{'o' if os.environ.get('DOS2SUBJECT') else 'r'}", "tools": [], "files": [], "raw": [("TURN", "COM", program([(at, n)] + ALSO))],
          "damage": [], "other": [], "filesb": [], "steps": ["P:", "T:MODE 80", "T:REN COMMAND2.COM X.COM", "Q:TURN", "W:2"]}
    ans, _ = S2.session(sc, kernel)
    last = "\n".join(ans["steps"][4]["screen"]).rstrip() if len(ans["steps"]) > 4 else ""
    return "asks" if "Insert COMMAND2" in last else "-" if last.rstrip(" .").endswith("A>") and "TURN" in last else "?"


ALSO = [(int(a, 16), int(b, 16) - int(a, 16)) for a, b in [arg("--also", "").split("-")]] if "--also" in sys.argv else []


def main():
    k, step = arg("--on", "ST"), int(arg("--step", "0400"), 16)
    at = list(range(int(arg("--from", "0200"), 16), int(arg("--to", "D400"), 16), step))
    lo, hi = at[0], int(arg("--to", "D400"), 16)
    span = (lambda a: (lo, a + step - lo)) if "--up" in sys.argv else (lambda a: (a, hi - a)) if "--down" in sys.argv else (lambda a: (a, step))
    with ThreadPoolExecutor(8) as ex:
        res = list(ex.map(lambda a: asks(k, *span(a)), at))
    how = " up to" if "--up" in sys.argv else " down to" if "--down" in sys.argv else ""
    also = f" (and {arg('--also', '')})" if ALSO else ""
    who = "ours" if os.environ.get("DOS2SUBJECT") else "the original"
    out = []
    for a, r in zip(at, res):                       # runs of blocks with one answer
        if out and out[-1][2] == r:
            out[-1][1] = a + step
        else:
            out.append([a, a + step, r])
    for a, b, r in out:
        print(f"{k} {who}{how}{also}: {a:04X}-{b - 1:04X} {r}")


if __name__ == "__main__":
    main()
