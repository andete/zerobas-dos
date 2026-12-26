#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2low_probe -- D-DOS2PROG: where MSX-DOS 2 goes when a resident program has taken high memory.

LOW.COM (dos2low.asm, ours) lowers $F349, the bottom of the kernel's memory, and HIMEM to an address; then BASIC, CALL SYSTEM, which
loads MSXDOS2.SYS again, and LOW without a parameter prints ($0006), ($0001), SP, $F349 and HIMEM as a program finds them. Only addresses below the kernel's own memory ($E7B5 and up) mean anything.

    DOS2DISK=... DOS2SYS=... [DOS2SUBJECT=build] python3 -u probes/dos/dos2low_probe.py [--on ST] [ADDRESS ...]
"""
import os
import re
import sys

import dos2_lib as L
import session2_probe as S2

PAGES = "E700 E6FF E600 E400 E200 E000 DE00 DC00 D800 D000 CC00 C800 C400 C000".split()


def main():
    a = sys.argv[1:]
    k = a.pop(a.index("--on") + 1) if "--on" in a else "ST"
    pages = [x for x in a if x != "--on"] or PAGES
    low = L.assemble("dos2low.asm")[0]
    os.environ["ZB_WAITMAX"] = "80"

    def one(p):
        return S2.session({"name": f"low{p}", "files": [], "filesb": [], "tools": [], "damage": [], "other": [], "on": None,
                           "raw": [("LOW", "COM", low)], "steps": ["T:MODE 80", "T:LOW", f"T:LOW {p}", "Q:BASIC", "Q:CALL SYSTEM", "P:",
                                                                   "T:LOW", "T:DIR"]}, k)[0]

    with L.ThreadPoolExecutor(6) as ex:
        res = list(ex.map(one, pages))
    who = "ours" if os.environ.get("DOS2SUBJECT") else "the original"
    for p, r in zip(pages, res):
        rows = [m.group(0) for s in r["stream"] for m in re.finditer(r"\(6\)=.*?HIMEM=....", s)]
        if p == pages[0]:
            print(f"{k}, {who}, as it starts:   {rows[0] if rows else '-'}")
        end = "a prompt, DIR works" if len(r["steps"]) > 7 and "free" in r["stream"][7] else "no working prompt"
        said = "" if len(rows) > 1 else " -- " + " / ".join(x.strip() for x in r["steps"][min(5, len(r["steps"]) - 1)]["screen"] if x.strip())[-160:]
        print(f"{k}, {who}, memory from {p} taken: {rows[1] if len(rows) > 1 else 'nothing said'}; {end}{said}")


if __name__ == "__main__":
    main()
