#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# What Microsoft's disk-error handler crosses into while it prints its question and reads the key (resident.asm,
# ask / pstr): Microsoft's two files on the CF-3300, the disk out, DIR, R, the disk in, I -- with ZB_CALSLT=1 (calls
# into the page-0 CALSLT: IX the target, IY the slot; ruling 2026-12-03) and the calls into $0005 / $F37D. Printed
# per character: the BIOS entries called before each CHPUT, and any $0005 call in between. Addresses only. Then
# session_errors' steps 11-12 (keys typed while the question is printed): a CHSNS that finds a key is followed by a
# CHGET, and no CHSNS comes before the next characters -- the ROM's console holds that key. (0038, the interrupt
# through CALSLT, left out.)
# Output as committed: scratchpad/m3_handler_20261216.out
set -u
cd "$(dirname "$0")/../../.."
ZB_CALSLT=1 python3 -u probes/dos/session_probe.py ${@:-CF} --steps D:eject Q:DIR K:R W:1 D:main K:I P: \
    > /tmp/zerobas-dos/m3_handler.log 2>&1
ZB_CALSLT=1 python3 -u probes/dos/session_probe.py ${@:-CF} --script probes/dos/runs/session_errors.txt \
    > /tmp/zerobas-dos/m3_handler_se.log 2>&1
for f in m3_handler m3_handler_se; do
echo "######## $f"
python3 - /tmp/zerobas-dos/$f.log $f <<'PY'
import re, sys
se = sys.argv[2].endswith("_se")
want = {11, 12} if se else {1, 2, 3, 4, 5}        # a step's events come before its "-- step" line
ev, prev = [], []
for l in open(sys.argv[1]):
    m = re.match(r"-- step (\d+):", l)
    if m:
        k = int(m.group(1))
        if k in want:
            print(l.split("(")[0].rstrip())
            print("\n".join(ev[:40]) + (f"\n   ... {len(ev) - 40} more" if len(ev) > 40 else ""))
        ev, prev = [], []
        continue
    m = re.search(r"CALSLT IX=(....)", l)
    if m:
        prev.append(m.group(1)); continue
    m = re.search(r"CHPUT A=(..)", l)
    if m:
        ev.append(f"   CHPUT {m.group(1)} after {' '.join(p for p in prev if p != '0038') or '-'}"); prev = []; continue
    m = re.search(r"(0005|F37D) C=(..)", l)
    if m:
        ev.append(f"   {m.group(1)} C={m.group(2)}")
PY
done
