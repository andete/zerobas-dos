#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2f37d_probe -- D-DOS2PROG: a program that calls $F37D instead of $0005 (dos2f37d.asm, ours), at the prompt, from BASIC's
return and after it: AF BC DE HL IX IY HL' of 6Fh, 19h, 1Ch and 59h by $0005 first and then by $F37D.

    DOS2DISK=... DOS2SYS=... [DOS2SUBJECT=build] python3 -u probes/dos/dos2f37d_probe.py [--flag] [ST GT C20]
--flag: LOAD_FLAG, $0037, at a program's start and after its calls (dos2flag.asm)"""
import os
import re
import sys

import dos2_lib as L
import session2_probe as S2

STEPS = ["T:MODE 80", "T:F37D", "Q:BASIC", "W:4", "Q:FILES", "W:3", "Q:CALL SYSTEM", "P:", "T:F37D", "T:DIR"]


def flag(ks):
    """LOAD_FLAG at a program's start and after its calls: typed at the prompt, and started by another program (evenram.asm)"""
    raw = [("FLAG", "COM", L.assemble("dos2flag.asm")[0]), ("EVENRAM", "COM", L.assemble("evenram.asm", "--equ", "FILL=201")[0])]
    for k in ks:
        r = S2.session({"name": "flag", "files": [], "filesb": [], "tools": [], "damage": [], "other": [], "on": None, "raw": raw,
                        "steps": ["T:MODE 80", "T:FLAG", "T:EVENRAM FLAG.COM", "T:FLAG", "T:H:", "T:A:", "T:FLAG"]}, k)[0]
        for st, t in zip(r["steps"], r["stream"]):
            if "FLAG" in st["step"]:
                print(f"{k} {st['step'][2:]:17}: " + " ".join(re.findall(r"[0-9A-F]{2}=[0-9A-F]{2}", t)))


def main():
    if sys.argv[1:2] == ["--flag"]:
        return flag(sys.argv[2:] or ["ST", "C20"])
    data = L.assemble("dos2f37d.asm")[0]
    ks = sys.argv[1:] or ["ST", "GT", "C20"]
    os.environ["ZB_WAITMAX"] = "80"

    def one(k):
        return S2.session({"name": "f37d", "files": [], "filesb": [], "tools": [], "damage": [], "other": [], "on": None,
                           "raw": [("F37D", "COM", data)], "steps": STEPS}, k)[0]
    with L.ThreadPoolExecutor(3) as ex:
        for k, r in zip(ks, ex.map(one, ks)):
            for n, when in ((1, "at the prompt"), (8, "after BASIC and CALL SYSTEM")):
                s = r["stream"][n].replace("{0D}", "").split("{0A}") if len(r["stream"]) > n else ["-"]
                print(f"== {k}, {when}")
                print("\n".join("   " + x for x in s[1:12]))
            print("   FILES in BASIC: " + ("lists the disk" if any("F37D" in x for x in r["steps"][5]["screen"]) else "NO LIST")
                  + "; DIR at the end: " + ("works" if "free" in r["stream"][-2] + r["stream"][-1] else "NO"))


if __name__ == "__main__":
    main()
