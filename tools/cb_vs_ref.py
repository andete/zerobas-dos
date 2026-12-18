#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""Microsoft's own answers on C-BIOS's disk machine (tests/recorded_cb/, zerobas's disk ROM) judged against the
same files' answers on a reference machine (tests/recorded/): both sides run Microsoft's MSXDOS.SYS and
COMMAND.COM, so what differs is the machine -- the ROMs, or a presentation the machines differ in. Each script is
judged against every reference machine it was recorded on and the closest one is shown (fewest differences). The
two base disks differ (the reference disk; a blank one zerobas's FORMAT wrote, cb_base.sh), so what depends on the
whole disk is left out: listing rows, free bytes, file counts, the reference disk's own files; the dates are each
machine's clock. The screens' message items are judged per group of steps, as compare_recorded.py does.

Until 2026-12-18 a C-BIOS answer was only ever compared with ours on C-BIOS, so a fault of zerobas's ROM that both
pairs share went unseen (CONIN / 08h returning Ctrl-C as a key, hidden files found, BUFIN without its template:
scratchpad/cb_vs_ref_20261218.out).

  python3 tools/cb_vs_ref.py [--cb DIR] [script ...]   default: every script recorded on C-BIOS 0.34
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compare_recorded as C  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


OWN_DATES = (1990 - 1980) << 9   # a directory date from 1990 on: a file of the reference disk (MSXBUNSE.ROM, SDR.TXT),
                                 # never one a session made (the sessions' clocks run in 1984-1985, F: files are dated 0)
DISKWIDE = {"DIR_FREE", "DIR_COUNT", "DIR_FILES"}   # what depends on the whole disk: the two disks differ


def judged(items):
    """a group's items less what the two base disks make differ: listing rows, free bytes, file counts, banners"""
    return [x for x in items if not C.listing(x) and x[0] not in DISKWIDE and not str(x[0]).startswith("BANNER")]


def diffs(ref, cb, k, named):
    """per group of steps, the judged items that differ; then the files both disks started with (or made), by size,
    attribute and bytes -- the dates are each machine's clock"""
    out = []
    rs, cs = C.groups(ref["steps"], k), C.groups(cb["steps"], "CF")   # C-BIOS shows year-month-day, as the CF-3300
    if len(rs) != len(cs):
        out.append(("steps", f"{len(cs)} groups against {len(rs)}"))
    for (i, st, a, _, ctl), (_, _, b, _, _) in zip(rs, cs):
        a, b = judged(a), judged(b)
        if a != b:
            kk = next((j for j in range(min(len(a), len(b))) if a[j] != b[j]), min(len(a), len(b)))
            out.append((f"step {i} {st!r}", f"reference {a[kk] if kk < len(a) else '(nothing)'} / C-BIOS "
                        f"{b[kk] if kk < len(b) else '(nothing)'}"))
    base = {e["name"] for e in cb.get("disk0", [])}   # C-BIOS's disk before boot: the script's own files
    for key in ("disk", "diskb"):
        ra = {e["name"]: (e["size"], e["attr"], e["sha256"][:12]) for e in ref.get(key, [])
              if e["name"] not in C.UNDER_TEST and e["date"] < OWN_DATES}
        ca = {e["name"]: (e["size"], e["attr"], e["sha256"][:12]) for e in cb.get(key, []) if e["name"] not in C.UNDER_TEST}
        for n in sorted(set(ra) | set(ca)):
            if n not in ca and n not in base and n.rstrip(".") not in named:
                continue                        # a file of the reference disk alone: the script never names it
            if ra.get(n) != ca.get(n):
                out.append((f"{key} {n}", f"reference {ra.get(n)} / C-BIOS {ca.get(n)}"))
    return out


def main():
    args = sys.argv[1:]
    cbdir = os.path.join(ROOT, "tests", "recorded_cb")
    if "--cb" in args:                              # Microsoft's answers on another C-BIOS machine (m3_zbfix.sh's ms/)
        i = args.index("--cb")
        cbdir = args[i + 1]
        del args[i:i + 2]
    names = args or sorted(f[:-5] for f in os.listdir(cbdir) if f.endswith(".json"))
    for s in names:
        cb = json.load(open(os.path.join(cbdir, s + ".json")))["machines"]["CB"]
        ref = json.load(open(os.path.join(ROOT, "tests", "recorded", s + ".json")))["machines"]
        text = open(os.path.join(ROOT, "probes", "dos", "runs", s + ".txt")).read().upper()
        named = set(re.findall(r"[A-Z0-9_$-]+(?:\.[A-Z0-9_$-]*)?", text))
        k, d = min(((k, diffs(ref[k], cb, k, named)) for k in sorted(ref)), key=lambda kd: len(kd[1]))
        print(f"######## {s}: closest {k}: " + ("AGREE" if not d else f"{len(d)} difference(s)"))
        for where, what in d[:12]:
            print(f"   {where}: {what[:200]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
