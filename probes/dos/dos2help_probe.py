#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2help_probe -- HELP with every name on the MSX-DOS 2 release disk (make release), at 40 columns: the screen shows the text of
src/help and nothing else, without a pause.

    make release && python3 -u probes/dos/dos2help_probe.py [--on C20,ST,GT,D20] [--screens]

The names are split over several runs of each machine. CHKDSK looks at the disk too: the HELP directory is written by make_release.py.
Only files of ours are on the disk.
"""
import glob
import hashlib
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import dos2_lib as L
import dos2rel_probe as R
import session_probe as SP

sys.path.insert(0, os.path.join(SP.REPO, "tools"))
import help_files  # noqa: E402

PARTS = 2


def part(k, i, img, names):
    args, segs = L.KERNELS[k]
    if k in L.TWO_DRIVES:
        b = L.probe_tmp.tmp(f"help_b{i}.dsk")
        open(b, "wb").write(SP.empty_disk())
        args = args + ["-diskb", b]
    steps = ["P:", "T:CHKDSK", "T:DIR HELP", "T:MODE 40"] + [s for n in names for s in ("T:CLS", f"T:HELP {n}")] + ["T:CLS", "T:HELP NOSUCH"]
    got, after = R.go(f"help{k}{i}", args, img, steps, clock=True, boot_wait=True, mapper=(L.TPA, segs))
    bad = [] if len(got) == len(steps) else [f"{len(got)} of {len(steps)} steps"]
    texts = help_files.load()
    for s, late, scr in got:
        rows = [r.rstrip() for r in scr]
        said = "\n".join(rows)
        if late:
            bad.append(f"{s}: no prompt, a pause?")
        if s == "T:CHKDSK" and ("1 directory" not in said or "rror" in said or "ost" in said):
            bad.append("CHKDSK is not content: " + " / ".join(r for r in rows if r))
        if s == "T:DIR HELP" and "in 55 files" not in said:
            bad.append("DIR HELP does not count 55 (53 files, . and ..)")
        if s == "T:HELP NOSUCH" and "File for HELP not found" not in said:
            bad.append(f"{s}: " + said)
        n = s[len("T:HELP "):] + ".HLP"
        if s.startswith("T:HELP") and n in texts:
            want = texts[n].decode("ascii").replace("\r", "").split("\n")
            want = [w for w in want if w]                      # (screen_text leaves empty rows out, and shows the cursor)
            rows = [r for r in rows if r]
            body = rows[:-1] if rows and rows[-1].startswith("A>") else rows
            whole = [j for j, r in enumerate(body) if r.endswith("HELP " + n[:-4])]
            seen = body[whole[0] + 1:] if whole else body      # (the command itself may have scrolled off)
            if seen != want:
                bad.append(f"{s}: the screen is not the text\n" + "\n".join("     |" + r for r in rows))
    if R.files(after) != R.files(img):
        bad.append("a file on the disk changed")
    return k, bad, got


def main():
    on = sys.argv[sys.argv.index("--on") + 1].split(",") if "--on" in sys.argv else list(L.KERNELS)
    p = glob.glob(os.path.join(R.REL, f"{R.NAME2}-720k.dsk"))
    if len(p) != 1:
        raise SystemExit("one MSX-DOS 2 release disk in build/release, please: make release")
    img, names = open(p[0], "rb").read(), [n[:-4] for n in help_files.load()]
    print(f"the disk: sha256 {hashlib.sha256(img).hexdigest()[:16]}; {len(names)} names")
    with ThreadPoolExecutor(6) as ex:
        res = [j.result() for j in [ex.submit(part, k, i, img, names[i::PARTS]) for k in on for i in range(PARTS)]]
    for k in on:
        bad = [b for kk, bs, _ in res if kk == k for b in bs]
        print(f"{k}: {'every text as written, no pause' if not bad else chr(10).join(bad)}")
    if "--screens" in sys.argv:
        for s, _, scr in res[0][2]:
            print(f"  -- {s}\n" + "\n".join(f"     |{r}" for r in scr if r.strip()))
    return any(b for _, b, _ in res)


if __name__ == "__main__":
    sys.exit(main())
