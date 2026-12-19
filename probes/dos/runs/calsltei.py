#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""calsltei -- D-CALSLTEI: the interrupts after page 0's slot routines, ours against Microsoft's (pg0_20261203.out).

Runs pg0 (probes/dos/pg0.asm, through args_probe.py --asm pg0) with our MSXDOS.SYS and COMMAND.COM on the three
reference machines: the files of DIR (default build/, `make dos`) and, with --before DIR2, a build of the commit before
the fix too. Then sets each row's interrupt column (IFF, the record's third byte) beside the reference record's.

    python3 -u probes/dos/runs/calsltei.py [--before DIR2] [CF HB M2]     (DOSDISK as for args_probe)
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ROWS = ["RDSLT", "WRSLT", "CALSLT (ours)", "CALLF", "ENASLT", "CALSLT CHSNS"]


def records(text):
    """machine -> the 6 rows (lists of bytes) of the PG0 record in an args_probe output."""
    out, mach = {}, None
    for line in text.splitlines():
        m = re.match(r"===== (\S+)", line)
        if m:
            mach = m.group(1)
            out[mach] = []
        m = re.match(r"\s+\+([0-9A-F]{2}): ((?:[0-9A-F]{2} ?){8})", line)
        if m and mach and 8 <= int(m.group(1), 16) < 0x38:
            out[mach].append([int(b, 16) for b in m.group(2).split()])
    return out


def run(subject, machines):
    p = subprocess.run([sys.executable, "-u", os.path.join(REPO, "probes", "dos", "args_probe.py"), *machines,
                        "--asm", "pg0", "--subject", subject], capture_output=True, text=True, cwd=REPO)
    return records(p.stdout + p.stderr)


def main():
    args = sys.argv[1:]
    before = None
    if "--before" in args:
        i = args.index("--before")
        before = args[i + 1]
        del args[i:i + 2]
    machines = args or ["CF", "HB", "M2"]
    ref = records(open(os.path.join(REPO, "evidence", "pg0_20261203.out")).read())
    sets = [("Microsoft's", ref)]
    if before:
        sets.append(("ours before", run(before, machines)))
    sets.append(("ours now", run(os.path.join(REPO, "build"), machines)))
    same = all(sets[-1][1].get(m, [[None] * 8] * 6)[r][2] == ref[m][r][2] for m in machines for r in range(6))
    print("Result: the interrupts after each slot routine, ours now %s Microsoft's on %s"
          % ("the same as" if same else "DIFFERENT from", " ".join(machines)))
    for m in machines:
        print("===== %s  (IFF after the call: 1 on, 0 off; A F IFF A8h secondary)" % m)
        for r, name in enumerate(ROWS):
            cells = []
            for label, s in sets:
                row = s.get(m, [])
                cells.append("%s %s" % (label, " ".join("%02X" % b for b in row[r][:5]) if len(row) > r else "-"))
            print("  %-13s %s" % (name, " | ".join(cells)))


if __name__ == "__main__":
    main()
