#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""corpus_trace -- M4's tracer on the divergent corpus programs (spec-plan.md, rulings 2026-12-03: "the tracer only on
divergent ones"): a program that corpus_diff's sweep found differing is run under Microsoft's MSXDOS.SYS / COMMAND.COM
and under ours by commandcom_probe.py (--subject for ours), typed at the prompt with a bare Enter after it, as
corpus_pick does. Each side's lines beyond its own baseline (TINY.COM, so COMMAND.COM's own accesses drop out) are set
against the other's, and only what one side has and the other not is printed: moves of control out of the TPA (OUT:
target, class, the registers of the first), entries into it (IN), BDOS functions, returns, and the ADDRESSES outside
the TPA that the program read or wrote (TRD / TWR) -- never a value, never a PC inside either side, no screen, no name
(zerobas's corpus rules: outcomes and addresses only).

    CORPUS_DIR=... CORPUS_IDS=id,id,... python3 -u probes/dos/corpus_trace.py [CF M2]
    CORPUS_BOTH=1  also the lines both sides have (beyond their baselines): what the two runs shared before they parted
    CORPUS_FULL=1  lines not cut short
    CORPUS_NOBASE=1  no TINY.COM baselines (nothing subtracted; faster): e.g. with ZB_HRD, whether both sides read a cell
"""
import os
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, "tools"))
import probe_tmp  # noqa: E402
import corpus_diff as CD  # noqa: E402
import corpus_pick as CP  # noqa: E402


def beyond(got, base):
    return {k: v - base.get(k, set()) for k, v in got.items() if v - base.get(k, set())}


def main():
    root, ids = os.environ.get("CORPUS_DIR"), os.environ.get("CORPUS_IDS")
    if not (root and os.path.isdir(root) and ids):
        raise SystemExit("set CORPUS_DIR and CORPUS_IDS (never written into the repository)")
    keys = sys.argv[1:] or ["CF"]
    want = ids.split(",")
    found = CD.corpus_programs(root, set(want))
    T = probe_tmp.tmp("corpus_trace")
    shutil.rmtree(T, ignore_errors=True)
    os.makedirs(os.path.join(T, "ours"))
    subprocess.run(["make", "-s", "-C", REPO, "dos"], check=True, stdout=subprocess.DEVNULL)
    for f in ("MSXDOS.SYS", "COMMAND.COM"):
        shutil.copy(os.path.join(REPO, "build", f), os.path.join(T, "ours", f))
    side = {"microsoft": [], "ours": ["--subject", os.path.join(T, "ours")]}
    nobase = bool(os.environ.get("CORPUS_NOBASE"))
    cut = 10 ** 9 if os.environ.get("CORPUS_FULL") else 600
    bases = {(k, w): ({} if nobase else CP.trace(k, side[w])[0]) for k in keys for w in side}
    print(f"{len(want)} programs; machines {' '.join(keys)}; only lines one side has and the other not", flush=True)
    for pid in want:
        if pid not in found:
            print(f"\n## id {pid}: not found")
            continue
        name, data = found[pid]
        pf = os.path.join(T, f"{pid}.bin")
        open(pf, "wb").write(data)
        for key in keys:
            got = {}
            for w in side:
                g, rc = CP.trace(key, side[w] + ["--file", f"{name}=@{pf}", "--cmd", f"tiny={name.rsplit('.', 1)[0]}"])
                got[w] = beyond(g, bases[(key, w)])
            print(f"\n## id {pid}, {len(data)} bytes, {key}")
            for k in sorted(set(got["microsoft"]) | set(got["ours"])):
                m, o = got["microsoft"].get(k, set()), got["ours"].get(k, set())
                if os.environ.get("CORPUS_BOTH") and m & o:
                    print(f"   {k[0]:4s} {k[1]:4s} both: " + "; ".join(sorted(m & o))[:cut * 3 // 2])
                for who, a, b in (("microsoft only", m, o), ("ours only", o, m)):
                    x = sorted(a - b)
                    if x:
                        print(f"   {k[0]:4s} {k[1]:4s} {who}: " + "; ".join(x)[:cut])
            sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main())
