#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""corpus_pick -- D-P0CORPUS step 2, small: a few hand-picked corpus programs (Joost, 2026-12-03: "a few, less than
10") run under Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08, recording where each reaches outside its TPA.

Private inputs, never in the repository (zerobas's corpus rules): CORPUS_DIR (the corpus) and CORPUS_PICK (a file,
one program file name per line, e.g. written next to the private map). Each program is taken from the first image
holding it, put on a COPY of the oracle disk, and run through commandcom_probe.py: typed at the prompt, with a bare
Enter 4 s later. Only commandcom_probe's address lines for those phases are kept -- OUT (moves of control from TPA
code to outside it, with the registers of the first), IN, BDOS (functions by number), RET, TRD / TWR (addresses
outside the TPA that TPA code read / wrote), KRD -- under the program's id (a hash of its bytes) and its image's id.
No screen, no name, no byte of a program is printed.

    CORPUS_DIR=... CORPUS_PICK=... python3 -u probes/dos/corpus_pick.py [CF]
"""
import glob
import hashlib
import os
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402

KEEP = ("OUT", "IN", "BDOS", "RET", "TRD", "TWR", "KRD", "HRD", "HJP", "OPEN")
PHASES = ("tiny", "dir")                          # the program typed, then a bare Enter


def find(root, name):
    for p in sorted(glob.glob(os.path.join(root, "*"))):
        if not (os.path.isfile(p) and p.lower().endswith((".dsk", ".di2"))):
            continue
        img = open(p, "rb").read()
        try:
            ents = {e["name"]: e for e in DC.disk_contents(img, own_files=(name,))["entries"]}
        except Exception:
            continue
        if name in ents and "bytes" in ents[name]:
            return hashlib.sha256(img).hexdigest()[:10], ents[name]["bytes"]
    return None, None


def trace(key, extra):
    """commandcom_probe's address lines for PHASES: {(phase, tag): set of items}"""
    p = subprocess.run([sys.executable, "-u", os.path.join(HERE, "commandcom_probe.py"), key, "--cmd", "dir="] + extra,
                       capture_output=True, text=True, timeout=1500)
    got, phase = {}, None
    for line in p.stdout.splitlines():
        s = line.strip()
        if s.startswith("-- PHASE"):
            phase = s.split()[2]
        elif phase in PHASES and s.split(" ", 1)[0] in KEEP:
            tag, _, rest = s.partition(" ")
            items = [x for x in rest.split() if x != "-"] if tag in ("TRD", "TWR", "KRD", "HRD") else [rest]
            got.setdefault((phase, tag), set()).update(items)
    return got, p.returncode


def show(got, base):
    """what goes beyond the baseline (COMMAND.COM's own accesses with TINY.COM)"""
    for (phase, tag) in sorted(got):
        extra = sorted(got[(phase, tag)] - base.get((phase, tag), set()))
        if not extra:
            continue
        print(f"   {phase:4s} {tag:4s} " + (" ".join(extra) if tag in ("TRD", "TWR", "KRD") else "")[:400])
        if tag not in ("TRD", "TWR", "KRD"):
            for x in extra:
                print(f"             {x}")


def main():
    root, pick = os.environ.get("CORPUS_DIR"), os.environ.get("CORPUS_PICK")
    if not (root and pick and os.path.isdir(root) and os.path.isfile(pick)):
        raise SystemExit("set CORPUS_DIR and CORPUS_PICK (never written into the repository)")
    keys = sys.argv[1:] or ["CF"]
    names = [l.strip().upper() for l in open(pick) if l.strip() and not l.startswith("#")]
    print(f"{len(names)} programs picked; machines {' '.join(keys)}")
    bases = {}
    for key in keys:
        bases[key], rc = trace(key, [])          # TINY.COM (ours): COMMAND.COM's own accesses
        print(f"\n## baseline: TINY.COM (ours, prints T), {key}" + (f" -- probe rc {rc}" if rc else ""))
        for (phase, tag) in sorted(bases[key]):
            print(f"   {phase:4s} {tag:4s} " + "; ".join(sorted(bases[key][(phase, tag)]))[:300])
    for n, name in enumerate(names, 1):
        iid, data = find(root, name)
        if data is None:
            print(f"\n## program {n}: not found")
            continue
        pid = hashlib.sha256(data).hexdigest()[:10]
        f = probe_tmp.tmp(f"prog{n}.bin")
        open(f, "wb").write(data)
        base = name.rsplit(".", 1)[0]
        for key in keys:
            got, rc = trace(key, ["--file", f"{name}=@{f}", "--cmd", f"tiny={base}"])
            print(f"\n## program {n}: id {pid}, {len(data)} bytes, from image {iid}, {key} -- beyond the baseline:"
                  + (f" (probe rc {rc})" if rc else ""))
            show(got, bases[key])
    return 0


if __name__ == "__main__":
    sys.exit(main())
