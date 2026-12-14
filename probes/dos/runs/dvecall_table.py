#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dvecall_20261214.out -> one line per machine and call: the code, the drive, the answer, what the handler printed
(prompt line folded) and the C / A it returned. Reads the screen text session_probe logs ("   |  " lines)."""
import re, sys
f = sys.argv[1] if len(sys.argv) > 1 else "scratchpad/dvecall_20261214.out"
mach = None; screens = {}
for l in open(f):
    m = re.match(r"===== (\S+)", l)
    if m: mach = m.group(1); screens[mach] = []; continue
    if l.startswith("-- step"): screens.setdefault(mach, []).append([]); continue
    if mach and l.startswith("   |") and screens[mach]: screens[mach][-1].append(l[6:].rstrip())
for mach, ss in screens.items():
    text = max(ss, key=len) if ss else []
    # stitch every screen into one transcript: keep the longest run of new lines per step
    seen = []; out = []
    for s in ss:
        for i in range(len(s), 0, -1):
            pass
    blob = "\n".join("\n".join(s) for s in ss)
    calls = {}
    for s in ss:
        j = "\n".join(s)
        for m in re.finditer(r"V ([0-9A-F]{2}) (\d):(.*?)(?: ?C=([0-9A-F]{2}) A=([0-9A-F]{2})|$)", j, re.S):
            key = (m.group(1), m.group(2))
            body = " ".join(x.strip() for x in m.group(3).split("\n") if x.strip())
            if m.group(4) or key not in calls or len(body) > len(calls[key][0]):
                if key in calls and calls[key][1] and not m.group(4): continue
                calls[key] = (body, m.group(4) and f"C={m.group(4)} A={m.group(5)}")
    print(f"== {mach}")
    for k in sorted(calls, key=lambda k: (k[1], int(k[0], 16))):
        print(f"  {k[0]} {k[1]}: {calls[k][0]}  -> {calls[k][1] or 'no return seen'}")
