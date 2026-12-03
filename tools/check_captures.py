#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""check_captures -- every read of a running machine's memory goes through probes/lib/capture.tcl (D-P0MASK).

Under MSX-DOS the reference's code lives in RAM, so a raw `debug read memory` / `debug read_block` in a probe can
copy Microsoft's bytes into our files. capture.tcl masks them; this check fails any other road.

It scans probes/**/*.py and probes/**/*.tcl for openMSX memory reads (`debug read ...`, `read_block`) outside the
library. A file that predates the library is pinned in tools/capture-allow.txt with its count of raw reads and a
reason. The pins may shrink, never grow: a new raw read is RED, a pin whose count no longer matches is STALE.

    python3 -u tools/check_captures.py
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ALLOW = os.path.join(ROOT, "tools", "capture-allow.txt")
LIBRARY = {"probes/lib/capture.tcl", "probes/lib/dos_capture.py"}
RAW = re.compile(r"\bdebug\s+read(?:_block)?\b|\bread_block\b")


def sources():
    for d, _, fs in os.walk(os.path.join(ROOT, "probes")):
        for f in sorted(fs):
            if f.endswith((".py", ".tcl")):
                rel = os.path.relpath(os.path.join(d, f), ROOT)
                if rel not in LIBRARY:
                    yield rel


def main():
    pins = {}
    if os.path.exists(ALLOW):
        for line in open(ALLOW):
            line = line.split("#", 1)[0].strip()
            if line:
                path, n = line.rsplit(None, 1)
                pins[path] = int(n)
    bad = []
    seen = set()
    for rel in sources():
        n = sum(len(RAW.findall(l)) for l in open(os.path.join(ROOT, rel), errors="replace"))
        if rel in pins:
            seen.add(rel)
            if n != pins[rel]:
                bad.append(f"  STALE {rel}: pinned {pins[rel]} raw read(s), found {n} -- "
                           "lower the pin (or remove it) when a read moves to capture.tcl; never raise it")
        elif n:
            bad.append(f"  RED   {rel}: {n} raw memory read(s) -- read through probes/lib/capture.tcl "
                       "(dos_capture.tcl_prelude, cap::read / cap::screen)")
    for rel in sorted(set(pins) - seen):
        bad.append(f"  STALE {rel}: pinned but not found")
    print(f"check_captures — {len(list(sources()))} probe source(s), {len(pins)} pinned")
    for b in bad:
        print(b)
    print("ALL PASS — every memory read goes through capture.tcl, or is pinned" if not bad else f"\n{len(bad)} problem(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
